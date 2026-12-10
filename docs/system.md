# Base System (`system/`, `users/`, `theme/`)

Everything in these folders is always on. There's no `nixpii.system.*`
switch for any of it. Host-specific bits (hostname, hardware file) are in
[hosts.md](hosts.md).

- Related: [Architecture](architecture.md) · [Packages](packages.md) ·
  [Modules](modules.md)

## `system/` overview

[`system/sys_import.nix`](../system/sys_import.nix):

```nix
imports = [
  ./sysconfig.nix
  ./services.nix
  ./hardware-configuration.nix
  #./hw-test.nix # TODO: Comment
  ./firewall.nix
  ./xdg.nix
];
```

| File | Responsibility |
| --- | --- |
| `sysconfig.nix` | Hostname, NetworkManager, Bluetooth/i2c/uinput, locales, Nix daemon settings, GC, auto-upgrade, zram, env vars, OVMF firmware files. |
| `services.nix` | Audio, SSH, Flatpak, GNOME services, Ly display manager, Avahi, chrony, smartd, ydotool, usbmuxd, etc. |
| `hardware-configuration.nix` | Placeholder that **throws**; must be replaced per machine. See [hosts.md](hosts.md). |
| `hw-test.nix` | tmpfs-root test hardware (commented out). See [hosts.md](hosts.md). |
| `firewall.nix` | nftables firewall, Tailscale, DNS-over-TLS via systemd-resolved, wait-online tweaks. |
| `xdg.nix` | XDG portals and `xwayland-satellite`. |

---

## `system/sysconfig.nix`

### Networking and hardware

| Setting | Value |
| --- | --- |
| `networking.hostName` | `"nixie"` |
| `networking.networkmanager.enable` | `true` |
| `networking.modemmanager.enable` | `true` |
| `hardware.bluetooth` | enabled; `General.Experimental = true`, `FastConnectable = true`; `Policy.AutoEnable = true` |
| `hardware.i2c.enable` | `true` (probably for `ddcutil` monitor control) |
| `hardware.uinput.enable` | `true` |
| `hardware.usb-modeswitch.enable` | `true` |
| `services.udev.packages` | `[ liquidctl ]` |

### Locale and time

| Setting | Value |
| --- | --- |
| `i18n.defaultLocale` | `en_GB.UTF-8` |
| `i18n.supportedLocales` | `C`, `en_US`, `en_GB`, `hu_HU`, `de_DE`, `pl_PL` (all UTF-8) |
| `time.timeZone` | `Europe/Budapest` |

Per-category user locales (Hungarian monetary/paper/measurement) are set in
Home Manager (`home.language` in [`home.nix`](../home.nix)).

### Nix daemon, GC, upgrades

