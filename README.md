# Dotfiles & Guix Home Configuration

Declarative user environment managed with GNU Guix Home alongside `mise`, `rustup`, and `uv` for development toolchains.

## Current Machine Status
This repository originally targeted a single ThinkPad X230 workstation (`home.scm`) and is being prepared to support multiple hosts via a shared core + machine-specific profiles:

- **ThinkPad X230 (Ubuntu Sway Remix, `x86_64`):** Active Guix Home configuration via `home.scm`.
- **Raspberry Pi 4 (Raspberry Pi OS / Debian 12, `aarch64`, headless SSH):** Transitional setup. GNU Guix `1.5.0`, `mise`, `rustup`, `uv`, and Emacs native/system dependencies (`libenchant-2-dev`, `hunspell-de-de`, `pandoc`, `sbcl`) are installed, and `~/.config/emacs/{early-init,init}.el` are temporarily symlinked directly to `~/Sources/dotfiles/dotfiles/emacs/`. Full `guix pull` and Guix Home cutover are deferred until swap is expanded (4–8 GiB) with physical access and `home.scm` is refactored into modular host profiles.
- **Planned hosts:** Shared Guix Home core + reusable roles + per-host manifests (ThinkPad X230, Raspberry Pi 4, 2012 MacBook Air, minimal headless template).

## Included Configurations
- **Shell:** Declarative Bash (`home-bash-service-type`) + unified `PATH` (`mise`, `uv`, `cargo`, Guix), `TERMINFO_DIRS`, and local escape hatches (`~/.bashrc.local`, `~/.bash_aliases`)
- **Emacs (daemon):** `systemd` user drop-in, `eglot`, `pet` (`uv` `.venv`), `mise.el`, `vertico`/`marginalia`/`orderless`/`consult`, `corfu`/`cape`, `magit`, `sly`, `geiser` (Guile & Chicken), `denote` + `consult-denote`, `olivetti`, `jinx` (`en_US`/`it_IT`/`de_DE`), `pandoc` live preview
- **Sway & Displays (X230):** `99-custom.conf`, `kanshi` multi-monitor profiles, smart `clamshell-handler` (`LVDS-1` disable when docked / `suspend-then-hibernate` when undocked)
- **Terminal & Multiplexer:** `foot` + `tmux` (Wayland `wl-copy`, truecolor)
- **Git & Editors:** `gitconfig` (includes local `~/.gitconfig.local`), baseline `nvim` / `vim`
- **System Setup Helper (X230):** `scripts/setup-hibernate-and-lid.sh` (20 GiB Btrfs swapfile, GRUB/initramfs `resume=`, `systemd-logind` lid delegation)

## Why Keep This Repo Outside `~/.config/guix`
Keep this repository in a standard source directory such as `~/Sources/dotfiles` rather than cloning directly into `~/.config/guix`:
- `~/.config/guix` is Guix's own runtime state directory (e.g., the `current` profile symlink managed by `guix pull`).
- Upstream `guix-install.sh --uninstall` runs `rm -rf /home/*/.config/guix`, which would delete a Git clone (including unpushed work) stored there.

*(If an existing machine like the X230 already has this repo in `~/.config/guix`, it continues to work, and can be moved to `~/Sources/dotfiles` later while leaving `~/.config/guix/current` intact.)*

## Bootstrap on a New Machine (Current Single-Host Flow)
1. Clone this repository into `~/Sources/dotfiles`:
   ```bash
   git clone git@github.com:pfmaggi/dotfiles.git ~/Sources/dotfiles
   ```
2. Create `~/.gitconfig.local` with your Git identity:
   ```ini
   [user]
       name = Your Name
       email = you@example.com
   ```
3. Apply the Guix Home environment *(currently ThinkPad X230 / Sway oriented until host profiles are split)*:
   ```bash
   guix home reconfigure ~/Sources/dotfiles/home.scm
   ```
4. *(Optional, ThinkPad X230 / Ubuntu Sway on Btrfs)* Configure 20 GiB swap/hibernation and `systemd-logind` lid delegation:
   ```bash
   sudo ~/Sources/dotfiles/scripts/setup-hibernate-and-lid.sh
   ```
