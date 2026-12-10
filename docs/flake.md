# Flake: Inputs, Outputs and Composition

Source: [`flake.nix`](../flake.nix), [`flake.lock`](../flake.lock)

- Related: [Architecture](architecture.md) · [Packages & overlays](packages.md) ·
  [Deployment](deployment.md)

## 1. Overview

```nix
{
  description = "NixPii-s NixOS Flake";
  inputs = { … };              # 11 direct inputs
  outputs = inputs @ { self, nixpkgs, … }: let
    system = "x86_64-linux";
    nixpkgs-stable = inputs.nixpkgs-stable.legacyPackages.${system};
  in {
    nixosConfigurations.nixie = nixpkgs.lib.nixosSystem { … };
  };
}
```

The flake has **one output**: `nixosConfigurations.nixie`. There are no
`packages`, `devShells`, `overlays`, `checks` or `formatter` outputs.

## 2. Inputs

| Input | URL | `follows` | Flake? | Used by | Purpose |
| --- | --- | --- | --- | --- | --- |
| `nixpkgs` | `github:nixos/nixpkgs?ref=nixos-unstable` | — | yes | `flake.nix` (`lib.nixosSystem`), `programs/packages.nix` (`nix.nixPath`) | Main package set and NixOS modules. |
| `nixpkgs-stable` | `github:nixos/nixpkgs?ref=nixos-26.11` | — | yes | `modules/vr.nix` (`wivrn` package) | Stable channel for selected packages. |
| `home-manager` | `github:nix-community/home-manager` | `nixpkgs` | yes | `flake.nix` | User environment management. |
| `nvf` | `github:notashelf/nvf` | — (own nixpkgs) | yes | `flake.nix`, `modules/imports/neovim.nix` | Declarative Neovim (`programs.nvf`). |
| `noctalia` | `github:noctalia-dev/noctalia-shell` | `nixpkgs` | yes | `modules/desktop.nix` (when `noctalia = "flake"`) | Noctalia desktop shell for window managers. |
| `spicetify-nix` | `github:Gerg-L/spicetify-nix` | `nixpkgs` | yes | `programs/music.nix` | Spotify customisation module + themes/extensions. |
| `catppuccin` | `github:catppuccin/nix` | — (own nixpkgs) | yes | `flake.nix` (NixOS + HM modules) | Catppuccin theming options. |
| `ratbag-git` | `git+https://codeberg.org/NixPii/piper-git-nix` | `nixpkgs` | yes | `programs/mouse.nix` | Author's own flake packaging git versions of libratbag and Piper. |
| `private` | `path:./private` | — | **no** | `configuration.nix`, `home.nix` | Loader for machine-local modules. |
| `modules` | `path:./modules` | — | **no** | `configuration.nix` | Custom option modules. |
| `nixpkgs-xr` | `github:nix-community/nixpkgs-xr` | — (own nixpkgs) | yes | `flake.nix` (NixOS module) | XR/VR package set; comment marks the VR workflow as a TODO to redo. |

### `follows` relationships

```mermaid
flowchart LR
  NP[nixpkgs<br/>nixos-unstable]
  HM[home-manager] -->|follows| NP
  NO[noctalia] -->|follows| NP
  SP[spicetify-nix] -->|follows| NP
  RB[ratbag-git] -->|follows| NP
  NVF[nvf] --> NP4[nixpkgs_4<br/>own pin]
  CAT[catppuccin] --> NPc[own nixpkgs]
  XR[nixpkgs-xr] --> NP3[nixpkgs_3<br/>own pin]
  ST[nixpkgs-stable<br/>nixos-26.11]
```

