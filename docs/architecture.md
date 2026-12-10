# Architecture

How the repo is laid out, how a build gets from `flake.nix` to a running
system, and the patterns that keep showing up in the code.

- Related: [Flake](flake.md) · [Option reference](options-reference.md) ·
  [Modules](modules.md) · [Home Manager](home-manager.md)

## 1. What this repository is

NixPii is a single-host, "all-in-one" NixOS flake. It produces exactly one
system, `nixosConfigurations.nixie`, for `x86_64-linux`. Rather than offering
multiple hosts, it offers one large configuration whose heavy or
hardware-specific parts are switched on and off through a custom option
namespace, `nixpii.system.*`, set in [`configuration.nix`](../configuration.nix).

The repository's own [`README.md`](../README.md) states the design goal: an
all-in-one flake covering development, gaming, GPU profiles, AI/Ollama, Home
Manager, desktop applications, virtualisation and the Niri compositor, with a
recommended minimum of 12 GB RAM, 120 GB disk and an AMD or NVIDIA dGPU.

## 2. Repository layout

```text
.
├── flake.nix                 # Entry point: inputs, the single nixosSystem, HM wiring
├── flake.lock                # Pinned input revisions
├── configuration.nix         # Switchboard: sets nixpii.system.* + top-level imports
├── home.nix                  # Home Manager root for user "nixpii"
├── home/                     # Extra HM modules (theming, desktop helper files)
│   ├── home-packages.nix
│   └── theming.nix
├── modules/                  # Option-declaring NixOS modules (imported via the `modules` input)
│   ├── modules.nix           # Aggregator
│   ├── gpu.nix  ai.nix  bootloader.nix  desktop.nix  dev.nix
│   ├── gaming.nix  vr.nix  virt.nix  flake-path.nix
│   ├── imports/              # Implementations: neovim.nix (NixOS), emacs.nix + alcom.nix (Home Manager)
│   └── on-hold/              # Parked code, NOT imported
├── system/                   # Base OS: host identity, services, networking, XDG, hardware
├── programs/                 # System packages and program modules
├── users/                    # User accounts
├── theme/                    # Fonts and system-wide catppuccin toggle
├── extra/                    # Overlays / build fixes (+ an unused easter egg)
├── private/                  # Loader for git-ignored, machine-local modules
└── docs/                     # This documentation
```

### Directory responsibilities

| Directory | Kind of Nix code | Declares options? | Entry file | Imported by |
| --- | --- | --- | --- | --- |
| `modules/` | NixOS modules with `options` + `config` | **Yes** (`nixpii.system.*`) | `modules/modules.nix` | `configuration.nix` via `"${inputs.modules}/modules.nix"` |
| `modules/imports/neovim.nix` | NixOS module (config only) | No | — | `modules/modules.nix` |
| `modules/imports/emacs.nix`, `alcom.nix` | **Home Manager** modules reading `osConfig` | No | — | `home.nix` (relative path) |
| `system/` | Plain NixOS config | No | `system/sys_import.nix` | `configuration.nix` |
| `programs/` | Plain NixOS config | No | `programs/programs_import.nix` | `configuration.nix` |
| `users/` | Plain NixOS config | No | `users/users_import.nix` | `configuration.nix` |
| `theme/` | Plain NixOS config | No | `theme/theme_import.nix` | `configuration.nix` |
| `extra/` | Overlays and fixes | No | `extra/extra_import.nix` | `configuration.nix` |
| `private/` | Auto-loaders | No | `private/private.nix`, `private/home_private.nix` | `configuration.nix`, `home.nix` via `inputs.private` |
| `home/` | Home Manager config | No | — | `home.nix` |

The split is a **convention**, not something Nix enforces: everything that
*declares* a `nixpii.system.*` option lives in `modules/`; everything else is
unconditional "always-on" configuration.

## 3. Configuration flow

### 3.1 Evaluation graph

