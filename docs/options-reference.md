# Option Reference & `configuration.nix` Switchboard

Every custom option in the repo, and what
[`configuration.nix`](../configuration.nix) sets it to. For how they actually
work, see [modules.md](modules.md).

> [!WARNING]
> Use the paths below. Releases before T2.2.0 documented obsolete paths
> (`nixpii.gpu.profile`, `nixpii.ai.enable`). They aren't valid options and
> fail with "The option `nixpii.gpu' does not exist".

## 1. Full option table

**Set in config** is the value written in `configuration.nix`. A "—" means
it isn't set there, so the module default is used.

### `nixpii.system.flakePath`: [`modules/flake-path.nix`](../modules/flake-path.nix)

| Option | Type | Default | Set in config | Effect |
| --- | --- | --- | --- | --- |
| `flakePath` | str | `"/home/nixpii/NixOS-Public"` | — (commented example) | Location of the flake checkout. Read by `programs.nh.flake`, `system.autoUpgrade.flake` (`"${flakePath}#nixie"`), nixd in Neovim and Emacs, and Emacs `trusted-content`. Warns while left at the default. |

### `nixpii.system.dev`: [`modules/dev.nix`](../modules/dev.nix)

| Option | Type | Default | Set in config | Effect |
| --- | --- | --- | --- | --- |
| `dev.alcom.enable` | bool | `false` | `false` | HM: installs `alcom` + `unityhub` and wraps Unity editors in an FHS env (`modules/imports/alcom.nix`). |
| `dev.unity.enable` | bool | `false` | `false` | Adds `pkgs.unityhub` to `environment.systemPackages`. Mutually exclusive with `alcom` (assertion). |
| `dev.nvim` | null or `"full"`/`"minimal"` | `null` | `"full"` | `null` → `programs.neovim.enable = false`; `"minimal"` → plain Neovim; `"full"` → Neovim + nvf config (`modules/imports/neovim.nix`). |
| `dev.emacs.enable` | bool | `false` | `true` | Master switch for Emacs. Nothing is installed unless this is `true`. |
| `dev.emacs.config` | null or `"full"` | `null` | `"full"` | `"full"` → HM Emacs config (`modules/imports/emacs.nix`) when `enable` is true. Setting it while `enable = false` prints a warning. |
| `dev.emacs.gui` | bool | `false` | `true` | Chooses `pkgs.emacs` (GUI) over `pkgs.emacs-nox`; only relevant with `config = "full"`. |
| `dev.yazi.enable` | bool | `false` | `true` | `programs.yazi.enable`. |
| `dev.lazygit.enable` | bool | `false` | `true` | `programs.lazygit.enable`. |

### `nixpii.system.dev.ai`: [`modules/ai.nix`](../modules/ai.nix)

| Option | Type | Default | Set in config | Effect |
| --- | --- | --- | --- | --- |
| `dev.ai.enable` | bool | `false` | `false` | Master switch; nothing below applies unless `true`. |
| `dev.ai.acceleration` | `"cpu"`/`"rocm"`/`"cuda"` | `"cpu"` | `"rocm"` | Selects `pkgs.ollama`, `ollama-rocm` or `ollama-cuda`. |
| `dev.ai.opencode.enable` | bool | **`true`** | `false` | Installs `pkgs.opencode`. |
| `dev.ai.opencodeDesktop.enable` | bool | **`true`** | `false` | Installs `pkgs.opencode-desktop`. |
| `dev.ai.openWebUI.enable` | bool | `false` | `false` | `services.open-webui.enable`. |
| `dev.ai.rocm.overrideGfx` | null or str | `null` | `"11.0.0"` | `services.ollama.rocmOverrideGfx` (ROCm only). |
| `dev.ai.rocm.hccAmdgpuTarget` | null or str | `null` | — | `HCC_AMDGPU_TARGET` env var for Ollama (ROCm only). |

### `nixpii.system.desktop`: [`modules/desktop.nix`](../modules/desktop.nix)

| Option | Type | Default | Set in config | Effect |
| --- | --- | --- | --- | --- |
| `desktop.plasma6.enable` | bool | **`true`** | `true` | `services.desktopManager.plasma6.enable`. |
| `desktop.gnome.enable` | bool | `false` | `true` | `services.desktopManager.gnome.enable`. |
| `desktop.cosmic.enable` | bool | `false` | `false` | COSMIC desktop + XWayland. |
| `desktop.niri.enable` | bool | **`true`** | `true` | `programs.niri`, XDG portal config, default session `niri` (priority 900; a plain definition overrides it). |
| `desktop.hyprland.enable` | bool | `false` | `false` | `programs.hyprland.enable`. |
| `desktop.noctalia` | null or `"nixpkg"`/`"flake"`/`"disabled"` | `"disabled"` | `"disabled"` | `"nixpkg"` → `pkgs.noctalia-shell`; `"flake"` → package from the `noctalia` input. |

### `nixpii.system.gaming`: [`modules/gaming.nix`](../modules/gaming.nix)

| Option | Type | Default | Set in config | Effect |
| --- | --- | --- | --- | --- |
| `gaming.steam.enable` | bool | `false` | `false` | `programs.steam` with firewall openings. |
| `gaming.steam.variant` | `"full"`/`"minimal"` | `"full"` | `"full"` | `"full"` adds extra libraries, VR env, Proton-GE, SteamTinkerLaunch, protontricks, hidapi. |
| `gaming.steam.millennium.enable` | bool | `false` | `false` | Uses `pkgs.steamWithMillennium` (from nixpkgs) as the Steam package. |
| `gaming.minecraft.enable` | bool | `false` | `false` | Installs Prism Launcher + JDKs. |
| `gaming.minecraft.lunar.enable` | bool | `false` | `false` | Adds `pkgs.lunarclient` (only with `minecraft.enable`). |
| `gaming.minecraft.jdks` | list of package | `[jdk8 jdk11 jdk17 jdk21 jdk25]` | same list | JDKs installed with Minecraft. |
| `gaming.gamemode.enable` | bool | `false` | — | `programs.gamemode` + `pkgs.gamemode`. |

