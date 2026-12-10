# Packages, Overlays and Package Sources

What's in [`programs/`](../programs) (system packages and program modules)
and [`extra/`](../extra) (overlays and build fixes), plus everywhere packages
come from that isn't the main `pkgs`.

- Related: [Flake](flake.md) · [Modules](modules.md) ·
  [Home Manager](home-manager.md)

## 1. Package sources

```mermaid
flowchart LR
  subgraph main[pkgs: nixos-unstable + overlays + nixpkgs.config]
    OV1[vulkan-validation-layers fix]
    OV2[nautilus + gstreamer]
  end
  ST[nixpkgs-stable.legacyPackages] -->|wivrn| VR[modules/vr.nix]
  RB[inputs.ratbag-git.packages] -->|libratbag-git, piper-git| MO[programs/mouse.nix]
  SP[inputs.spicetify-nix.legacyPackages] -->|themes, extensions| MU[programs/music.nix]
  NO[inputs.noctalia.packages] -->|default| DT[modules/desktop.nix]
  main --> ALL[everything else]
```

| Source | How it's reached | Configured by system `nixpkgs.config`/overlays? |
| --- | --- | --- |
| `pkgs` (main nixpkgs) | module argument | Yes |
| `nixpkgs-stable` | `specialArgs` | **No** (plain `legacyPackages`) |
| `inputs.ratbag-git.packages.${system}` | `inputs` | No (built by that flake, which follows our nixpkgs input) |
| `inputs.spicetify-nix.legacyPackages.${system}` | `inputs` | No |
| `inputs.noctalia.packages.${system}.default` | `inputs` | No |

## 2. `nixpkgs.config` settings

| Setting | Value | Where |
| --- | --- | --- |
| `allowUnfree` | `true` | `programs/packages.nix`, `modules/gpu.nix` |
| `nvidia.acceptLicense` | `true` | `modules/gpu.nix` |
| `rocmSupport` | `true` with `amd` profile / universal mode | `modules/gpu.nix` |
| `problems.handlers."gtk+".broken` | `"warn"` (allow packages marked broken because of GTK2, until they move to GTK3/4) | `extra/fix-broken.nix` |

