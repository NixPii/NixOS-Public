# Development Guide

How to add to this config without fighting the way it's already built.

- Related: [Architecture](architecture.md) · [Modules](modules.md) ·
  [Option reference](options-reference.md)

## Conventions observed in the code

| Convention | Example |
| --- | --- |
| Custom options live under `nixpii.system.<area>` | `nixpii.system.gaming.steam.enable` |
| One module file per area in `modules/`, imported by `modules/modules.nix` | `modules/gaming.nix` |
| Module body: `let cfg = config.nixpii.system.<area>; in { options…; config = lib.mkMerge [ … ]; }` | all of `modules/*.nix` |
| Booleans via `lib.mkEnableOption`; alternatives via `lib.types.enum` (often `nullOr`) | `gpu.profile`, `steam.variant` |
| Mutually exclusive booleans guarded by `assertions` | `bootloader.nix`, `virt.nix`, `dev.nix` |
| Soft problems reported through `warnings` | `gpu.nix`, `ai.nix` |
| Implementation of a large feature split into `modules/imports/` | `neovim.nix`, `emacs.nix`, `alcom.nix` |
| Directory aggregators named `<dir>_import.nix` (not `default.nix`) | `system/sys_import.nix` |
| Every switch is set explicitly in `configuration.nix` with a trailing comment (exception: `flakePath`, left commented so new users get a warning) | `yazi.enable = true; # Terminal file manager` |
| Parked code goes to `modules/on-hold/` | `on-hold/emacs.nix` |
| Section banners `# ====` / `# ----` in larger files | `configuration.nix`, `gpu.nix`, `ai.nix` |

Formatting is mixed: some files use the `nixfmt` (RFC style) layout
(`gpu.nix`, `desktop.nix`), others the Alejandra-like compact style
(`dev.nix`, `home.nix`). The Emacs/nvf setups format Nix with `nixfmt`.

## Adding a new option module

1. Create `modules/<area>.nix`:

   ```nix
   { config, lib, pkgs, ... }:
   let
     cfg = config.nixpii.system.printing;
   in
   {
     options.nixpii.system.printing = {
       enable = lib.mkEnableOption "CUPS printing";
       drivers = lib.mkOption {
         type = lib.types.listOf lib.types.package;
         default = [ ];
         description = "Extra printer driver packages.";
       };
     };

     config = lib.mkIf cfg.enable {
       services.printing = {
         enable = true;
         drivers = cfg.drivers;
       };
     };
   }
   ```

2. Register it in `modules/modules.nix`:

   ```nix
   imports = [ … ./printing.nix ];
   ```

3. Add the switch to `configuration.nix` inside `nixpii.system = { … }`:

   ```nix
   printing.enable = false; # CUPS printing
   ```

4. Document it in [options-reference.md](options-reference.md) and
   [modules.md](modules.md).

Guidelines:

- Never read `config` outside `mkIf`/`config` in a way that decides which
  *options* exist. That causes infinite recursion.
- Prefer `lib.mkIf` blocks combined with `lib.mkMerge` over `if … then … else`
  on attribute sets.
- If a module needs flake inputs, add `inputs` to its argument list (it's in
  `specialArgs`). If it needs the stable package set, add `nixpkgs-stable`.