```mermaid
flowchart TD
  FL[flake.nix<br/>outputs.nixosConfigurations.nixie] -->|nixpkgs.lib.nixosSystem| NS((NixOS module system))
  FL -. specialArgs: inputs, nixpkgs-stable .-> NS

  NS --> CFG[configuration.nix]
  NS --> CAT[catppuccin.nixosModules.catppuccin]
  NS --> HMM[home-manager.nixosModules.home-manager]
  NS --> NVF[nvf.nixosModules.default]
  NS --> XR[nixpkgs-xr.nixosModules.nixpkgs-xr]
  NS --> HMI[inline HM module<br/>home-manager.users.nixpii]

  CFG --> SYS[system/sys_import.nix]
  CFG --> PRG[programs/programs_import.nix]
  CFG --> USR[users/users_import.nix]
  CFG --> EXT[extra/extra_import.nix]
  CFG --> THM[theme/theme_import.nix]
  CFG --> MOD["${inputs.modules}/modules.nix"]
  CFG --> PRIV["${inputs.private}/private.nix"]

  SYS --> s1[sysconfig.nix] & s2[services.nix] & s3[hardware-configuration.nix] & s4[firewall.nix] & s5[xdg.nix]
  PRG --> p1[packages.nix] & p2[mouse.nix] & p3[music.nix]
  p3 --> SPN[spicetify-nix.nixosModules.spicetify]
  USR --> u1[users.nix]
  EXT --> e1[fix-broken.nix]
  THM --> t1[fonts.nix] & t2[theming.nix]
  MOD --> m0[flake-path] & m1[gpu] & m2[ai] & m3[bootloader] & m4[virt] & m5[vr] & m6[dev] & m7[imports/neovim] & m8[desktop] & m9[gaming]
  PRIV --> pn["private/nix/*.nix (auto)"]

  HMI --> HOME[home.nix]
  HMI --> CATH[catppuccin.homeModules.catppuccin]
  HOME --> h1[home/theming.nix] & h2[home/home-packages.nix] & h3[modules/imports/alcom.nix] & h4[modules/imports/emacs.nix]
  HOME --> HPRIV["${inputs.private}/home_private.nix"]
  HPRIV --> ph["private/home/*.nix (auto)"]
```

### 3.2 Step by step

1. **`flake.nix`** declares inputs and calls `nixpkgs.lib.nixosSystem` once
   with `system = "x86_64-linux"`. It passes `specialArgs`
   (`inputs`, `nixpkgs-stable`) so every NixOS module can take
   those as function arguments. See [flake.md](flake.md).
2. The module list contains `./configuration.nix`, four external NixOS modules
   (catppuccin, Home Manager, nvf, nixpkgs-xr) and an inline attribute set that
   configures Home Manager for user `nixpii`.
3. **`configuration.nix`** is two things at once:
   - the **switchboard**: a `nixpii.system = { … }` block that turns custom
     features on/off (see [options-reference.md](options-reference.md));
   - the **import root**: it imports the five `*_import.nix` aggregators, the
     custom modules (`"${inputs.modules}/modules.nix"`) and the private loader
     (`"${inputs.private}/private.nix"`). It also sets
     `system.stateVersion = "25.11"`.
4. **`modules/modules.nix`** imports every option-declaring module. Each module
   reads `config.nixpii.system.<area>` and conditionally emits ordinary NixOS
   options (`services.*`, `programs.*`, `boot.*`, …).
5. **Home Manager** runs as a NixOS module. `home.nix` and its imports are
   evaluated as a submodule under `home-manager.users.nixpii`. HM modules in
   `modules/imports/` read the **NixOS** configuration through `osConfig` to
   decide whether they activate.
6. The private loaders scan `private/nix/` and `private/home/` with
   `builtins.readDir` and import every `*.nix` file found. See
   [secrets.md](secrets.md).

### 3.3 How a switch in `configuration.nix` becomes system state

