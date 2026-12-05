# Guix Home Workstation Configuration (ThinkPad X230 · Ubuntu Sway Remix)

Declarative user environment managed with GNU Guix Home (`~/.config/guix`).

## Included Configurations
- **Shell:** Declarative Bash (`home-bash-service-type`) + unified `PATH` (`mise`, `uv`, `cargo`, Guix) and `TERMINFO_DIRS`
- **Emacs 32 (PGTK daemon):** `systemd` user drop-in, `eglot`, `pet` (`uv` `.venv`), `mise.el`, `vertico`/`marginalia`/`orderless`/`consult`, `corfu`/`cape`, `magit`, `sly`, `geiser` (Guile & Chicken), `olivetti`, `jinx` (`en_US`/`it_IT`/`de_DE`), `pandoc` live preview
- **Sway & Displays:** `99-custom.conf`, `kanshi` multi-monitor profiles, smart `clamshell-handler` (`LVDS-1` disable when docked / `suspend-then-hibernate` when undocked)
- **Terminal & Multiplexer:** `foot` + `tmux` (Wayland `wl-copy`, truecolor)
- **Git & Editors:** `gitconfig` (includes local `~/.gitconfig.local`), baseline `nvim` / `vim`
- **System Setup Helper:** `scripts/setup-hibernate-and-lid.sh` (20 GiB Btrfs swapfile, GRUB/initramfs `resume=`, `systemd-logind` lid delegation)

## Bootstrap on a New Machine
1. Clone this branch directly into `~/.config/guix`:
   ```bash
   git clone -b guix-home git@github.com:pfmaggi/dotfiles.git ~/.config/guix
   ```
2. Create `~/.gitconfig.local` with your Git identity:
   ```ini
   [user]
       name = Your Name
       email = you@example.com
   ```
3. Apply the Guix Home environment:
   ```bash
   guix home reconfigure ~/.config/guix/home.scm
   ```
4. *(Optional, Ubuntu Sway on Btrfs)* Configure 20 GiB swap/hibernation and `systemd-logind` lid delegation:
   ```bash
   sudo ~/.config/guix/scripts/setup-hibernate-and-lid.sh
   ```