> [!NOTE]
> T2.2.0 removed the `permittedInsecurePackages = [ "electron-40.10.5" ]`
> exception. If a rebuild now stops with an "insecure package" error, see
> [troubleshooting.md](troubleshooting.md#insecure-or-broken-package-errors).

## 3. `programs/`

[`programs/programs_import.nix`](../programs/programs_import.nix) imports
`packages.nix`, `mouse.nix` and `music.nix`. All three are unconditional.
(`krisp.nix`, a Krisp patcher fetched from pastebin, was removed in T2.2.0.
Vesktop does that job now.)

### 3.1 `programs/packages.nix`

#### Program modules

| Option | Configuration | Notes |
| --- | --- | --- |
| `programs.nh` | enabled; `clean.enable = false`; `clean.extraArgs = "--keep-since 4d --keep 3"`; `flake = config.nixpii.system.flakePath` | `flake` sets `NH_OS_FLAKE`, used by the `rebuild`/`ntest` zsh aliases. Cleaning is off (Nix GC is used instead). |
| `programs.xfconf`, `programs.thunar` | Thunar with volman, archive, vcs, media-tags plugins | |
| `services.gvfs`, `services.tumbler` | enabled | Mounting/trash and thumbnails for file managers. |
| `programs.localsend` | enabled, `openFirewall = true` | |
| `nix.nixPath` | `[ "nixpkgs=${inputs.nixpkgs}" ]` | Makes `<nixpkgs>` / `nix-shell -p` use the flake's pinned nixpkgs. |
| `programs.appimage` | enabled, `binfmt = true`, `appimage-run` with extra `icu`, `libxcrypt-legacy`, `python312` | Run AppImages directly. |
| `programs.mtr` | enabled | |
| `programs.gnupg.agent` | enabled with SSH support | |
| `programs.obs-studio` | enabled, virtual camera **off**; plugins `wlrobs`, `obs-backgroundremoval`, `obs-pipewire-audio-capture`, `obs-vaapi`, `obs-gstreamer`, `obs-vkcapture` | |
| `programs.zsh` + `users.defaultUserShell` | zsh | |

#### `environment.systemPackages` by category

| Category (as commented in source) | Packages |
| --- | --- |
| General / CLI / desktop utilities | imagemagick, catimg, wget, ddcutil, ddcutil-service, pavucontrol, ffmpeg, telegram-desktop, qbittorrent, kcalc, scrcpy, signal-desktop, networkmanager-openconnect, openvpn, mc, btop, docker-compose, file, dnsutils, inetutils, lm_sensors, smartmontools, fwupd-efi, wl-clipboard, gh, remmina, corefonts, calf, networkmanagerapplet, swaybg, playerctl, cliphist, adwaita-icon-theme, brightnessctl, fastfetch, zsh-autosuggestions, grim, slurp, curlFull, coreutils-full, ark, bat, python314Packages.pygments, mission-center, luajit, luajitPackages.nvim-cmp, vimPlugins.image-nvim, bibata-cursors, gparted-full, clinfo, filelight, libpcap, libslirp, ghostscript, quickemu, libnotify, proton-vpn-cli, libsecret, wireguard-tools, bluez-experimental, freerdp, dialog, hw-probe, pciutils, eza, fzf, boxbuddy, proton-vpn, libheif (+`.out`), xfce4-exo, qt6ct |
| Art programs | krita, gimp-with-plugins |
| Btrfs | btrfs-assistant |
| Browsers | ungoogled-chromium, librewolf |
| Polkit | polkit, polkit_gnome, mate-polkit |
| Xwayland | xwayland, wayback-x11 |
| NVIM (toolchain) | nodejs, python3, gcc, gnumake, unzip, git |
| Neat | img4lib, yt-dlp, easyeffects, hyfetch |
| JDK | jdk25 |
| Fun | cmatrix, sl, lolcat, pay-respects, cowsay, fortune, cava, jp2a, crosspipe, waypaper, timg, inkscape-with-extensions |
| "Resolve" | distrobox, distroshelf |
| LSP | nixd, basedpyright, gopls |
| VR + Android | android-tools, usbutils |
| Extra | tor-browser, element-desktop |
| X-server | xterm, xclock, xeyes, xsetroot, xmessage, dmenu, xrandr, feh, xinit, libinput, xorg-server |
| GStreamer | gstreamer, plugins base/good/bad/ugly, gst-libav, ffmpegthumbnailer |
| CPU | stress-ng, corectrl |
| Programming | go, gotools, go-tools, conda |
| NixOS | nvd, nix-output-monitor |
| (uncategorised) | ripgrep, hyprpicker |

Observations:

- `pay-respects` is installed but no shell integration is configured here.
- `corectrl` is installed as a package only; `programs.corectrl` isn't
  enabled, so the polkit helper might be missing.
- `ddcutil` relies on `hardware.i2c.enable` from `system/sysconfig.nix`.
- `jdk25` is installed globally, independent of the Minecraft JDK list.
- `nix-output-monitor` and `nvd` are useful during rebuilds: see
  [deployment.md](deployment.md).

### 3.2 `programs/mouse.nix`

```nix
libratbag-git = inputs.ratbag-git.packages.${pkgs.stdenv.hostPlatform.system}.libratbag-git;
piper-git     = inputs.ratbag-git.packages.${pkgs.stdenv.hostPlatform.system}.piper-git;
services.ratbagd = { enable = true; package = libratbag-git; };
environment.systemPackages = [ piper-git ];
```

Why (from the file header): the last libratbag release (0.18, 2024) in nixpkgs
lacks device files added since, including the author's mouse. The
`ratbag-git` input is the author's own Codeberg flake that builds libratbag and
Piper from upstream Git (`libratbag-src`, `piper-src` in the lock file).

### 3.3 `programs/music.nix`

- Imports `inputs.spicetify-nix.nixosModules.spicetify` **from inside a
  module** (possible because `inputs` comes from `specialArgs`).
- Installs `cider-2`, `vlc`, `mpv`.
- `programs.spicetify`: enabled, theme `spicePkgs.themes.catppuccin`, and 22
  extensions: loopyLoop, shuffle, trashbin, webnowplaying, powerBar,
  volumePercentage, sectionMarker, beautifulLyrics, aiBandBlocker,
  madeForYouShortcut, romajiConvert, spicyLyrics, ytVideo, copyToClipboard,
  history, adblock, savePlaylists, fullScreen, bestMoment, skipStats,
  phraseToPlaylist, copyLyrics.

Spotify itself is unfree (allowed by `allowUnfree`).

## 4. Overlays and fixes (`extra/`)

[`extra/extra_import.nix`](../extra/extra_import.nix) imports only
`fix-broken.nix`. `extra/special.nix` is **not imported**.

### 4.1 `extra/fix-broken.nix`

Arguments: `pkgs` only.

#### Overlays (`nixpkgs.overlays`)

| # | Package | Change | Purpose (from comments) |
| --- | --- | --- | --- |
| 1 | `vulkan-validation-layers` | `overrideAttrs`: prepend `-DUPDATE_DEPS=OFF` to `cmakeFlags` | Build fix: stops CMake trying to fetch dependencies. |
| 2 | `nautilus` | `overrideAttrs`: add `gst-plugins-good` and `gst-plugins-bad` to `buildInputs` | Media previews/thumbnails in Nautilus. Note it refers to `pkgs.gst_all_1` (the final package set) rather than `final`/`prev`. |

> [!NOTE]
> T2.2.0 removed the old Gear Lever wrapper overlay (it depended on the exact
> layout of `makeWrapperArgs`). `gearlever` is now built straight from
> nixpkgs. If it fails to build or launch again, see
> [troubleshooting.md](troubleshooting.md#gear-lever-fails-to-build-or-launch).

#### Other settings

| Setting | Value |
| --- | --- |
| `environment.pathsToLink` | `[ "share/thumbnailers" ]` (thumbnailer definitions in the system profile) |
| `programs.nautilus-open-any-terminal` | `enable = false`, `terminal = "ghostty"` |
| `nixpkgs.config.problems.handlers."gtk+".broken` | `"warn"` |
| `environment.systemPackages` | `nautilus`, `gearlever` |

### 4.2 `extra/special.nix`

```nix
{...}: builtins.trace "🎃 Happy Halloween! 👻" {}
```

A seasonal easter egg (changelog "T1.5.3-SPECIAL: Happy Halloween"). It is
not imported. If imported, it would print a trace message during evaluation and
contribute nothing.

## 5. Home Manager packages

User-level packages and programs (Ghostty, Kitty, Vesktop, OnlyOffice,
fuzzel, swaylock, direnv, Emacs, Alcom/Unity…) are documented in
[home-manager.md](home-manager.md).

## 6. Adding packages

- System-wide, always: append to `environment.systemPackages` in
  `programs/packages.nix` (keep the category comments).
- Feature-gated: put the package inside the relevant `lib.mkIf` in a
  `modules/*.nix` file, or create a new option (see
  [development.md](development.md#adding-a-new-option-module)).
- Per-user: `home.packages` in `home.nix` or a file under `home/`.
- Machine-local: a file in `private/nix/` or `private/home/`.
- Fixes to upstream packages: add an overlay to `extra/fix-broken.nix`.

```nix
# extra/fix-broken.nix: pattern for a new fix
nixpkgs.overlays = [
  # …existing overlays…
  (final: prev: {
    some-package = prev.some-package.overrideAttrs (old: {
      patches = (old.patches or []) ++ [ ./some-fix.patch ];
    });
  })
];
```