- If the feature needs user-level configuration, declare the option in the
  NixOS module and create an HM module that reads `osConfig` (see [below](#adding-a-home-manager-feature-driven-by-a-system-switch)).

## Adding plain (always-on) configuration

- System settings → the appropriate file in `system/`.
- Packages → `programs/packages.nix` (use the category comments), or a new file
  in `programs/` added to `programs/programs_import.nix`.
- Fonts → `theme/fonts.nix`.
- Package fixes → overlays in `extra/fix-broken.nix`.

## Adding a Home Manager feature driven by a system switch

```nix
# modules/imports/mytool.nix  (Home Manager module)
{ osConfig, lib, pkgs, ... }:
let
  cfg = osConfig.nixpii.system.dev.mytool;
in {
  config = lib.mkIf cfg.enable {
    home.packages = [ pkgs.mytool ];
  };
}
```

```nix
# modules/dev.nix: declare the option on the NixOS side
options.nixpii.system.dev.mytool.enable = lib.mkEnableOption "mytool";
```

```nix
# home.nix
imports = [ … ./modules/imports/mytool.nix ];
```

Do **not** add HM modules to `modules/modules.nix`: that list is evaluated as
NixOS modules, and HM-only options such as `home.packages` would not exist
there.

## Adding a second host

The flake currently hard-codes one host. A minimal extension that reuses the
existing tree:

```nix
# flake.nix (outputs)
let
  system = "x86_64-linux";
  nixpkgs-stable = inputs.nixpkgs-stable.legacyPackages.${system};
  mkHost = extraModules: nixpkgs.lib.nixosSystem {
    inherit system;
    specialArgs = { inherit inputs nixpkgs-stable; };
    modules = [
      ./configuration.nix
      catppuccin.nixosModules.catppuccin
      home-manager.nixosModules.home-manager
      nvf.nixosModules.default
      nixpkgs-xr.nixosModules.nixpkgs-xr
      { home-manager = { /* same inline block as today */ }; }
    ] ++ extraModules;
  };
in {
  nixosConfigurations.nixie  = mkHost [ ];
  nixosConfigurations.laptop = mkHost [ ./hosts/laptop.nix ];
}
```

Things that must change for a real second host, because they are hard-coded
for `nixie` today:

| What | Where |
| --- | --- |
| `networking.hostName = "nixie"` | `system/sysconfig.nix`; override with `lib.mkForce` in the host file or move it into per-host files |
| `system/hardware-configuration.nix` | imported for every host by `system/sys_import.nix`; move the import into per-host files |
| `system.autoUpgrade.flake` (`…#nixie`) | `system/sysconfig.nix` |
| nixd expressions / `flakeHost` | `modules/imports/neovim.nix`, `modules/imports/emacs.nix` |
| `nixpii.system.*` switches | `configuration.nix`; per-host values via `lib.mkForce` or by splitting the switchboard |

> [!NOTE]
> There's no `hosts/` directory today; the above is a suggested pattern, not
> existing structure.

## Adapting the flake for another user

Replace `nixpii` in: `users/users.nix` (user, group, home), `home.nix`
(`home.username`, `home.homeDirectory`), `flake.nix`
(`home-manager.users.nixpii`), `system/services.nix` (Ly `default_user`),
and set `nixpii.system.flakePath` to your checkout (used by nh,
auto-upgrade and nixd). The `flakePath` default also contains `nixpii`
(`modules/flake-path.nix`).

## Testing changes

Follow the README's two-level approach:

1. **Full build**: does everything evaluate and build?
   `sudo nixos-rebuild build --flake .#nixie --show-trace`
2. **VM boot test**: does it boot?
   `nix build '.#nixosConfigurations.nixie.config.system.build.vm'` with the
   `generic` GPU profile and AI disabled.

Useful evaluation one-liners (require a real hardware file):

```bash
nix eval .#nixosConfigurations.nixie.config.nixpii.system --json
```

```bash
nix eval .#nixosConfigurations.nixie.config.boot.kernelPackages.kernel.version
```

```bash
nix eval .#nixosConfigurations.nixie.config.services.displayManager.defaultSession
```

## Branching and versioning

- `testing`: fast-moving staging branch (this one); `main`: recommended
  stable branch. Changes land on `testing` first, then are merged to `main`.
- Remotes configured locally: `github`, `codeberg`, `forgejo`, each with
  `main` and `testing`. **(observed in the local clone, not part of the
  repository content)**
- Release names in `version_history.txt` and commit subjects:
  - `Tx.y.z "Name"`: testing releases (e.g. `T2.1.5 "Axolotl"`).
  - `Vx.y.z "Name"`: stable releases on `main` (e.g. `V2.0.0 "New Bee-ginings"`).
  - `-SPECIAL` / `-Special`: seasonal entries.
  - Some names track NixOS release code names (T2.1.5: "Zokor → Axolotl").

## Project metadata files

| File | Content |
| --- | --- |
| [`README.md`](../README.md) | Branch purpose, requirements, GPU/AI examples, testing philosophy, issue-reporting checklist. |
| [`version_history.txt`](../version_history.txt) | Changelog from V1.0.0 to T2.2.0, newest first. |
| [`note.txt`](../note.txt) | Maintainer note: development is slowing down for personal reasons; statement about limited AI usage (spell-checking and ideas). |
| [`modules/on-hold/README.md`](../modules/on-hold/README.md) | Policy for parked modules. |
| [`private/README.md`](../private/README.md) | Private config usage, loader behaviour, secrets advice. |
| `docs/` | This documentation. |

## Checklist for contributions

- [ ] New options are under `nixpii.system.*` and registered in
      `modules/modules.nix`.
- [ ] `configuration.nix` sets the new switch explicitly with a comment.
- [ ] Conflicting switches have assertions.
- [ ] Builds with `nixos-rebuild build` and, for boot-relevant changes, boots
      in a VM.
- [ ] `docs/options-reference.md` and `docs/modules.md` updated.
- [ ] Entry added to `version_history.txt`.