Inputs without `follows` bring their own nixpkgs copies into the lock file
(`nixpkgs_3`, `nixpkgs_4`, plus catppuccin's). This only matters
for what *those* inputs evaluate against; packages installed on the system come
from the main `pkgs`, except where a module explicitly reaches into an input
(`inputs.noctalia.packages…`, `inputs.ratbag-git.packages…`,
`inputs.spicetify-nix.legacyPackages…`, `nixpkgs-stable.wivrn`).

### Lock file facts (at the documented commit)

- `nixpkgs` is locked to `f13cc22…` (node `nixpkgs_2`), `nixpkgs-stable`
  separately to `4d32be5…` (branch `nixos-26.11`).
- Millennium is no longer a flake input; Steam with Millennium now comes from
  nixpkgs (`pkgs.steamWithMillennium`, see [modules.md](modules.md#modulesgamingnix-steam-minecraft-gamemode)).
- `ratbag-git` is locked to `09c03fc5…`, matching the changelog entry
  "Fixed patches with Libratbag-git (09c03fc5ed)".
- The two `path:` inputs are recorded with only `{ "path": "./…", "type": "path" }`,
  without a `narHash` (see below).

## 3. Outputs

### 3.1 `let` bindings

```nix
system = "x86_64-linux";
nixpkgs-stable = inputs.nixpkgs-stable.legacyPackages.${system};
```

This **shadows** the input name destructured in the `outputs` argument: inside
the `let`, `nixpkgs-stable` is no longer the flake input but its package set
for `x86_64-linux`. Note that `legacyPackages` is an un-configured package set:
`allowUnfree`, overlays and `nixpkgs.config` from the NixOS configuration do
**not** apply to packages taken from `nixpkgs-stable`.

### 3.2 `nixosConfigurations.nixie`

```nix
nixosConfigurations.nixie = nixpkgs.lib.nixosSystem {
  inherit system;
  specialArgs = { inherit inputs; inherit nixpkgs-stable; };
  modules = [
    ./configuration.nix
    catppuccin.nixosModules.catppuccin
    home-manager.nixosModules.home-manager
    nvf.nixosModules.default
    nixpkgs-xr.nixosModules.nixpkgs-xr
    { home-manager = { … }; }   # inline HM wiring
  ];
};
```

| Element | Meaning |
| --- | --- |
| `inherit system` | Sets the platform; a commented-out duplicate line remains above it. |
| `specialArgs.inputs` | All flake inputs, available as the `inputs` argument in every NixOS module (used by `configuration.nix`, `desktop.nix`, `gaming.nix`, `music.nix`, `mouse.nix`, `packages.nix`). |
| `specialArgs.nixpkgs-stable` | Stable package set, used by `modules/vr.nix`. |
| `catppuccin.nixosModules.catppuccin` | Provides `catppuccin.*` NixOS options (set in `theme/theming.nix`). |
| `home-manager.nixosModules.home-manager` | Provides `home-manager.*` options and builds HM generations during system activation. |
| `nvf.nixosModules.default` | Provides `programs.nvf` (used by `modules/imports/neovim.nix`). |
| `nixpkgs-xr.nixosModules.nixpkgs-xr` | Imported unconditionally. Upstream describes this module as adding its overlay and binary cache (not tested). |

### 3.3 Inline Home Manager module

```nix
home-manager = {
  useGlobalPkgs = true;
  useUserPackages = true;
  users.nixpii = {
    imports = [ ./home.nix catppuccin.homeModules.catppuccin ];
  };
  extraSpecialArgs = { inherit inputs; };
  backupFileExtension = "bak";
};
```

| Setting | Effect |
| --- | --- |
| `useGlobalPkgs = true` | HM uses the NixOS `pkgs` instance, including overlays from `extra/fix-broken.nix` and `nixpkgs.config.allowUnfree`. HM-level `nixpkgs.*` settings would be ignored. |
| `useUserPackages = true` | `home.packages` are installed via `users.users.nixpii.packages` instead of `~/.nix-profile`. |
| `extraSpecialArgs.inputs` | Makes `inputs` available to HM modules (`home.nix` uses `inputs.private`). Note: `nixpkgs-stable` is **not** passed to HM. |
| `backupFileExtension = "bak"` | When HM would overwrite an existing unmanaged file, it renames it to `<file>.bak` instead of failing. `.gitignore` ignores `*.bak`. |

## 4. Local path inputs

```nix
private = { url = "path:./private"; flake = false; };
modules = { url = "path:./modules"; flake = false; };
```

- `flake = false` means Nix doesn't look for a `flake.nix` inside; the input
  is just a source tree. `"${inputs.modules}"` interpolates to its store path.
- The lock entries contain no `narHash`, which is how Nix records *relative*
  path inputs; they are resolved relative to the parent flake rather than
  pinned by content.
- `home.nix` imports `./modules/imports/alcom.nix` and `emacs.nix` by
  **relative path**, while `configuration.nix` imports `modules.nix` through the
  **input**. Both resolve to the same repository files, but via two different
  mechanisms.

> [!IMPORTANT]
> Not tested on every Nix version, so check it on yours. When a flake lives in a Git
> repository, Nix copies only **Git-tracked** files into the store. Whether a
> relative `path:` input sees *untracked, git-ignored* files (e.g. a new
> `private/nix/foo.nix`) depends on how your Nix version resolves relative path
> inputs. The private loaders print
> `Auto-importing private nix modules: [...]`: check that trace to confirm your
> files were actually picked up. See [secrets.md](secrets.md#verifying-the-loader).

## 5. `specialArgs` vs. `_module.args`

The flake uses `specialArgs`, which makes values available **during import
resolution** (so `configuration.nix` can use `inputs` inside its `imports`
list). `_module.args` would not work for that case because `imports` is
evaluated before `config`. This is why `"${inputs.modules}/modules.nix"` works.

## 6. Adding or changing inputs

```nix
# flake.nix
inputs.my-tool = {
  url = "github:owner/my-tool";
  inputs.nixpkgs.follows = "nixpkgs";   # avoid an extra nixpkgs copy
};
```

Then reference it in any NixOS module through `inputs`:

```nix
{ pkgs, inputs, ... }: {
  environment.systemPackages = [
    inputs.my-tool.packages.${pkgs.stdenv.hostPlatform.system}.default
  ];
}
```

Update the lock with `nix flake update my-tool` (single input) or
`nix flake update` (all). See [deployment.md](deployment.md#6-updating-inputs).