```mermaid
sequenceDiagram
  participant U as configuration.nix
  participant M as modules/gaming.nix
  participant N as nixpkgs NixOS modules
  participant S as System closure
  U->>M: nixpii.system.gaming.steam.enable = true<br/>variant = "full"
  M->>M: cfg = config.nixpii.system.gaming<br/>steamFull = variant == "full"
  M->>N: programs.steam.enable = true<br/>package = steam.override {...}<br/>extraCompatPackages = [...]
  N->>S: Steam FHS env, udev rules, firewall ports
```

## 4. Option namespace

All custom options live under `nixpii.system`:

```text
nixpii.system
├── flakePath      (modules/flake-path.nix)
├── dev            (modules/dev.nix, modules/ai.nix → dev.ai)
├── desktop        (modules/desktop.nix)
├── gaming         (modules/gaming.nix)
├── bootloader     (modules/bootloader.nix)
├── hardware
│   ├── gpu        (modules/gpu.nix)
│   └── vr         (modules/vr.nix)
└── virt           (modules/virt.nix)
```

> [!NOTE]
> Releases before T2.2.0 documented the old paths `nixpii.gpu.*` and
> `nixpii.ai.*`. Those paths do **not** exist; use
> `nixpii.system.hardware.gpu.*` and `nixpii.system.dev.ai.*`.

## 5. Design patterns used

### 5.1 Option module pattern (`cfg` + `mkIf` + `mkMerge`)

Every file in `modules/` follows the same shape:

```nix
{ config, lib, pkgs, ... }:
let
  cfg = config.nixpii.system.<area>;
in {
  options.nixpii.system.<area> = { /* mkEnableOption / mkOption */ };

  config = lib.mkMerge [
    { assertions = [ /* mutual exclusion checks */ ]; }
    (lib.mkIf cfg.foo.enable { /* … */ })
    (lib.mkIf cfg.bar.enable { /* … */ })
  ];
}
```

- `lib.mkEnableOption` creates a `bool` option defaulting to `false`.
- `lib.mkIf cond { … }` makes a definition conditional *without* evaluating it
  when false, which avoids infinite recursion when the condition reads
  `config`.
- `lib.mkMerge [ … ]` combines several independent conditional blocks into one
  `config` value.

### 5.2 Enum "profile" options

Where alternatives are mutually exclusive, an `enum` (often wrapped in
`nullOr`) is used instead of multiple booleans:
`hardware.gpu.profile`, `dev.ai.acceleration`, `dev.nvim`, `dev.emacs.config`,
`desktop.noctalia`, `gaming.steam.variant`. `null` usually means "not chosen"
and either disables the feature or produces a warning.

### 5.3 Assertions for mutually exclusive booleans

Where booleans *are* used for alternatives (bootloaders, QEMU variants,
Alcom/Unity), the module adds `assertions` so evaluation fails with a readable
message if two conflicting switches are on.

### 5.4 Warnings for questionable but legal configuration

`modules/gpu.nix`, `modules/ai.nix`, `modules/dev.nix` and
`modules/flake-path.nix` emit `warnings` (printed during evaluation, not
fatal), for example when `flakePath` is left at its default, an Emacs config
is chosen without enabling Emacs, no GPU profile is selected, or ROCm
options are set without ROCm acceleration.

### 5.5 Explicit branches instead of dynamic attribute lookup

`modules/gpu.nix` stores profile fragments in a `let` attribute set and
applies each with a separate `mkIf (cfg.profile == "…")`. The source comment
says this is *deliberately explicit* rather than `profiles.${cfg.profile}`.
Probably because using `config` inside an attribute lookup that decides which
definitions exist can cause infinite recursion. One `mkIf` per branch avoids
that.

### 5.6 Priority control (`mkForce`, `mkOverride`, `mkBefore`, `mkDefault`)