| Setting | Value | Notes |
| --- | --- | --- |
| `nix.settings.experimental-features` | `nix-command`, `flakes` | |
| `nix.settings.download-buffer-size` | `134217728` (128 MiB) | |
| `nix.settings.auto-optimise-store` | `true` | |
| `nix.settings.max-jobs` | `"auto"` | |
| `nix.gc` | automatic, `weekly`, `--delete-older-than 7d` | Old generations disappear after a week; see [deployment.md § rollback](deployment.md#8-rolling-back). |
| `nix.optimise.automatic` | `true` | |
| `system.autoUpgrade` | enabled, `weekly`, `flake = "${config.nixpii.system.flakePath}#nixie"` | Rebuilds from the local checkout set by [`flakePath`](options-reference.md). |

### Environment

| Setting | Value |
| --- | --- |
| `environment.sessionVariables.NIXOS_OZONE_WL` | `"1"` (Wayland for Chromium/Electron) |
| `environment.sessionVariables.SSL_CERT_FILE`, `CURL_CA_BUNDLE` | `/etc/ssl/certs/ca-bundle.crt` (changelog T2.1.5 "specific fix") |
| `environment.variables.EDITOR` | `"nvim"` |
| `environment.etc.hosts.enable` | `true` |

### Security

- `security.pam.services.swaylock = {}`: PAM service so `swaylock` (enabled
  in Home Manager) can authenticate.
- `security.sudo.wheelNeedsPassword = true`.

### Swap

```nix
zramSwap = { enable = true; algorithm = "zstd"; memoryPercent = 20; priority = 100; };
```

### OVMF firmware for VMs

```nix
ovmf = pkgs.OVMF.override {
  secureBoot = true; fdSize4MB = true; fdSize2MB = false;
  systemManagementModeRequired = true; tpmSupport = true; msVarsTemplate = true;
};
environment.etc."ovmf/OVMF_CODE.fd".source    = "${ovmf.fd}/FV/OVMF_CODE.fd";
environment.etc."ovmf/OVMF_VARS.ms.fd".source = "${ovmf.fd}/FV/OVMF_VARS.ms.fd";
```

Provides Secure Boot + TPM-capable UEFI firmware at stable paths for
libvirt/QEMU guests (e.g. Windows 11). This is built even when the
virtualisation module is disabled. Because of the override it's likely built
locally rather than fetched from the cache.

---

## `system/services.nix`

| Service / option | Configuration |
| --- | --- |
| `services.libinput` | enabled |
| `services.pipewire` | enabled with PulseAudio and ALSA (incl. 32-bit) compatibility; `security.rtkit.enable` |
| `services.openssh` | enabled (defaults; no hardening options set here) |
| `services.smartd` | enabled (disk health monitoring; `smartmontools` is also installed) |
| `services.flatpak` | enabled (imperative Flatpak; declarative flatpak was removed in V1.4) |
| `services.blueman` | enabled |
| `security.polkit` | enabled |
| `services.gnome.gnome-keyring` | enabled; `programs.seahorse.enable = false` |
| `services.gnome.*` | `core-apps`, `core-developer-tools`, `tinysparql`, `localsearch` on; `games` off. Comment: "GNOME Settings to use with Niri". |
| `environment.gnome.excludePackages` | `gnome-tour`, `gnome-manuals` |
| `services.upower`, `services.pcscd` | enabled |
| `services.chrony` | enabled, `servers = config.networking.timeServers` |
| `services.usbmuxd` | enabled with `pkgs.usbmuxd2` (iOS devices) |
| `services.displayManager.ly` | see below |
| `services.avahi` | enabled, `nssmdns4 = true`, `nssmdns6 = false`, `openFirewall = true` |
| `programs.ydotool` | enabled (user in `ydotool` group) |

### Ly display manager

```nix
services.displayManager.ly = {
  enable = true; x11Support = true;
  settings = {
    animation = "matrix"; animation_timeout_sec = 0;
    bigclock = "en"; full_color = true; bigclock_seconds = false;
    hide_borders = true; blank_password = true; clock = "%Y-%m-%d %H:%M:%S";
    margin_box_h = 6; margin_box_v = 3; input_len = 40;
    max_desktop_len = 100; max_login_len = 255; max_password_len = 255;
    save = true; load = true; default_user = "nixpii";
  };
};
```

Ly lists every session installed by `modules/desktop.nix`; the default is
`niri` while Niri is enabled (overridable, see [modules.md](modules.md#modulesdesktopnix-desktops--compositors)). `default_user = "nixpii"` is
user-specific, so change it when adapting the flake.

> [!NOTE]
> The meaning of each Ly setting (e.g. `blank_password`) is defined by Ly
> itself; consult the Ly documentation for the version in your nixpkgs.

---

## `system/firewall.nix`

```mermaid
flowchart LR
  subgraph Host
    NFT[nftables firewall<br/>checkReversePath = loose]
    TS[tailscaled<br/>TS_DEBUG_FIREWALL_MODE=nftables]
    RES[systemd-resolved<br/>DoT + DNSSEC → 1.1.1.1 / 1.0.0.1]
  end
  TS -- "tailscale0 trusted<br/>UDP tailscale port open" --> NFT
  VIRBR[virbr0] -- trusted --> NFT
```

| Setting | Value |
| --- | --- |
| `networking.nftables.enable` | `true` |
| `networking.firewall.enable` | `true` |
| `networking.firewall.checkReversePath` | `"loose"` (probably for Tailscale exit nodes/subnets) |
| `networking.firewall.trustedInterfaces` | `config.services.tailscale.interfaceName`, `"virbr0"` |
| `networking.firewall.allowedUDPPorts` | `config.services.tailscale.port` |
| `networking.firewall.allowedTCPPorts` | `[]` |
| `networking.nameservers` | `1.1.1.1`, `1.0.0.1` |
| `services.tailscale.enable` | `true` |
| `systemd.services.tailscaled` env | `TS_DEBUG_FIREWALL_MODE=nftables` |
| `services.resolved.settings.Resolve` | `DNS = 1.1.1.1#one.one.one.one, 1.0.0.1#one.one.one.one`; `FallbackDNS` (same two servers); `DNSSEC = "yes"`; `DNSOverTLS = "yes"`; `Domains = "~."` |
| `systemd.network.wait-online.enable` | `false` |
| `boot.initrd.systemd.network.wait-online.enable` | `false` |

Other modules also open ports: Avahi, LocalSend (`programs/packages.nix`),
Steam (`gaming.nix`), WiVRn (`vr.nix`), all via their own `openFirewall`
options. SSH opens port 22 by NixOS default. **(upstream default)**

> [!WARNING]
> With strict `DNSOverTLS = "yes"` and `DNSSEC = "yes"`, captive portals and
> networks that block port 853 will fail to resolve names. See
> [troubleshooting.md](troubleshooting.md#dns-doesnt-resolve).

---

## `system/xdg.nix`

```nix
environment.systemPackages = [ pkgs.xwayland-satellite ];
xdg.portal = {
  enable = true;
  extraPortals = [ kdePackages.xdg-desktop-portal-kde xdg-desktop-portal-gtk xdg-desktop-portal-gnome ];
};
```

Portal routing (which backend handles which interface) is configured in
`modules/desktop.nix` when Niri is enabled.

---

## Users

[`users/users_import.nix`](../users/users_import.nix) imports
[`users/users.nix`](../users/users.nix).

| User | Details |
| --- | --- |
| `nixpii` | `isNormalUser`, UID 1000, primary group `nixpii` (GID 1000, declared via `users.groups.nixpii`), home `/home/nixpii`, shell `pkgs.zsh`. Extra groups: `wheel`, `kvm`, `libvirt`, `dialout`, `libvirtd`, `ydotool`, `video`, `render`. |
| `fish` | `isNormalUser`, groups `wheel`, `video`, `render`, shell `pkgs.fish`; `programs.fish.enable = true`. Comment: "Experimenting setting Fish as the default shell, may revert" (changelog T2.1.0). |
| `root` | shell `pkgs.bash` |

Additionally, `programs/packages.nix` sets `programs.zsh.enable = true` and
`users.defaultUserShell = pkgs.zsh`.

Notes:

- **No passwords** or `hashedPassword`s are declared. After installation set
  them with `passwd` (or declare `hashedPasswordFile` in a private module, see
  [secrets.md](secrets.md)).
- Only `nixpii` has a Home Manager configuration; `fish` has none.

---

## Theme, fonts and system-wide catppuccin

[`theme/theme_import.nix`](../theme/theme_import.nix) imports `fonts.nix` and
`theming.nix`.

### `theme/fonts.nix`

Installs fonts via `fonts.packages`: Noto (+CJK sans, colour emoji),
Liberation, Fira Code (+symbols), Dina, Proggy, Nerd Fonts (`symbols-only`,
`_0xproto`, `ubuntu`, `ubuntu-mono`, `jetbrains-mono`, `fira-code`,
`adwaita-mono`, `ubuntu-sans`), corefonts, vista-fonts, gyre, Inter, DejaVu,
FreeFont, Gentium, Terminus, ubuntu-classic. `fonts.fontDir.enable` and `decompressFonts` are `true`
(creates `/run/current-system/sw/share/X11/fonts`).

`0xProto Nerd Font` is the font used by Ghostty and Kitty in `home.nix`.

### `theme/theming.nix`

```nix
catppuccin = {
  enable = false;
  autoEnable = false;
  flavor = "macchiato";
};
```

System-level catppuccin (from `catppuccin.nixosModules.catppuccin`) is
**disabled**; theming is done in Home Manager instead
([home-manager.md § theming](home-manager.md#4-homethemingnix)).