### `nixpii.system.bootloader`: [`modules/bootloader.nix`](../modules/bootloader.nix)

| Option | Type | Default | Set in config | Effect |
| --- | --- | --- | --- | --- |
| `bootloader.systemd-boot.enable` | bool | `false` | `true` | systemd-boot + `canTouchEfiVariables`. |
| `bootloader.grub_minimal.enable` | bool | `false` | `false` | EFI GRUB (`device = "nodev"`), no memtest, `canTouchEfiVariables`. |
| `bootloader.grub_full.enable` | bool | `false` | `false` | EFI GRUB + memtest86 + kernel params + systemd initrd, `canTouchEfiVariables`. |
| `bootloader.grub_enable_os_prober.enable` | bool | `false` | `false` | `boot.loader.grub.useOSProber`. GRUB only. |
| `bootloader.limine.enable` | bool | `false` | `false` | Limine bootloader. |
| `bootloader.plymouth_config.enable` | bool | `false` | `false` | Plymouth with the `blahaj` theme. |

### `nixpii.system.hardware`: [`modules/gpu.nix`](../modules/gpu.nix), [`modules/vr.nix`](../modules/vr.nix)

| Option | Type | Default | Set in config | Effect |
| --- | --- | --- | --- | --- |
| `hardware.gpu.profile` | null or `"generic"`/`"amd"`/`"nvidia"`/`"nvidia-10series"`/`"nvidia-legacy"`/`"nouveau"` | `null` | `"generic"` | Applies the matching driver/kernel profile. |
| `hardware.gpu.specialisations.enable` | bool | `false` | `false` | AMD base + four NVIDIA/Nouveau boot specialisations; ignores `profile`. |
| `hardware.vr.meta.enable` | bool | `false` | `false` | WiVRn, WayVR, SlimeVR; enables nix-ld (`mkDefault`) and adds its VR library list. |

### `nixpii.system.virt`: [`modules/virt.nix`](../modules/virt.nix)

| Option | Type | Default | Set in config | Effect |
| --- | --- | --- | --- | --- |
| `virt.qemu_minimal.enable` | bool | `false` | `false` | libvirtd (nftables) + virtiofsd + virt-manager. |
| `virt.qemu_full.enable` | bool | `false` | `false` | Above + `qemu_full` (no Ceph/docs), swtpm, SPICE USB redirection. |

## 2. Constraints enforced at evaluation time

| Rule | Kind | Source |
| --- | --- | --- |
| **Exactly** one of `grub_minimal`, `grub_full`, `limine`, `systemd-boot` | assertion | `bootloader.nix` |
| `grub_enable_os_prober` not with `limine` or `systemd-boot` | assertion | `bootloader.nix` |
| Not `alcom` and `unity` together | assertion | `dev.nix` |
| Not `qemu_full` and `qemu_minimal` together | assertion | `virt.nix` |
| No GPU profile and no specialisations | warning | `gpu.nix` |
| `profile = "generic"` | warning | `gpu.nix` |
| Specialisations enabled | warning | `gpu.nix` |
| Specialisations **and** profile set (profile ignored) | warning | `gpu.nix` |
| `flakePath` left at its default | warning | `flake-path.nix` |
| `dev.emacs.config` set while `dev.emacs.enable = false` | warning | `dev.nix` |
| ROCm options set while `acceleration != "rocm"` (only when `ai.enable`) | warning | `ai.nix` |

## 3. The current switchboard, summarised

With the committed `configuration.nix`, the effective feature set is:

- **On:** systemd-boot; Plasma 6, GNOME and Niri (Niri as default
  session); Yazi; Lazygit; full nvf Neovim; full Emacs (GUI build, via Home
  Manager); generic GPU profile (produces a warning); `flakePath` default (produces a
  warning until set).
- **Off:** AI/Ollama, Steam, Minecraft, GameMode, VR, QEMU/libvirt,
  Alcom/Unity, COSMIC, Hyprland, Noctalia, Plymouth, GPU specialisations.

## 4. Examples

Typical AMD desktop with gaming and local AI:

```nix
# configuration.nix (inside nixpii.system = { … })
hardware.gpu.profile = "amd";
dev.ai = {
  enable = true;
  acceleration = "rocm";
  rocm.overrideGfx = "11.0.0";   # only if your GPU needs an HSA override
};
gaming = {
  steam.enable = true;           # variant defaults to "full"
  gamemode.enable = true;
};
```

NVIDIA Pascal (GTX 10xx) laptop, minimal extras:

```nix
hardware.gpu.profile = "nvidia-10series";   # also pins linuxPackages_6_12
desktop = { plasma6.enable = true; gnome.enable = false; niri.enable = false; };
```

VM / boot test:

```nix
hardware.gpu.profile = "generic";
dev.ai.enable = false;
```

Overriding a switchboard value from a private module (needs `mkForce`
because `configuration.nix` already defines it at normal priority):

```nix
# private/nix/gpu.nix
{ lib, ... }: {
  nixpii.system.hardware.gpu.profile = lib.mkForce "amd";
}
```
