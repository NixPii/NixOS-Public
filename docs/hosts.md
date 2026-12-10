# Host: `nixie`

There's only one host, `nixie`. Here's what defines it, how the hardware file
works, what the test hardware file is for, and how differences between
machines (GPU, bootloader, VR, etc.) are handled.

- Related: [Flake](flake.md) · [Base system](system.md) ·
  [Deployment](deployment.md) · [Development § new host](development.md#adding-a-second-host)

## 1. Host summary

| Property | Value | Source |
| --- | --- | --- |
| Flake attribute | `nixosConfigurations.nixie` | `flake.nix` |
| `networking.hostName` | `nixie` | `system/sysconfig.nix` |
| Platform | `x86_64-linux` | `flake.nix` (`system`) |
| `system.stateVersion` | `"25.11"` | `configuration.nix` |
| Home Manager `home.stateVersion` | `"26.05"` | `home.nix` |
| Timezone | `Europe/Budapest` | `system/sysconfig.nix` |
| Primary user | `nixpii` | `users/users.nix` |

The host name appears hard-coded in several other places, so keep them in sync
if you rename the host:

| Location | Hard-coded value |
| --- | --- |
| `system/sysconfig.nix` | `system.autoUpgrade.flake = "${…flakePath}#nixie"` |
| `modules/imports/neovim.nix` | nixd expressions using `…nixosConfigurations.nixie…` |
| `modules/imports/emacs.nix` | `flakeHost = "nixie"` |
| `README.md` | VM build command `.#nixosConfigurations.nixie.config.system.build.vm` |

## 2. Hardware configuration

### 2.1 The placeholder

[`system/hardware-configuration.nix`](../system/hardware-configuration.nix) is
**not** a hardware configuration; it is:

```nix
throw ''
  No hardware configuration found. Aborting build.

  Generate one from the target NixOS machine with:
  sudo nixos-generate-config --show-hardware-config > ./system/hardware-configuration.nix
''
```

Because `system/sys_import.nix` imports this file, **any** evaluation of the
flake (`nixos-rebuild`, `nix flake check`, VM build) aborts with that message
until the file is replaced. This is deliberate: the public repository must not
ship one machine's disk UUIDs, kernel modules and CPU microcode settings.

### 2.2 Generating the real file

On the target machine:

```bash
sudo nixos-generate-config --show-hardware-config > ./system/hardware-configuration.nix
```

The generated file typically defines `fileSystems`, `swapDevices`,
`boot.initrd.availableKernelModules`, `boot.kernelModules`,
`nixpkgs.hostPlatform` and CPU microcode options. **(upstream behaviour)**

> [!IMPORTANT]
> The file is tracked by Git. Flakes only see tracked content, so the
> overwritten file is picked up (it's a *modification* of a tracked file). Do
> not commit it to a public fork unless you intend to publish it.
> Alternatively keep the placeholder in Git and supply hardware settings from
> `private/nix/`, but then you have to remove or replace the import in
> `system/sys_import.nix`, because the `throw` fires regardless.

### 2.3 Interaction with other modules

| Concern | Who sets it | Note |
| --- | --- | --- |
| `boot.kernelPackages` | `modules/gpu.nix` (`mkDefault`, or `mkForce` for legacy profiles) | A kernel set normally elsewhere wins over the default, but not over the legacy NVIDIA/Nouveau pins. |
| Bootloader | `modules/bootloader.nix` | Generated hardware files don't set a bootloader. |
| Swap | `system/sysconfig.nix` (zram) | Disk swap from hardware-configuration is added on top. |
| Firmware | `modules/gpu.nix` (`enableRedistributableFirmware`, `linux-firmware`) | |

## 3. `system/hw-test.nix`: test hardware

```nix
{lib, ...}: {
  fileSystems."/" = { device = "none"; fsType = "tmpfs"; options = [ "defaults" "size=2G" "mode=755" ]; };
  swapDevices = [];
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
```

- A minimal stand-in that lets the configuration **evaluate** without real
  hardware (root on a 2 GiB tmpfs, no swap).
- It's commented out in `system/sys_import.nix` (`#./hw-test.nix # TODO: Comment`).
- Changelog V1.3.2 introduced it as a "testing config".
- To use it for CI-style evaluation you must also stop importing the throwing
  `hardware-configuration.nix`:

```nix
# system/sys_import.nix (local, temporary)
imports = [
  ./sysconfig.nix
  ./services.nix
  # ./hardware-configuration.nix
  ./hw-test.nix
  ./firewall.nix
  ./xdg.nix
];
```

`.gitignore` also ignores a `vm_test.nix` file and `*.qcow2` images, which
suggests a local VM-testing setup outside the repo (probably).

## 4. How machine differences are expressed

There's one host, so per-machine variation is handled by **options** rather
than by separate host directories:

```mermaid
flowchart LR
  M[Machine traits] --> G{GPU vendor/generation}
  G -->|AMD| A["hardware.gpu.profile = 'amd'"]
  G -->|NVIDIA Turing+| N["profile = 'nvidia'"]
  G -->|Pascal| P["profile = 'nvidia-10series'"]
  G -->|Kepler| K["profile = 'nvidia-legacy'"]
  G -->|Open driver| O["profile = 'nouveau'"]
  G -->|VM / Intel / unknown| X["profile = 'generic'"]
  G -->|unknown, need all| U["specialisations.enable = true"]
  M --> B{Firmware}
  B -->|UEFI| SB[bootloader.systemd-boot / grub_* / limine]
  M --> V{VR headset?}
  V -->|Meta Quest| VR[hardware.vr.meta.enable]
```

| Difference | Option | Details |
| --- | --- | --- |
| GPU | `nixpii.system.hardware.gpu.profile` | [modules.md § gpu](modules.md#modulesgpunix-gpu-profiles) |
| Unknown GPU (live/universal image) | `hardware.gpu.specialisations.enable` | Boot menu entries tagged `NVIDIA-Open`, `NVIDIA-10Series`, `NVIDIA-Legacy`, `NVIDIA-Fallback`. |
| Bootloader | `nixpii.system.bootloader.*` | All variants assume UEFI. |
| VR | `nixpii.system.hardware.vr.meta.enable` | |
| AI accelerator | `nixpii.system.dev.ai.acceleration` | Pair with the GPU profile. |
| Anything else | `private/nix/*.nix` | Machine-local modules. |

The author's own machine is described in the README as AMD with `amdgpu`;
NVIDIA profiles receive less physical testing (per README).

## 5. Integrated GPUs

The README states iGPUs are **not officially supported** (untested). The
`generic` profile's comment lists "Intel graphics" as an intended use; in
practice `generic` simply applies no vendor-specific settings.
