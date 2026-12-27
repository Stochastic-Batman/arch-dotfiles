# arch-dotfiles

Personal dotfiles for an Arch Linux + Hyprland setup.

## Stack

- **WM/Compositor:** Hyprland (Wayland, Lua config)
- **Bar:** Waybar
- **Launcher:** Rofi
- **Terminal:** Kitty
- **Editor:** Neovim (lazy.nvim)

## Structure (excluding `README.md`)

Each folder maps directly to its corresponding `~/.config/<folder>` directory.

```
arch-dotfiles/
├── applications/
│   └── en-croissant.desktop   # rofi/drun entry for the En Croissant AppImage
├── hypr/
│   ├── hypridle.conf       # idle timings: lock, screen off, suspend
│   ├── hyprland.lua        # Hyprland config (Lua-based)
│   ├── hyprlock.conf       # lock screen appearance
│   └── hyprpaper.conf      # Wallpaper config
├── kitty/
│   └── kitty.conf          # Kitty terminal
├── networkmanager-dmenu/
│   └── config.ini          # dmenu_command = rofi (wifi picker for waybar)
├── nvim/
│   ├── init.lua            # entry point
│   ├── lazy-lock.json      # plugin lockfile
│   └── lua/
│       ├── config/
│       │   ├── keybinds.lua
│       │   ├── lazy.lua    # plugin definitions
│       │   └── options.lua
│       └── plugins/        # per-plugin configs
│           ├── colors.lua
│           ├── lean.lua        # lean.nvim (Lean 4)
│           ├── lsp.lua
│           ├── oneliners.lua
│           ├── telescope.lua
│           └── treesitter.lua
├── pipewire/
│   └── pipewire.conf.d/
│       └── combine-all-sinks.conf   # virtual sink: output to both earbuds
├── rofi/
│   └── config.rasi         # rofi launcher theme
├── shell/
│   ├── .bashrc            # opam env, tex(), open(), croissant_update(), Bluetooth + audio helpers
│   └── .bash_profile       # auto-login + auto-start Hyprland on tty1
├── ssh/
│   └── config              # GitHub uses ed25519 key
├── waybar/
│   ├── config.jsonc         # modules: workspaces, clock, cpu, memory, battery, wifi
│   └── style.css            # styling
└── chrome-flags.conf        # native Wayland for Chrome (fixes fullscreen)
```

## Prerequisites