| Use | Where | Effect |
| --- | --- | --- |
| `lib.mkDefault pkgs.linuxPackages` | `modules/gpu.nix` | Default kernel at priority 1000; any plain definition (100) elsewhere wins. |
| `lib.mkForce pkgs.linuxPackages_6_12` / `_6_6` | `modules/gpu.nix` profiles | Kernel pin required by legacy NVIDIA / Nouveau profiles wins over the 60 default. |
| `lib.mkForce [...]` / `mkForce false` | GPU specialisations | Overrides AMD settings inherited from the parent system. |
| `lib.mkOverride 900 "niri"` | `modules/desktop.nix` | Makes Niri the default session: beats `mkDefault` values (e.g. from Plasma), but a plain definition still overrides it. |
| `lib.mkDefault true` | `modules/vr.nix` | Turns on `programs.nix-ld` only if nothing else decided. |
| `lib.mkBefore ''…''` | `home.nix` zsh `initContent` | Places the `ZSH=` export and `fastfetch` before other init content. |
| `lib.mkDefault "x86_64-linux"` | `system/hw-test.nix` (not imported) | Low-priority host platform. |

### 5.7 NixOS → Home Manager communication via `osConfig`

`modules/imports/alcom.nix` and `modules/imports/emacs.nix` are Home Manager
modules, but their options are declared on the NixOS side in
`modules/dev.nix`. Home Manager's NixOS integration passes the evaluated NixOS
`config` as the `osConfig` argument, so these modules do:

```nix
cfg = osConfig.nixpii.system.dev.alcom;   # alcom.nix
cfg = osConfig.nixpii.system;             # emacs.nix
```

This means a single switch in `configuration.nix` controls both system-level
and user-level behaviour.

### 5.8 Non-flake `path:` inputs for local directories

`modules/`, `private/` and `extra/` are declared as flake inputs with
`url = "path:./…"; flake = false;` and imported through
`"${inputs.<name>}/…"`. See [flake.md § path inputs](flake.md#4-local-path-inputs)
for what this implies.

### 5.9 Aggregator files

Each plain-config directory has an `*_import.nix` file whose only job is an
`imports = [ … ]` list. Version history (`T1.5.3`) records the move away from
`default.nix` to these explicitly named aggregators.

### 5.10 Overlays inside modules

Overlays are registered via the NixOS option `nixpkgs.overlays` (in
`extra/fix-broken.nix`) rather than in
`flake.nix`. Because the flake doesn't pass a pre-built `pkgs`, the NixOS
module system builds `pkgs` itself and honours these overlays and
`nixpkgs.config` settings.

## 6. Configuration layers at a glance

```mermaid
flowchart BT
  L0[nixpkgs NixOS modules + external modules<br/>catppuccin · home-manager · nvf · nixpkgs-xr · spicetify]
  L1[Base layer, always on<br/>system/ · programs/ · users/ · theme/ · extra/]
  L2[Feature layer, option-gated<br/>modules/*.nix driven by nixpii.system.*]
  L3[Switchboard<br/>configuration.nix]
  L4[Local layer<br/>private/nix/*.nix · private/home/*.nix]
  L3 --> L2
  L2 --> L0
  L1 --> L0
  L4 --> L0
  L4 -. may set .-> L2
```

The private layer is ordinary NixOS/HM modules, so it can set
`nixpii.system.*` options too. Because `configuration.nix` sets those options at
normal priority, a private module that sets the *same* option to a *different*
value causes a "conflicting definition" error unless it uses `lib.mkForce`
(for scalar options). See [secrets.md](secrets.md).

## 7. Users and Home Manager

- `users/users.nix` creates `nixpii` (zsh), `fish` (fish) and sets root's shell
  to bash.
- Only `nixpii` is managed by Home Manager (`home-manager.users.nixpii` in
  `flake.nix`).
- `useGlobalPkgs = true` means HM reuses the system's `pkgs` (with its overlays
  and `allowUnfree`), and `useUserPackages = true` installs `home.packages` into
  the user profile via `users.users.nixpii.packages`.

See [home-manager.md](home-manager.md).

## 8. What is *not* in this repository

- No `packages`, `devShells`, `overlays`, `formatter`, `checks` or
  `homeConfigurations` flake outputs.
- No secret-management tool (sops-nix / agenix) is wired in.
- No real `hardware-configuration.nix`: the tracked file deliberately
  `throw`s (see [hosts.md](hosts.md)).
- No CI configuration.
