# Debmin

A keyboard-first X11 workstation for **Debian 13 (trixie), amd64**, derived from [Minarch](https://github.com/blakepiper/minarch) at `07c783248957e1bdc7958eb8344293144f6a7ee4`. Same patched OXWM, st, Blix Settings, Picom, dmenu/Rofi, clipboard, keyboard shortcuts, monitor controls, and suspend locking.

## Installation

In Debian's graphical installer, deselect every desktop environment and select only **standard system utilities**. Use a normal user with sudo privileges and working internet. If you set a root password during installation and your account does not have sudo, log in as root using `su -`, install sudo and git with `apt update && apt install sudo git`, add your user with `usermod -aG sudo YOUR_USERNAME`, then log out and back in. If sudo works already:

```sh
sudo apt update
sudo apt install git ca-certificates
git clone https://github.com/blakepiper/debmin.git
cd debmin
./install.sh
sudo reboot
```

Do not run the installer as root. Use Debian 13's regular security repositories and enable its `non-free-firmware` component for firmware and CPU microcode. No testing/unstable repositories are required or added. This targets Debian 13.8 and later Debian 13 point releases. The installer does not configure partitions, bootloader, kernel, or replace existing network interface configuration.

## Implementation

- `install/packages`: Debian APT package manifest, with hardware selection for microcode, graphics and audio firmware.
- `install/packages.sh`: pinned local builds packaged as `debmin-local` via dpkg-deb; includes all four OXWM patches, Zig 0.16.0, st 0.9.3, ble.sh, clipmenu/clipnotify, Nerd Font and official Codex. Zig, st, font and Codex downloads have SHA-256 checks. Builds run unprivileged; installation uses APT. Re-run the installer when local source pins or patches change.
- `install/user.sh`: user configuration, application and helpers; preserves user-edited files, backs up replacements, and recognizes an unmodified Debian skeleton Bash configuration.
- `install/system.sh`: greetd password login on Debian tty7 with the packaged _greetd user, systemd, Xorg and udev configuration, Firefox ESR enterprise policy, fontconfig and resume hook.
- `config/oxwm-patches/`: unchanged four patches from Minarch.
- `lib/blix-settings/`: existing Python GTK settings application with a replacement test sound.
- Debian's Firefox ESR and uBlock Origin use Debian security updates. The ESR policy is installed under /etc/firefox-esr/policies; check about:policies after first launch because supported policies may differ by release.
- NetworkManager and BlueZ are installed for the settings UI. Existing interfaces configured in /etc/network/interfaces are intentionally not migrated; NetworkManager may show them as unmanaged. Do not remove a working network configuration without a recovery path.
- Internal Minarch helper/service names and configuration paths are retained for compatibility.

## Usage

Alt+Enter opens st; Alt+Space opens Rofi; Alt+D opens dmenu; Alt+F opens Thunar; Alt+B opens Firefox ESR; Alt+S opens Blix Settings; Alt+L locks the session; Alt+V opens clipboard history; Alt+Shift+S captures a region; Alt+Shift+Space opens session actions. Alt+1–9 switches workspaces; Alt+Shift+1–9 moves a window. See config/oxwm/config.lua for the complete keybindings.

`./install.sh --config-only` seeds user files without sudo or packages. `--replace-config` backs up and replaces differing files. `--cleanup-retired` only retires recognized legacy files. Hardware and display preferences live in ~/.config/minarch/hardware.conf and Blix Settings.

## Validation and status

Run `./tests/check.sh` for shell lint and unit tests, `./tests/validate-oxwm.sh` with Zig 0.16.0 to validate the real patched source and Lua parser, and `./tests/smoke.sh` from the installed desktop. Check greetd login, dock/undock, audio, clipboard, Wi-Fi/Bluetooth, brightness and suspend/resume on real hardware before relying on this installation. The session deliberately refuses to start if xss-lock cannot obtain a logind sleep inhibitor.

The Debian CI workflow checks package resolution, static checks and local builds in a Debian 13 container; actual graphical login, hardware and locking still require an installed system. This is an initial implementation of the Debian port, not yet proven by an end-to-end installation on Debian hardware. Report exact installer errors and journal logs. Avoid assuming unsupported hardware behavior is validated.
