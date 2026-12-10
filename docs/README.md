# NixPii Flake Documentation

These are the docs for the NixPii NixOS flake (`testing` branch): how it's put
together, what each file does, which options you get, and how to build,
deploy, extend and fix it.

> [!NOTE]
> Written for `T2.2.0`. Most of this comes straight from reading the code.
> When something is a best guess it says "(probably)", and when it depends on
> upstream stuff (nixpkgs, Home Manager, nvf, catppuccin/nix, …) that hasn't
> been tested here it says "(not tested)".

## Quick orientation

| Fact | Value | Source |
| --- | --- | --- |
| Flake outputs | one NixOS system: `nixosConfigurations.nixie` | [`flake.nix`](../flake.nix) |
| Architecture | `x86_64-linux` (hard-coded) | [`flake.nix`](../flake.nix) |
| Hostname | `nixie` | [`system/sysconfig.nix`](../system/sysconfig.nix) |
| Primary user | `nixpii` (UID/GID 1000), Home Manager–managed | [`users/users.nix`](../users/users.nix), [`home.nix`](../home.nix) |
| Main channel | `nixos-unstable` | [`flake.nix`](../flake.nix) |
| Custom option namespace | `nixpii.system.*` | [`modules/`](../modules) |
| User-facing switchboard | [`configuration.nix`](../configuration.nix) | |
| Private/local config | [`private/`](../private) (auto-imported, git-ignored) | |

## Reading order

New readers should go through the documents roughly in this order:

1. [Architecture](architecture.md): repository layout, configuration flow,
   design patterns.
2. [Flake](flake.md): inputs, outputs, `specialArgs`, lock file, path inputs.
3. [Configuration switchboard & option reference](options-reference.md): every
   `nixpii.system.*` option in one table, plus the values `configuration.nix`
   sets.
4. [Custom modules](modules.md): deep dive into `modules/` (flake path, GPU, AI,
   bootloader, desktop, dev, gaming, VR, virtualisation, Neovim, Emacs, Alcom).
5. [Base system](system.md): `system/`, `users/`, `theme/` (networking,
   services, locale, Nix settings, users, fonts).
6. [Host: `nixie`](hosts.md): host identity, hardware configuration, VM/test
   hardware, GPU/hardware differences.
7. [Packages & overlays](packages.md): `programs/`, `extra/`, overlays, package
   sources, external flake packages.
8. [Home Manager](home-manager.md): `home.nix`, `home/`, HM modules living in
   `modules/imports/`.
9. [Private configuration & secrets](secrets.md): the `private/` loader
   mechanism and how to handle secrets.
10. [Deployment](deployment.md): install, rebuild, update, roll back, VM
    testing, automatic upgrades and GC.
11. [Development guide](development.md): conventions, adding options, modules,
    hosts and packages; branching/versioning.
12. [Troubleshooting](troubleshooting.md): common failures and how to debug.

## Document map

```mermaid
flowchart LR
  R[README.md] --> A[architecture.md]
  A --> F[flake.md]
  A --> O[options-reference.md]
  O --> M[modules.md]
  A --> S[system.md]
  A --> H[hosts.md]
  A --> P[packages.md]
  A --> HM[home-manager.md]
  A --> SEC[secrets.md]
  F --> D[deployment.md]
  M --> DEV[development.md]
  D --> T[troubleshooting.md]
```

## Repository file index

Every tracked file and the document that covers it:

| Path | Covered in |
| --- | --- |
| `flake.nix`, `flake.lock` | [flake.md](flake.md) |
| `configuration.nix` | [architecture.md](architecture.md), [options-reference.md](options-reference.md) |
| `home.nix` | [home-manager.md](home-manager.md) |
| `home/theming.nix`, `home/home-packages.nix` | [home-manager.md](home-manager.md) |
| `modules/modules.nix` | [modules.md](modules.md#modulesmodulesnix-aggregator) |
| `modules/gpu.nix` | [modules.md](modules.md#modulesgpunix-gpu-profiles) |
| `modules/ai.nix` | [modules.md](modules.md#modulesainix-ai--ollama) |
| `modules/bootloader.nix` | [modules.md](modules.md#modulesbootloadernix-bootloader--splash) |
| `modules/desktop.nix` | [modules.md](modules.md#modulesdesktopnix-desktops--compositors) |
| `modules/dev.nix` | [modules.md](modules.md#modulesdevnix-development-tools) |
| `modules/gaming.nix` | [modules.md](modules.md#modulesgamingnix-steam-minecraft-gamemode) |
| `modules/vr.nix` | [modules.md](modules.md#modulesvrnix-vr-meta-quest--wivrn) |
| `modules/virt.nix` | [modules.md](modules.md#modulesvirtnix-qemu--libvirt) |
| `modules/imports/neovim.nix` | [modules.md](modules.md#modulesimportsneovimnix-nvf-neovim) |
| `modules/imports/emacs.nix` | [modules.md](modules.md#modulesimportsemacsnix-emacs-home-manager), [home-manager.md](home-manager.md) |
| `modules/imports/alcom.nix` | [modules.md](modules.md#modulesimportsalcomnix-alcom--unity-home-manager), [home-manager.md](home-manager.md) |
| `modules/on-hold/*` | [modules.md](modules.md#moduleson-hold-parked-code) |
| `system/*.nix` | [system.md](system.md), [hosts.md](hosts.md) |
| `users/*.nix` | [system.md](system.md#users) |
| `theme/*.nix` | [system.md](system.md#theme-fonts-and-system-wide-catppuccin) |
| `programs/*.nix` | [packages.md](packages.md) |
| `extra/*.nix` | [packages.md](packages.md#4-overlays-and-fixes-extra) |
| `private/*` | [secrets.md](secrets.md) |
| `README.md`, `note.txt`, `version_history.txt` | [development.md](development.md#project-metadata-files) |
| `.gitignore` | [secrets.md](secrets.md#3-gitignore-rules), [development.md](development.md) |
| `docs/*` | this index |