If config files are the only thing that matter, skip this section (but keep in mind, `nvim`'s language servers do need programming languages and their package managers installed):

### 1. Enable multilib repo
Edit `/etc/pacman.conf` and uncomment the `[multilib]` section (both `[multilib]` and the line below it), then:
```bash
sudo pacman -Syu
```

### 2. Official packages
```bash
sudo pacman -S \
  base-devel git neovim \
  mesa vulkan-radeon libva-mesa-driver \
  pipewire pipewire-pulse pipewire-alsa wireplumber \
  bluez bluez-utils pipewire-audio gst-plugin-pipewire \
  hyprland kitty waybar rofi-wayland hyprpaper hyprlock hypridle \
  xdg-desktop-portal-hyprland qt5-wayland qt6-wayland polkit-kde-agent \
  grim slurp swappy wl-clipboard \
  brightnessctl playerctl dunst nemo network-manager-applet pavucontrol \
  gcc rust ocaml opam nodejs npm python python-pip uv clang cmake \
  glfw-x11 glew freeglut mesa-utils \
  keepassxc mpv firefox okular docker openssh \
  telegram-desktop steam \
  ttf-jetbrains-mono-nerd noto-fonts \
  texlive-basic texlive-latex texlive-latexrecommended texlive-latexextra \
  texlive-fontsextra texlive-mathscience texlive-binextra texlive-langother \
  tlp tlp-rdw flameshot fuse2 wev \
  libreoffice-fresh hunspell-de hunspell-en_us hyphen-de mythes-de xdg-utils
```

### 3. AUR helper (paru)
```bash
cd /tmp
git clone https://aur.archlinux.org/paru.git
cd paru
makepkg -si
```

### 4. AUR packages
```bash
paru -S google-chrome shotcut discord localsend-bin elan-lean-bin networkmanager-dmenu-git
```

### 5. OCaml LSP
```bash
opam init
eval $(opam env --switch=default)
opam install ocaml-lsp-server
echo 'eval $(opam env)' >> ~/.bashrc
```

### 6. SSH key for GitHub
```bash
ssh-keygen -t ed25519 -C "EMAIL"
cat ~/.ssh/id_ed25519.pub  # add this to GitHub -> Settings -> SSH keys
git config --global url."git@github.com:".insteadOf "https://github.com/"
```

### 7. Bluetooth pairing (one-time, per device)

Audio devices need PipeWire running:
```bash
systemctl --user enable --now pipewire pipewire-pulse wireplumber
```

Put the device in pairing mode, then:
```bash
sudo rfkill unblock bluetooth
sudo systemctl start bluetooth
bluetoothctl
```

```
power on
agent on
default-agent
scan on          # wait for the device to appear, note its MAC
scan off
pair <MAC>
trust <MAC>
connect <MAC>
exit
```

### 8. Power management

TLP runs on stock defaults - no `/etc/tlp.conf` changes needed:

```bash
sudo systemctl enable --now tlp
sudo tlp-stat -s   # verify: should show "tlp = enabled"
```

Check the CPU driver is `amd-pstate-epp` (no kernel params needed if so):

```bash
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_driver
```

Battery conservation mode is **off** by default and should stay off unless the laptop lives on AC. On `ideapad_laptop` the value is `0` (Standard) / `1` (Long_Life), *not* a percentage - set `STOP_CHARGE_THRESH_BAT0=1` in `/etc/tlp.conf` and run `sudo tlp start` only if you want it.

To shutdown `swanctl` before `reboot` or `shutdown` is executed:
```bash
sudo mkdir -p /etc/systemd/system/strongswan.service.d
printf '[Service]\nExecStop=-/usr/bin/swanctl --terminate --ike fortigate --force\nTimeoutStopSec=15s\n' | sudo tee /etc/systemd/system/strongswan.service.d/vpn-down.conf
sudo systemctl daemon-reload
systemctl cat strongswan.service --no-pager
```

### 9. Suspend & lock on lid close

Lid close is handled by `systemd-logind`. In `/etc/systemd/logind.conf`, uncomment:
```ini
HandleLidSwitch=suspend
HandleLidSwitchExternalPower=suspend
```
```bash
sudo systemctl restart systemd-logind
```

Idle behavior comes from `hypr/hypridle.conf` (lock at 5 min, screen off at 10,
suspend at 30), with `hypr/hyprlock.conf` as the lock screen. `before_sleep_cmd`
locks the session *before* suspending, so the laptop is never unlocked on resume.
`hypridle` is started from the autostart block in `hyprland.lua`.

Test `hyprlock` on its own before relying on it - a broken lock config locks you out
of your session. Keep a TTY open (`Ctrl+Alt+F2`) as an escape hatch while testing:
```bash
hyprlock
```

Verify after a Hyprland restart:
```bash
pgrep -a hypridle          # should return a PID
loginctl lock-session      # should lock immediately
journalctl -b | grep -i "suspend\|lid" | tail -20   # after closing/reopening lid
```

> **Hibernate** is not configured. It needs a swapfile at least as large as RAM
> (32 GB here; current swapfile is 4 GB), a `resume=` kernel parameter with
> `resume_offset`, and the `resume` hook in `/etc/mkinitcpio.conf`. Suspend (s2idle)
> is used instead - note s2idle still draws a few percent per hour.

### 10. Lean 4
```bash
elan default stable
```

Verify:
```bash
lean --version
lake --version
```

Creating a new project:
```bash
lake new project_name math
cd project_name
lake build
```

### 11. Default applications

`open <file>` is a `.bashrc` function wrapping `xdg-open`, so the defaults below decide which app launches. PDFs and e-books go to Okular, Word/ODT documents to LibreOffice Writer:

```bash
for t in application/pdf image/vnd.djvu image/vnd.djvu+multipage application/epub+zip; do
    xdg-mime default org.kde.okular.desktop $t
done

for t in application/vnd.openxmlformats-officedocument.wordprocessingml.document \
         application/msword application/vnd.oasis.opendocument.text; do
    xdg-mime default libreoffice-writer.desktop $t
done
```

Verify:
```bash
xdg-mime query default application/pdf    # org.kde.okular.desktop
xdg-mime query default application/vnd.openxmlformats-officedocument.wordprocessingml.document   # libreoffice-writer.desktop
```

German spell-checking in LibreOffice: `hunspell-de`, `hunspell-en_us`, `hyphen-de` and `mythes-de` are installed by the pacman line above. In Writer, enable the dictionaries under Tools -> Options -> Language Settings -> Writing Aids, and toggle automatic checking with `Shift+F7`.

### 12. Screenshots

Flameshot is bound in `hyprland.lua`. Create the target folder first:
```bash
mkdir -p ~/Pictures/Screenshots
```

| Key | Action |
|---|---|
| `SUPER + CTRL + P` | Full-screen shot, saved to `~/Pictures/Screenshots` and copied to the clipboard |
| `SUPER + ALT + P` | Region-select GUI |

### 13. En Croissant (offline chess, AppImage)

The AppImage is not in the repo. Download it from the [En Croissant releases](https://github.com/franciscoBSalgueiro/en-croissant/releases) and place it here:

```bash
mkdir -p ~/AppFiles/EnCroissant
mv ~/Downloads/en-croissant_*_amd64.AppImage ~/AppFiles/EnCroissant/EnCroissant.AppImage
chmod +x ~/AppFiles/EnCroissant/EnCroissant.AppImage
```

Extract the icon once (needs `fuse2`):

```bash
cd /tmp
~/AppFiles/EnCroissant/EnCroissant.AppImage --appimage-extract >/dev/null
mkdir -p ~/.local/share/icons/hicolor/256x256/apps
cp squashfs-root/usr/share/icons/hicolor/256x256@2/apps/en-croissant.png ~/.local/share/icons/hicolor/256x256/apps/en-croissant.png
rm -rf squashfs-root
```

The launcher entry is `applications/en-croissant.desktop` (linked in the Restore step below), so it shows up in rofi (`SUPER+R`).

Update to a new version with the `.bashrc` helper:

```bash
croissant_update 0.17.0
```

Games and databases live in the app's own data folder, so they survive updates.

## Restore

> **Note:** Generate an SSH key on the new machine and add it to GitHub *before* running this - the clone uses SSH. See step 6 above.
>
> This replaces any existing `~/.bashrc`, `~/.bash_profile`, `~/.ssh/config`, and  `~/.config/{hypr,kitty,nvim,rofi,waybar,networkmanager-dmenu}`.
> Back them up first if you care about them.

Clone the repo and symlink each folder into `~/.config/`:

```bash
git clone git@github.com:Stochastic-Batman/arch-dotfiles.git ~/arch-dotfiles
cd ~/arch-dotfiles

mkdir -p ~/.config ~/.ssh
chmod 700 ~/.ssh

for dir in hypr kitty nvim rofi waybar networkmanager-dmenu pipewire; do
    ln -sfn ~/arch-dotfiles/$dir ~/.config/$dir
done

# hyprlock helper must be executable (files created via the GitHub UI are not)
chmod +x ~/.config/hypr/capslock.sh

ln -sf ~/arch-dotfiles/shell/.bash_profile ~/.bash_profile
ln -sf ~/arch-dotfiles/shell/.bashrc ~/.bashrc
ln -sf ~/arch-dotfiles/ssh/config ~/.ssh/config

# Chrome: native Wayland so fullscreen works
ln -sf ~/arch-dotfiles/chrome-flags.conf ~/.config/chrome-flags.conf

# for En Croissant
mkdir -p ~/.local/share/applications
ln -sf ~/arch-dotfiles/applications/en-croissant.desktop ~/.local/share/applications/en-croissant.desktop
update-desktop-database ~/.local/share/applications
```
