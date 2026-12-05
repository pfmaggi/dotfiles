#!/usr/bin/env bash
# Configure 20 GiB Btrfs swapfile, kernel hibernation (GRUB + initramfs),
# suspend-then-hibernate, and systemd-logind lid delegation to Sway.
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
    echo "Please run with sudo: sudo $0" >&2
    exit 1
fi

SWAP_DIR="/swap"
SWAP_FILE="/swap/swapfile"
SWAP_SIZE_G="20"
MIN_BYTES=$((19 * 1024 * 1024 * 1024))

echo "==> 1. Verifying Btrfs swap subvolume at ${SWAP_DIR}"
FSTYPE="$(findmnt -no FSTYPE "${SWAP_DIR}")"
if [[ "${FSTYPE}" != "btrfs" ]]; then
    echo "Expected ${SWAP_DIR} to be btrfs, found: ${FSTYPE}" >&2
    exit 1
fi

CURRENT_BYTES=0
if [[ -f "${SWAP_FILE}" ]]; then
    CURRENT_BYTES="$(stat -c%s "${SWAP_FILE}")"
fi

if [[ "${CURRENT_BYTES}" -lt "${MIN_BYTES}" ]]; then
    echo "==> 2. Expanding ${SWAP_FILE} to ${SWAP_SIZE_G} GiB..."
    if swapon --show=NAME --noheadings | grep -qx "${SWAP_FILE}"; then
        swapoff "${SWAP_FILE}"
    fi
    rm -f "${SWAP_FILE}"
    btrfs filesystem mkswapfile --size "${SWAP_SIZE_G}g" "${SWAP_FILE}"
    swapon "${SWAP_FILE}"
else
    echo "==> 2. ${SWAP_FILE} is already >= 19 GiB ($(numfmt --to=iec "${CURRENT_BYTES}")), keeping it."
    if ! swapon --show=NAME --noheadings | grep -qx "${SWAP_FILE}"; then
        swapon "${SWAP_FILE}"
    fi
fi

echo "==> 3. Computing resume UUID and physical offset..."
RESUME_UUID="$(findmnt -no UUID -T "${SWAP_FILE}")"
RESUME_OFFSET="$(btrfs inspect-internal map-swapfile -r "${SWAP_FILE}")"
if [[ -z "${RESUME_UUID}" || ! "${RESUME_OFFSET}" =~ ^[0-9]+$ || "${RESUME_OFFSET}" -le 0 ]]; then
    echo "Failed to determine valid resume UUID (${RESUME_UUID}) or offset (${RESUME_OFFSET})" >&2
    exit 1
fi
echo "    RESUME_UUID=${RESUME_UUID}"
echo "    RESUME_OFFSET=${RESUME_OFFSET}"

echo "==> 4. Updating /etc/default/grub..."
cp -a /etc/default/grub "/etc/default/grub.bak.$(date +%Y%m%d%H%M%S)"
python3 - "${RESUME_UUID}" "${RESUME_OFFSET}" <<'PYEOF'
import re, sys, pathlib

uuid, offset = sys.argv[1], sys.argv[2]
p = pathlib.Path("/etc/default/grub")
text = p.read_text()

def repl(m):
    opts = m.group(1)
    opts = re.sub(r'\bresume=\S+\s*', '', opts)
    opts = re.sub(r'\bresume_offset=\S+\s*', '', opts)
    opts = opts.strip()
    new_opts = f"{opts} resume=UUID={uuid} resume_offset={offset}".strip()
    return f'GRUB_CMDLINE_LINUX_DEFAULT="{new_opts}"'

new_text, count = re.subn(r'^GRUB_CMDLINE_LINUX_DEFAULT="([^"]*)"', repl, text, flags=re.M)
if count != 1:
    raise SystemExit(f"Expected 1 GRUB_CMDLINE_LINUX_DEFAULT line, found {count}")
p.write_text(new_text)
PYEOF
grep '^GRUB_CMDLINE_LINUX_DEFAULT=' /etc/default/grub
update-grub

echo "==> 5. Updating initramfs resume config..."
cat > /etc/initramfs-tools/conf.d/resume <<EOF
RESUME=UUID=${RESUME_UUID}
EOF
update-initramfs -u

echo "==> 6. Configuring systemd suspend-then-hibernate (1h delay)..."
mkdir -p /etc/systemd/sleep.conf.d
cat > /etc/systemd/sleep.conf.d/10-hibernate.conf <<'EOF'
[Sleep]
AllowSuspend=yes
AllowHibernation=yes
AllowSuspendThenHibernate=yes
HibernateDelaySec=1h
EOF

echo "==> 7. Delegating lid-switch handling from systemd-logind to Sway..."
mkdir -p /etc/systemd/logind.conf.d
cat > /etc/systemd/logind.conf.d/10-lid-sway.conf <<'EOF'
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
EOF
systemctl reload systemd-logind

echo ""
echo "Done! Summary:"
swapon --show
echo "Note: Lid-switch delegation is active immediately. Reboot once for kernel hibernation (resume=) to take effect."
