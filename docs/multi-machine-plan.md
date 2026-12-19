# Multi-Machine Guix Home Plan (Linux-Only)

This document captures the target layout, cleanups, failsafe guardrails, and phased rollout for sharing this repository across multiple Linux hosts (ThinkPad X230, Raspberry Pi 4, 2012 MacBook Air, and future Linux machines).

## 1. Target Repository Layout (`~/Sources/dotfiles`)
Keep the repo in `~/Sources/dotfiles` on every host (never inside `~/.config/guix`), structured in **3 composable layers** plus a failsafe CLI wrapper:

```text
~/Sources/dotfiles/
├── bin/
│   ├── apply                           # Failsafe entrypoint (preflight -> dry-run -> build -> reconfigure)
│   └── check                           # Fast syntax checks (bash -n, guile syntax, emacs --batch)
├── modules/pfmaggi/
│   ├── core.scm                        # Shared headless-safe base (packages + shell/git/gpg/tmux/vim/nvim/emacs)
│   └── roles/
│       ├── headless-ssh.scm            # Terminal VISUAL, headless Emacs systemd unit (Type=simple / default.target)
│       ├── wayland-sway.scm            # foot, kanshi, Sway base drop-in (90-base.conf), GUI VISUAL & Emacs drop-in
│       └── laptop.scm                  # Parameterized clamshell-handler (takes #:internal-output, e.g. LVDS-1 / eDP-1)
├── hosts/
│   ├── <x230-hostname>.scm             # core + wayland-sway + laptop(LVDS-1) + X230 kanshi & wwan-toggle
│   ├── <rpi4-hostname>.scm             # core + headless-ssh
│   ├── <mba2012-hostname>.scm          # core + wayland-sway + laptop(eDP-1) + MBA kanshi & Apple keyboard quirks
│   └── minimal.scm                     # core only (template for any new server/VM)
├── dotfiles/
│   ├── common/                         # bash, emacs, git, gnupg, nvim, vim, tmux (portable clipboard)
│   ├── desktop/                        # foot, sway/90-base.conf, sway/random-wallpaper, sway/clamshell-handler
│   └── hosts/
│       ├── x230/                       # kanshi.conf, 99-host.conf, wwan-toggle
│       └── mba2012/                    # kanshi.conf, 99-host.conf
└── scripts/
    └── setup-hibernate-and-lid.sh      # One-time host OS helper (X230 Btrfs swap/hibernate)
```

## 2. Cleanups to Existing Files During Refactor
Small portability fixes already spotted in the current repo:

- **[home.scm](../home.scm):**
  - Drop `"emacs-zig-mode"` and `"emacs-markdown-mode"` (already managed via `:ensure t` in `init.el`).
  - Move `"kanshi"` out of `core.scm` into `roles/wayland-sway.scm`.
  - Add `$HOME/bin` to shared `PATH` (or migrate Pi's `~/bin/zig*` symlinks to `mise`).
  - Decide between `glibc-locales` (~1 GB) vs. `glibc-utf8-locales` (~50 MB).
- **[dotfiles/tmux/tmux.conf](../dotfiles/tmux/tmux.conf):** Replace hardcoded `wl-copy` with a conditional check (`[ -n "$WAYLAND_DISPLAY" ] && command -v wl-copy` → `wl-copy`, otherwise rely on `set-clipboard on` / OSC 52) so copy mode works over SSH and Wayland alike.
- **[dotfiles/sway/99-custom.conf](../dotfiles/sway/99-custom.conf):** Split into `90-base.conf` (shared keyboard tuning, launchers, `kanshi` via `PATH` instead of hardcoded `$HOME/.guix-home/profile/bin/kanshi`, wallpaper) and host-specific `99-host.conf` (lid `bindswitch`, `wwan-toggle`).
- **[dotfiles/sway/clamshell-handler](../dotfiles/sway/clamshell-handler):** Change line 5 from `INTERNAL_OUTPUT="LVDS-1"` to `INTERNAL_OUTPUT="${INTERNAL_OUTPUT:-LVDS-1}"` (and `kanshictl` via `PATH` fallback) so X230 (`LVDS-1`) and 2012 MBA (`eDP-1`) share one script.
- **[dotfiles/systemd/emacs-override.conf](../dotfiles/systemd/emacs-override.conf):** Keep `After=graphical-session.target` in `roles/wayland-sway.scm`; give `roles/headless-ssh.scm` a headless override (`Type=simple` if built `--without-libsystemd`, `WantedBy=default.target`).

## 3. Failsafe Protections (`bin/apply` & `bin/check`)
`bin/apply [--host <name>] [--dry-run] [--allow-build] [--force]` enforces every guardrail automatically:

1. **Strict host dispatch (no silent fallback):** Matches `$(hostname -s)` against `hosts/<host>.scm`. If no file exists, it **aborts** instead of guessing a default profile.
2. **RAM + Swap preflight:** Aborts before `guix pull` / `reconfigure` if `RAM + Swap < 6 GiB` (override with `--force`), and caps `--max-jobs=2` automatically when total RAM ≤ 4 GiB.
3. **Substitute dry-run guard:** Runs `guix home build --dry-run` first; if any package would be compiled from source instead of downloaded as a substitute, it prints the list and **aborts** unless `--allow-build` is passed (prevents accidental local builds on `aarch64` or older laptops).
4. **Shadowing-file preflight:** Warns/stops if legacy dotfiles would silently override Guix Home XDG files (e.g., `~/.tmux.conf`, `~/.emacs.d`, `~/.bash_profile` / `~/.bash_login`).
5. **Two-phase build then switch + instant rollback:** Runs `guix home build` completely before `guix home reconfigure`. If anything breaks after switching, `guix home roll-back` restores the previous `$HOME` generation atomically.
6. **Pre-push / CI checks (`bin/check`):** Runs `bash -n` on all shell scripts, Guile syntax/load check on `modules/` + `hosts/`, and `emacs --batch` syntax check on `early-init.el` + `init.el`.
7. **Local escape hatches stay untracked:** `~/.gitconfig.local`, `~/.bashrc.local`, `~/.bash_aliases`, and `~/.config/emacs/custom.el` are never managed by Guix Home.
8. **Cross-arch `channels.scm` hygiene:** Don't blindly lock a brand-new `x86_64` commit for `aarch64` without checking `guix weather`, as `aarch64` substitutes can lag behind `x86_64`.

## 4. Phased Rollout Order

### Phase 1 — Refactor on ThinkPad X230 (zero behavior change)
1. Move X230 repo out of `~/.config/guix` → `~/Sources/dotfiles` (leaving `~/.config/guix/current` untouched).
2. Split `home.scm` into `core.scm` + `roles/` + `hosts/<x230>.scm` + `bin/apply` + `bin/check`.
3. Verify `~/Sources/dotfiles/bin/apply --dry-run` and then `bin/apply` produces an identical X230 setup.

### Phase 2 — Raspberry Pi 4 Cutover (next month, with physical access)
1. Expand `/etc/dphys-swapfile` to 4–8 GiB (`CONF_SWAPSIZE=4096`, `CONF_MAXSWAP=4096`) and confirm via `swapon --show`.
2. Optionally install `nscd` (`sudo apt-get install -y nscd`) and upgrade Emacs to `32.0.50` (`master`, optionally with `--with-libsystemd`).
3. Run `guix pull --max-jobs=2`, check `guix weather`, remove `~/.tmux.conf` and the temporary `~/.config/emacs/{early-init,init}.el` symlinks, and run `~/Sources/dotfiles/bin/apply`.

### Phase 3 — 2012 MacBook Air & Future Linux Hosts
1. Install Guix (`guix-install.sh`), `mise`, `rustup`, `uv`, and distro Sway/Emacs deps.
2. Add `hosts/<mba2012>.scm` (~20 lines) + MBA `kanshi.conf` and run `~/Sources/dotfiles/bin/apply`.

## Open Decisions to Confirm Before Phase 1
- Exact `hostname -s` values for each machine.
- `glibc-locales` (~1 GB) vs. `glibc-utf8-locales` (~50 MB).
