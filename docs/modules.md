# Custom Modules (`modules/`)

Every file in [`modules/`](../modules), one by one. If you just want the list
of options, that's in [options-reference.md](options-reference.md). This page
is about how each module works, what it touches, and where it can bite you.

- Related: [Architecture § design patterns](architecture.md#5-design-patterns-used) ·
  [Home Manager](home-manager.md)

## Contents

- [`modules/modules.nix`: aggregator](#modulesmodulesnix-aggregator)
- [`modules/flake-path.nix`: flake location](#modulesflake-pathnix-flake-location)
- [`modules/gpu.nix`: GPU profiles](#modulesgpunix-gpu-profiles)
- [`modules/ai.nix`: AI / Ollama](#modulesainix-ai--ollama)
- [`modules/bootloader.nix`: bootloader & splash](#modulesbootloadernix-bootloader--splash)
- [`modules/desktop.nix`: desktops & compositors](#modulesdesktopnix-desktops--compositors)
- [`modules/dev.nix`: development tools](#modulesdevnix-development-tools)
- [`modules/gaming.nix`: Steam, Minecraft, GameMode](#modulesgamingnix-steam-minecraft-gamemode)
- [`modules/vr.nix`: VR (Meta Quest / WiVRn)](#modulesvrnix-vr-meta-quest--wivrn)
- [`modules/virt.nix`: QEMU / libvirt](#modulesvirtnix-qemu--libvirt)
- [`modules/imports/neovim.nix`: nvf Neovim](#modulesimportsneovimnix-nvf-neovim)
- [`modules/imports/emacs.nix`: Emacs (Home Manager)](#modulesimportsemacsnix-emacs-home-manager)
- [`modules/imports/alcom.nix`: Alcom & Unity (Home Manager)](#modulesimportsalcomnix-alcom--unity-home-manager)
- [`modules/on-hold/`: parked code](#moduleson-hold-parked-code)

## Module map

```mermaid
flowchart LR
  CFG[configuration.nix] -->|"${inputs.modules}/modules.nix"| AGG[modules.nix]
  AGG --> FP[flake-path.nix<br/>flakePath]
  AGG --> GPU[gpu.nix<br/>hardware.gpu]
  AGG --> AI[ai.nix<br/>dev.ai]
  AGG --> BL[bootloader.nix<br/>bootloader]
  AGG --> VIRT[virt.nix<br/>virt]
  AGG --> VR[vr.nix<br/>hardware.vr]
  AGG --> DEV[dev.nix<br/>dev.*]
  AGG --> NV[imports/neovim.nix]
  AGG --> DT[desktop.nix<br/>desktop]
  AGG --> GM[gaming.nix<br/>gaming]
  HOME[home.nix] --> AL[imports/alcom.nix]
  HOME --> EM[imports/emacs.nix]
  DEV -. "dev.nvim" .-> NV
  DEV -. "osConfig…dev.alcom" .-> AL
  DEV -. "osConfig…dev.emacs" .-> EM
  GM -. "PRESSURE_VESSEL_IMPORT_OPENXR_1_RUNTIMES" .-> VR
  OH[on-hold/emacs.nix]:::off
  classDef off stroke-dasharray: 5 5
```

Dashed node = not imported anywhere.

---

## `modules/modules.nix`: aggregator

```nix
{...}: {
  imports = [
    ./flake-path.nix ./gpu.nix ./ai.nix ./bootloader.nix ./virt.nix ./vr.nix
    ./dev.nix ./imports/neovim.nix ./desktop.nix ./gaming.nix
  ];
}
```

- Imported from `configuration.nix` as `"${inputs.modules}/modules.nix"`, i.e.
  through the non-flake `modules` path input (see
  [flake.md § local path inputs](flake.md#4-local-path-inputs)).
- Order doesn't matter for the module system; it's shown here as written.
- Not imported here: `imports/emacs.nix` and `imports/alcom.nix` (Home Manager
  modules, imported by `home.nix`) and everything in `on-hold/`.

---

## `modules/flake-path.nix`: flake location

**Namespace:** `nixpii.system.flakePath` · **Arguments:** `config options lib`

### Purpose

One place for "where is this flake checked out". Before T2.2.0 the path was
hard-coded twice, differently (`~/NixOS-Public` for nh/auto-upgrade,
`~/.nixos` for nixd).

### Option

| Option | Type | Default |
| --- | --- | --- |
| `flakePath` | str | `"/home/nixpii/NixOS-Public"` |

### Consumers

| Where | Uses |
| --- | --- |
| `programs/packages.nix` | `programs.nh.flake = config.nixpii.system.flakePath` (→ `NH_OS_FLAKE`) |
| `system/sysconfig.nix` | `system.autoUpgrade.flake = "${flakePath}#nixie"` |
| `modules/imports/neovim.nix` | nixd `builtins.getFlake "${flakePath}"` expressions |
| `modules/imports/emacs.nix` | nixd expressions and Emacs `trusted-content` (via `osConfig`) |

### The "not set" warning

```nix
usingDefault = options.nixpii.system.flakePath.highestPrio >= 1500;
config = lib.mkIf usingDefault { warnings = [ "nixpii.system.flakePath is not set…" ]; };
```

`highestPrio` is the priority of the strongest definition of the option.
Option defaults live at priority 1500, so `>= 1500` means nobody set it. Any
explicit assignment, even to the default value, silences the warning:

```nix
# configuration.nix (inside nixpii.system = { … }) or a private module
flakePath = "/home/yourname/NixOS-Public";
```

`configuration.nix` ships this line commented out, so fresh clones get the
warning until the user decides where the flake lives.

---

## `modules/gpu.nix`: GPU profiles

**Namespace:** `nixpii.system.hardware.gpu` · **Arguments:** `config lib pkgs`

### Purpose

Selects graphics drivers, firmware, kernel series and related nixpkgs flags
from a single enum, with an optional "universal" mode that bakes several GPU
variants into one system as boot specialisations.

### Options

| Option | Type | Default |
| --- | --- | --- |
| `profile` | `nullOr (enum ["generic" "amd" "nvidia" "nvidia-10series" "nvidia-legacy" "nouveau"])` | `null` |
| `specialisations.enable` | bool (`mkEnableOption`) | `false` |

### Always-applied configuration

Regardless of the profile, the module sets:

| Setting | Value | Notes |
| --- | --- | --- |
| `nixpkgs.config.allowUnfree` | `true` | Also set in `programs/packages.nix`. |
| `nixpkgs.config.nvidia.acceptLicense` | `true` | Comment: accepting the license doesn't install NVIDIA. |
| `hardware.graphics.enable` / `enable32Bit` | `true` | 32-bit needed for Steam/Wine. |
| `hardware.enableRedistributableFirmware` | `true` | |
| `hardware.firmware` | `[ pkgs.linux-firmware ]` | |
| `boot.kernelPackages` | `lib.mkDefault pkgs.linuxPackages` | Default LTS-tracking kernel at priority 1000. |

> [!NOTE]
> Because the default is `mkDefault`, a normal
> `boot.kernelPackages = pkgs.linuxPackages_latest;` anywhere else wins. The
> `nvidia-10series`, `nvidia-legacy` and `nouveau` profiles still pin their
> kernels with `mkForce`, so those pins win over your choice. That's on purpose,
> since the legacy drivers need those kernels. If another module also sets
> the kernel with `mkDefault` to a *different* value, evaluation reports a
> conflict; set it normally to resolve it.

### Profiles

Profiles are plain attribute sets in a `let` block, applied with one
`lib.mkIf` per profile.

| Profile | `videoDrivers` | Kernel | Extra |
| --- | --- | --- | --- |
| `generic` | — | default (`mkDefault`) | Nothing; meant for VMs, Intel or testing. |
| `amd` | `amdgpu` | default | `hardware.amdgpu.opencl.enable`, `overdrive.enable`; `nixpkgs.config.rocmSupport = true`. |
| `nvidia` | `nvidia` | default | `hardware.nvidia`: `open = true`, `branch = "stable"`, modesetting on, power management off, `nvidiaSettings`. Turing+ (RTX, GTX 16xx). |
| `nvidia-10series` | `nvidia` | `mkForce linuxPackages_6_12` | `open = false`, `branch = "legacy_580"`. Pascal. |
| `nvidia-legacy` | `nvidia` | `mkForce linuxPackages_6_6` | `open = false`, `branch = "legacy_470"`. Kepler (GTX 600/700). |
| `nouveau` | `nouveau` | `mkForce linuxPackages_6_12` | Open-source driver. |

> [!NOTE]
> `nixpkgs.config.rocmSupport = true` in the `amd` profile changes how many
> nixpkgs packages are built (ROCm-enabled variants), which can cause large
> local builds if binaries aren't cached (probably).

> [!NOTE]
> `hardware.nvidia.branch` is used here as the driver selector. Whether that
> option name exists depends on the locked nixpkgs revision; in older nixpkgs
> the equivalent was `hardware.nvidia.package` (not tested).

### Single-profile mode

```nix
(lib.mkIf (!cfg.specialisations.enable && cfg.profile == "amd") profiles.amd)
```

Exactly one such branch can be true. With `profile = null` and no
specialisations, only the common block applies and a warning is printed.

### Universal (specialisation) mode

When `specialisations.enable = true`:

```mermaid
flowchart TD
  BASE[Base system = profiles.amd] --> S1[specialisation.nvidia<br/>tag NVIDIA-Open]
  BASE --> S2[specialisation.nvidia-10series<br/>tag NVIDIA-10Series]
  BASE --> S3[specialisation.nvidia-legacy<br/>tag NVIDIA-Legacy]
  BASE --> S4[specialisation.nvidia-nouveau<br/>tag NVIDIA-Fallback]
```

- The base generation is configured with `profiles.amd`.
- Each specialisation inherits the full parent configuration (NixOS default
  `inheritParentConfig = true`) and merges its profile plus overrides:
  `services.xserver.videoDrivers = mkForce [...]`,
  `hardware.amdgpu.{opencl,overdrive}.enable = mkForce false`,
  `nixpkgs.config.rocmSupport = mkForce false`, and a `system.nixos.tags`
  entry so the boot menu label identifies the variant.
- `cfg.profile` is ignored; a warning says so if both are set.
- Every specialisation is a complete system closure → large disk usage and
  build time (warned about in the option text and at evaluation).

### Warnings emitted

| Condition | Message gist |
| --- | --- |
| `profile == null && !specialisations.enable` | "No GPU profile has been selected." |
| `specialisations.enable` | Universal mode increases closure size. |
| `specialisations.enable && profile != null` | Profile is ignored. |
| `profile == "generic" && !specialisations.enable` | Generic is meant for VMs/testing. |

The committed `configuration.nix` uses `"generic"`, so every build prints the
last warning. Since T2.2.0 the messages use the real
`nixpii.system.hardware.gpu.*` paths.

### Interactions

- `modules/ai.nix`: choose `acceleration = "rocm"` with `amd`, `"cuda"` with
  `nvidia*`. Nothing enforces this pairing.
- `users/users.nix` puts `nixpii` in `video` and `render` groups.
- `system/sysconfig.nix` sets `NIXOS_OZONE_WL=1`, which matters for Electron on
  Wayland with any profile.

---

## `modules/ai.nix`: AI / Ollama

**Namespace:** `nixpii.system.dev.ai` · **Arguments:** `config lib pkgs`

### Purpose

Installs and runs a local LLM stack: Ollama with the right hardware backend,
optional OpenCode CLI/desktop, and optional Open WebUI.

### Implementation

```nix
ollamaPackage =
  if cfg.acceleration == "rocm" then pkgs.ollama-rocm
  else if cfg.acceleration == "cuda" then pkgs.ollama-cuda
  else pkgs.ollama;
```

Everything is wrapped in `lib.mkIf cfg.enable (lib.mkMerge [ … ])`:

1. **Packages:** `ollamaPackage`, plus `pkgs.opencode` / `pkgs.opencode-desktop`
   via `lib.optional` when their toggles are true (both default **true**).
2. **Service:** `services.ollama.enable = true; package = ollamaPackage;`
   `environmentVariables.HCC_AMDGPU_TARGET` only when
   `acceleration == "rocm"` **and** `rocm.hccAmdgpuTarget != null`
   (`lib.optionalAttrs`).
3. **GFX override:** `services.ollama.rocmOverrideGfx = cfg.rocm.overrideGfx`
   only for ROCm with a non-null value.
4. **Open WebUI:** `services.open-webui.enable = cfg.openWebUI.enable`.
5. **Warning:** if ROCm-specific options are set but acceleration isn't
   `"rocm"`.

### Notes and pitfalls

- `configuration.nix` sets `acceleration = "rocm"` and
  `rocm.overrideGfx = "11.0.0"` but `enable = false`, so nothing is applied.
- `rocmOverrideGfx = "11.0.0"` corresponds to an RDNA3 `gfx1100` override
  (going by the HSA naming); only set it if your GPU needs it.
- Open WebUI is enabled with no further settings; listening address and port
  are nixpkgs defaults (not tested).

### Example

```nix
nixpii.system.dev.ai = {
  enable = true;
  acceleration = "cuda";
  opencodeDesktop.enable = false;
  openWebUI.enable = true;
};
```

---

## `modules/bootloader.nix`: bootloader & splash

**Namespace:** `nixpii.system.bootloader` · **Arguments:** `config lib pkgs`

### Options

`grub_minimal.enable`, `grub_full.enable`, `grub_enable_os_prober.enable`,
`systemd-boot.enable`, `limine.enable`, `plymouth_config.enable`: all
`mkEnableOption` (default `false`).

### Implementation

```nix
enabledBootloadersCount = lib.count (x: x) [
  cfg.grub_minimal.enable cfg.grub_full.enable cfg.limine.enable cfg.systemd-boot.enable
];
```

| Block | Condition | Settings |
| --- | --- | --- |
| Assertions | always | see table below |
| GRUB minimal | `grub_minimal.enable` | `boot.loader.grub = { enable; device = "nodev"; efiSupport; copyKernels; memtest86.enable = false; }`; `boot.loader.efi.canTouchEfiVariables = true` |
| GRUB full | `grub_full.enable` | Same GRUB settings with `memtest86.enable = true`; `boot.loader.efi.canTouchEfiVariables = true`; `boot.loader.limine.enable = false`; `boot.kernelParams = [ "drm.panic_screen=qr_code" "panic=0" "systemd.show_status=auto" "boot.shell_on_fail" ]`; `boot.initrd.systemd.enable = true`. |
| os-prober | `grub_enable_os_prober.enable` | `boot.loader.grub.useOSProber = true` |
| Limine | `limine.enable` | `boot.loader.limine.enable = true` |
| Plymouth | `plymouth_config.enable` | `boot.plymouth = { enable; theme = "blahaj"; themePackages = [ pkgs.plymouth-blahaj-theme ]; }` |
| systemd-boot | `systemd-boot.enable` | `boot.loader.systemd-boot.enable`; `boot.loader.efi.canTouchEfiVariables = true` |

### Assertions

| Assertion | Message |
| --- | --- |
| `enabledBootloadersCount == 1` | "Enable exactly one bootloader option (…). Currently enabled: N."; catches both zero and two-or-more |
| `!(os_prober && limine)` | "Nice try, but os-prober can't be enabled when limine is enabled…" |
| `!(os_prober && systemd-boot)` | "Nice try, but os-prober can't be enabled when systemd-boot is enabled…" |

### Pitfalls

- `grub_enable_os_prober` with no GRUB variant enabled isn't asserted; it just
  sets an unused GRUB option.
- `grub_minimal`/`grub_full` assume an **EFI** system (`device = "nodev"`,
  `efiSupport = true`) and both set `boot.loader.efi.canTouchEfiVariables =
  true`. On firmware that refuses NVRAM writes, use
  `boot.loader.grub.efiInstallAsRemovable` instead (with `lib.mkForce false` on
  `canTouchEfiVariables`).
- `grub_full` enables systemd in the initrd, which changes initrd behaviour
  for everything (LUKS prompts, etc.).

---

## `modules/desktop.nix`: desktops & compositors

**Namespace:** `nixpii.system.desktop` · **Arguments:** `config lib pkgs inputs`

### Options

| Option | Type | Default |
| --- | --- | --- |
| `plasma6.enable` | bool | **`true`** |
| `gnome.enable` | bool | `false` |
| `niri.enable` | bool | **`true`** |
| `hyprland.enable` | bool | `false` |
| `cosmic.enable` | bool | `false` |
| `noctalia` | `nullOr (enum ["nixpkg" "flake" "disabled"])` | `"disabled"` |

### Implementation

| Condition | Settings |
| --- | --- |
| `plasma6.enable` | `services.desktopManager.plasma6.enable = true` |
| `gnome.enable` | `services.desktopManager.gnome.enable = true` |
| `niri.enable` | `programs.niri.enable = true`; `xdg.portal.config` (below); `services.displayManager.defaultSession = lib.mkOverride 900 "niri"` |
| `hyprland.enable` | `programs.hyprland.enable = true` |
| `cosmic.enable` | `services.desktopManager.cosmic.enable = true`; `.xwayland.enable = true` |
| `noctalia == "nixpkg"` | `environment.systemPackages = [ pkgs.noctalia-shell ]` |
| `noctalia == "flake"` | `environment.systemPackages = [ inputs.noctalia.packages.${system}.default ]` |

XDG portal routing set when Niri is enabled:

```nix
xdg.portal.config = {
  common.default = [ "gtk" ];
  niri."org.freedesktop.impl.portal.FileChooser" = [ "gtk" ];
  kde.default    = [ "kde" ];
  cosmic.default = [ "cosmic" ];
};
```

The portal *backends* themselves (`kde`, `gtk`, `gnome`) are installed by
[`system/xdg.nix`](../system/xdg.nix), not by this module.

### Interactions and pitfalls

- The display manager is **Ly**, configured in
  [`system/services.nix`](../system/services.nix); this module only picks the
  default session.
- Niri and Plasma 6 are both on by default; the config is Niri-centred, so
  Niri is the default session. Priority 900 beats the `mkDefault` (1000) a
  desktop module may set, but a normal definition overrides it:
  `services.displayManager.defaultSession = "plasma";`.
- Niri-related helpers live elsewhere: `xwayland-satellite`
  (`system/xdg.nix`), `fuzzel`, `swaylock`, `swaync` (`home.nix`), and
  `swaybg`, `cliphist`, `grim`, `slurp` etc. (`programs/packages.nix`). There
  is no Niri `config.kdl` in the repository; that's user-managed or private.
- `null` is accepted for `noctalia` and behaves like `"disabled"`.
- The README warning: Noctalia is disabled by default (changelog: compile
  requirements on laptops) and must be re-enabled for window-manager users.

---

## `modules/dev.nix`: development tools

**Namespace:** `nixpii.system.dev` (except `dev.ai`, see above) ·
**Arguments:** `config lib pkgs`

### Implementation

| Condition | Settings |
| --- | --- |
| always | assertion: not `alcom.enable && unity.enable` |
| `dev.nvim == null` | `programs.neovim.enable = false` |
| `dev.nvim == "minimal"` | `programs.neovim.enable = true` |
| `dev.nvim == "full"` | handled by `imports/neovim.nix` |
| `dev.alcom.enable` | `{}` here; implemented in HM by `imports/alcom.nix` |
| `dev.unity.enable` | `environment.systemPackages = [ pkgs.unityhub ]` |
| `dev.yazi.enable` | `programs.yazi.enable = true` |
| `dev.lazygit.enable` | `programs.lazygit.enable = true` |
| `dev.emacs.*` | options only; consumed by HM `imports/emacs.nix` |
| `!dev.emacs.enable && dev.emacs.config != null` | warning: Emacs config chosen but Emacs not enabled |

### Pitfalls

- Emacs needs **both** `dev.emacs.enable = true` and
  `dev.emacs.config = "full"` (the only accepted non-null value since T2.2.0).
- `system/sysconfig.nix` sets `EDITOR = "nvim"` unconditionally, even with
  `dev.nvim = null`.
- `programs/packages.nix` installs Neovim-adjacent tooling (`nodejs`,
  `python3`, `gcc`, `luajitPackages.nvim-cmp`, `vimPlugins.image-nvim`, LSPs)
  independent of `dev.nvim`.

---

## `modules/gaming.nix`: Steam, Minecraft, GameMode

**Namespace:** `nixpii.system.gaming` · **Arguments:** `config lib pkgs inputs` (`inputs` is no longer used)

### Let bindings

```nix
steamBasePackage = if steam.millennium.enable then pkgs.steamWithMillennium else pkgs.steam;
steamFullPackage = steamBasePackage.override {
  extraLibraries = p: with p; [ libvdpau libpulseaudio libxkbcommon libXcursor libXi
    libXinerama libXScrnSaver libXrandr libpng libvorbis libkrb5 keyutils stdenv.cc.cc.lib ];
  extraProfile = ''
    export PRESSURE_VESSEL_IMPORT_OPENXR_1_RUNTIMES=1   # Monado/WiVRn in Steam
    unset TZ                                            # VRChat timezone fix
  '';
};
```

Since T2.2.0 Millennium comes straight from nixpkgs (`pkgs.steamWithMillennium`);
the former `millennium` flake input and its overlay are gone.

### Implementation

| Condition | Settings |
| --- | --- |
| `steam.enable` | `programs.steam = { enable; remotePlay.openFirewall; localNetworkGameTransfers.openFirewall; package = full ? steamFullPackage : steamBasePackage; }` |
| `steam.enable && variant == "full"` | `programs.steam.protontricks.enable`; `extraPackages = [ pkgs.hidapi ]`; `extraCompatPackages = [ steamtinkerlaunch proton-ge-bin ]` |
| `gamemode.enable` | `programs.gamemode.enable = true`; `pkgs.gamemode` in system packages |
| `minecraft.enable` | `prismlauncher` + (`lunarclient` if `lunar.enable`) + `cfg.minecraft.jdks` |

### Notes

- `minecraft.jdks` has `defaultText` for documentation because its default
  references `pkgs`.
- `configuration.nix` repeats the default JDK list explicitly (it uses `pkgs`
  from its own arguments).
- `minecraft.lunar.enable` without `minecraft.enable` doesn'thing.
- VR-related Steam settings here complement `modules/vr.nix`
  (`services.wivrn.steam.importOXRRuntimes`) and the OpenVR path file written by
  `home.nix` (OpenComposite).
- Changelog V2.0.0: Gamescope was removed "due to NVIDIA bugs".

---

## `modules/vr.nix`: VR (Meta Quest / WiVRn)

**Namespace:** `nixpii.system.hardware.vr` · **Arguments:**
`config lib pkgs nixpkgs-stable`

### Implementation (when `meta.enable`)

```nix
services.wivrn = {
  enable = true; openFirewall = true; autoStart = true; highPriority = true;
  steam.enable = true; steam.importOXRRuntimes = true;
  package = nixpkgs-stable.wivrn;          # from specialArgs, NOT pkgs
};
environment.systemPackages = [ pkgs.wayvr pkgs.slimevr ];
programs.nix-ld.enable = lib.mkDefault true;
programs.nix-ld.libraries = with pkgs; [ /* ~45 runtime libraries */ ];
```

The `nix-ld` list groups libraries by purpose: general runtime (`zlib`,
`zstd`, `openssl`, `curl`, `glib`…), Vulkan/GL/DRM, Wayland/input, X11,
GTK/GUI, audio (`alsa-lib`, `libpulseaudio`, `pipewire`), USB (`libusb1`,
`systemd` for libudev), D-Bus, `ffmpeg`, `SDL2`, `fuse3`, `nspr`/`nss`.

### Pitfalls

- nix-ld is enabled with `mkDefault`: if another module already configures
  nix-ld, the VR libraries are simply **added** (list options merge); if
  nothing does, VR turns nix-ld on with just these libraries. A module that
  sets `programs.nix-ld.enable = false;` normally still wins.
- WiVRn comes from `nixpkgs-stable`, which is an unconfigured package set
  (no overlays, no `allowUnfree` from the system config).
- `nixpkgs-xr.nixosModules.nixpkgs-xr` is imported unconditionally in
  `flake.nix`, regardless of this option. A `flake.nix` TODO notes the VR
  workflow should be redone so users don't compile the VR stack needlessly.
- `home.nix` always writes `~/.config/openvr/openvrpaths.vrpath` pointing at
  `pkgs.opencomposite`, even when VR is disabled.

---

## `modules/virt.nix`: QEMU / libvirt

**Namespace:** `nixpii.system.virt` · **Arguments:** `config lib pkgs`

| Condition | Settings |
| --- | --- |
| always | assertion: not both `qemu_full` and `qemu_minimal` |
| `qemu_full.enable` | `virtualisation.libvirtd = { enable; firewallBackend = "nftables"; qemu = { vhostUserPackages = [ virtiofsd ]; swtpm.enable; package = pkgs.qemu_full.override { cephSupport = false; enableDocs = false; }; }; }`; `virtualisation.spiceUSBRedirection.enable`; `programs.virt-manager.enable` |
| `qemu_minimal.enable` | libvirtd with nftables backend and virtiofsd; `programs.virt-manager.enable` |

### Related configuration outside the module

- `system/sysconfig.nix` always builds a Secure-Boot/TPM-capable OVMF
  (`pkgs.OVMF.override { secureBoot; fdSize4MB; systemManagementModeRequired; tpmSupport; msVarsTemplate; }`)
  and exposes `/etc/ovmf/OVMF_CODE.fd` and `/etc/ovmf/OVMF_VARS.ms.fd`
  (changelog T2.1.5: "Secure boot support enabled for VMs").
- `system/firewall.nix` trusts `virbr0`.
- `users/users.nix` adds `nixpii` to `kvm`, `libvirt`, `libvirtd`.
- `programs/packages.nix` always installs `quickemu`, `libslirp`.

### Pitfalls

- `qemu_full` builds QEMU with an override, so it's unlikely to be in the
  binary cache and compiles locally (the option text warns about RAM and
  time).

---

## `modules/imports/neovim.nix`: nvf Neovim

**Kind:** NixOS module (config only) · **Arguments:** `config lib` ·
**Gate:** `config.nixpii.system.dev.nvim == "full"`

### What it enables

- `programs.neovim = { enable; defaultEditor; vimAlias; viAlias; }` (nixpkgs).
- `programs.nvf.enable` with `settings.vim.*` (from the `nvf` input's NixOS
  module).

### nvf settings summary

| Area | Settings |
| --- | --- |
| Basics | leader `<Space>`; `number`, `relativenumber`, `shiftwidth = tabstop = 2`, `smartindent`, `undofile`, `cursorline`, `mouse = "a"`, `termguicolors` |
| Theme | catppuccin `mocha`, not transparent |
| UI | lualine, conform-nvim, telescope, nvim-cmp, alpha dashboard, noice, colorizer, nvim-notify, indent-blankline; oil-nvim **on** (for `<leader>e`); yazi-nvim **off** (standalone Yazi is used) |
| Git | gitsigns, vim-fugitive |
| Editing | comment-nvim |
| Treesitter | enabled, HTML autotag, highlight, indent |
| LSP | enabled, `formatOnSave`, lightbulb; null-ls and lspsaga off; presets `nixd`, `gopls` |
| Languages | nix (+format), python (basedpyright), go (gopls, gofumpt), bash (shfmt), java, json, ruby, rust, assembly, html, css, markdown, lua, yaml. TypeScript commented out ("until upstream fixes"). |

#### nixd configuration

```nix
nixpkgs.expr = ''(builtins.getFlake "${flakePath}").nixosConfigurations.nixie.pkgs'';
options.main.expr = ''let f = builtins.getFlake "${flakePath}"; … in … recursiveUpdateUntil … n h'';
```

The options expression merges NixOS options with Home Manager's user-submodule
options so completion covers both. The location comes from
`nixpii.system.flakePath` (`flakePath = cfg.flakePath`); the host `nixie` is
still hard-coded.

#### Custom Lua and keymaps

`vim.luaConfigRC.terminalLogic` defines a global `_G.term_in_split(direction,
size)` helper.

| Key | Mode | Action |
| --- | --- | --- |
| `<leader>tt` | n | terminal split at bottom (15 lines) |
| `<leader>tv` | n | terminal split at right (60 cols) |
| `<Esc>` | t | leave terminal insert mode |
| `<leader>w` | n | `:w` |
| `<leader>e` | n | `<cmd>Oil<cr>`; file explorer (oil-nvim) |
| `<C-h/j/k/l>` | t | move to adjacent window from terminal |

### Pitfalls

- Both `programs.neovim` and `programs.nvf` are enabled. Whether the two
  `nvim` binaries collide in the system profile depends on upstream module
  behaviour (not tested).

---

## `modules/imports/emacs.nix`: Emacs (Home Manager)

**Kind:** Home Manager module · **Arguments:** `config osConfig lib pkgs` ·
**Imported by:** `home.nix` · **Gate:** `osConfig.nixpii.system.dev.emacs.enable && …dev.emacs.config == "full"`

### Let bindings

| Name | Value | Role |
| --- | --- | --- |
| `flakePath` | `cfg.flakePath` (= `osConfig.nixpii.system.flakePath`) | Used for nixd expressions and as the only trusted directory. |
| `flakeHost` | `"nixie"` | nixd host. |
| `autoStartLsp` | `true` | Adds per-mode hooks that start eglot in trusted files. |
| `trustedDirs` | `[ "${flakePath}/" ]` | Added to Emacs `trusted-content`. |
| `emacsPackages` | function of `epkgs` | Packages; `flymake` overridden to `null` via `overrideScope` so the built-in Flymake is used. |
| `devTools` | `pkgs.symlinkJoin` | LSP servers, formatters, linters, prepended to Emacs' `PATH`/`exec-path` only. |
| `lspSettings` | attrset → JSON | eglot workspace configuration for nixd, gopls, yaml, Lua. |
| `lspSettingsElisp` | `builtins.toJSON (builtins.toJSON lspSettings)` | JSON encoded twice → an Emacs Lisp string literal, parsed at startup with `json-parse-string`. |
| `lspModes` | list of tree-sitter modes | Modes whose hooks auto-start eglot. |

### Emacs packages (from Nix, never package.el)

magit, diff-hl, vertico, consult, orderless, marginalia, embark,
embark-consult, corfu, cape, nix-ts-mode, gdscript-mode, apheleia, envrc,
catppuccin-theme, and `treesit-grammars.with-grammars` for bash, css,
dockerfile, gdscript, go/gomod/gowork, html, java, json, lua, markdown (+inline),
nix, python, ruby, rust, toml, yaml.

### Dev tools bundled into Emacs' PATH

git, direnv, ripgrep, nixd, nixfmt, gopls, gofumpt, basedpyright, black,
bash-language-server, shellcheck, shfmt, jdt-language-server,
vscode-langservers-extracted, solargraph, rust-analyzer, rustfmt, marksman,
lua-language-server, stylua, yaml-language-server.

### `extraConfig` behaviour (by section)

| Section | Behaviour |
| --- | --- |
| Security & reproducibility | `package-archives nil`; `treesit-auto-install-grammar 'never`; strict TLS (`network-security-level 'high`, `gnutls-verify-error t`, min prime bits 3072); trusted-content limited to the flake dir; backups/auto-saves/locks moved to `~/.emacs.d/{backups,auto-saves,locks}/` with mode `0700`. |
| Dev tools | Prepends `${devTools}/bin` to `PATH` and `exec-path`. |
| Editor defaults | spaces, width 2, relative line numbers in `prog-mode`, hl-line, electric-pair, savehist, save-place, recentf. |
| Learning aids | which-key (0.5 s), repeat-mode, context-menu, delete-selection, global auto-revert, column numbers, `help-window-select`. |
| Terminal | menu bar off; Unicode box glyphs. |
| Theme | catppuccin **mocha** (note: GTK/terminal theming elsewhere is macchiato). |
| Completion | vertico + marginalia + orderless; corfu auto (0.2 s, prefix 2, cycle); cape-file, cape-dabbrev; consult bindings (`M-s l`, `C-x b`, `M-y`, `M-g g/i/f`, `M-s r/f`); embark on `C-c e`, `C-h B`. |
| Git | `C-x g` magit; diff-hl + flydiff + magit hooks. |
| Tree-sitter | `treesit-enabled-modes`; remaps for html and gdscript; `auto-mode-alist` for nix, go, go.mod, go.work, rs, yaml, lua, toml, Dockerfile/Containerfile, md. |
| LSP (eglot) | autoshutdown; events buffer size 0; server programs for nix, python, ruby, html, css, json, markdown, yaml (custom `emacs-yaml-server` class that refuses remote schemas); `eglot-flymake-backend` marked always-safe (comment explains a nixpkgs Flymake trust patch gap); workspace config from `lspSettingsElisp`; eglot auto-start only inside `trusted-content`. |
| Formatting | apheleia for nix (`nixfmt -`), go (gofumpt), bash/sh (shfmt), python (black), lua (stylua); Rust formats through rust-analyzer before save. |
| Terminal splits | `C-c t t` (below, 15), `C-c t v` (right, 60) using `ansi-term`. |
| Cheat sheet | `*Start here*` buffer listing key bindings; shown at startup instead of the splash screen and via `C-c h`. |
| direnv | `envrc-global-mode` enabled last. |

### Pitfalls

- Both `dev.emacs.enable` and `dev.emacs.config = "full"` are required.
- LSP auto-start only happens for files under `nixpii.system.flakePath`; files
  elsewhere print "LSP not started … outside `trusted-content'" and need
  `M-x eglot`.
- A parked, much simpler Emacs config exists in `modules/on-hold/emacs.nix`
  (not imported).

---

## `modules/imports/alcom.nix`: Alcom & Unity (Home Manager)

**Kind:** Home Manager module · **Arguments:** `osConfig lib pkgs` ·
**Imported by:** `home.nix` · **Gate:** `osConfig.nixpii.system.dev.alcom.enable`

### Implementation

```nix
fhsBin = "${pkgs.unityhub.fhsEnv}/bin/unityhub-fhs-env";
unityWrapper = pkgs.writeShellScript "unity-fhs-wrapper" ''
  real="$(dirname "$0")/Unity.real"
  exec -a "$real" "${fhsBin}" "$real" "$@"
'';
```

- `home.packages = [ pkgs.alcom unityhub ]`.
- `home.activation.wrapUnityEditors` (runs after `writeBoundary`): for each
  `~/Unity/Hub/Editor/*/Editor/Unity`, renames the real binary to
  `Unity.real` the first time, then installs the wrapper as `Unity`. The
  wrapper re-executes the real editor inside Unity Hub's FHS environment, so
  every Unity version installed by Hub runs in an FHS-compatible environment.
- `$DRY_RUN_CMD` makes the step respect HM dry-run mode.

### Pitfalls

- Editors installed **after** the last HM activation aren't wrapped until the
  next `nixos-rebuild switch` (or HM activation).
- The activation mutates files in `~/Unity` (outside the Nix store);
  uninstalling the option doesn't restore `Unity.real` → `Unity`.
- Mutually exclusive with `dev.unity.enable` (assertion in `dev.nix`).

---

## `modules/on-hold/`: parked code

- [`modules/on-hold/README.md`](../modules/on-hold/README.md) explains the
  directory: code that isn't actively developed, possibly outdated, kept so
  ideas aren't lost.
- [`modules/on-hold/emacs.nix`](../modules/on-hold/emacs.nix): an earlier
  NixOS-style Emacs config (`programs.emacs` with magit, vertico, consult,
  corfu, nix-mode, beacon, clippy, minimap, …, and `C-s` bound to
  `consult-line`). **Not imported anywhere.** Note: as written it uses
  `programs.emacs.extraPackages`, which is a Home Manager option, so it would
  need to be imported as an HM module to work (probably).
