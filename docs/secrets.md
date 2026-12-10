# Private Configuration & Secrets

The repository has **no encrypted secrets management** (no sops-nix, agenix
or similar). Instead it provides a *private configuration* mechanism: a
git-ignored drop-in directory whose `.nix` files are automatically imported.
Below is how that works, where it falls short, and what to do for real secrets.

- Related: [Architecture](architecture.md) · [Home Manager](home-manager.md) ·
  [Development](development.md)

> [!IMPORTANT]
> No credentials, keys or tokens are present in the tracked repository.

## 1. Layout

```text
private/
├── README.md            # tracked: usage notes
├── private.nix          # tracked: NixOS loader
├── home_private.nix     # tracked: Home Manager loader
├── nix/                 # NixOS drop-ins (contents ignored by Git)
│   └── .gitkeep
└── home/                # Home Manager drop-ins (contents ignored by Git)
    └── .gitkeep
```

## 2. How the loaders work

Both loaders are identical except for the directory and trace message.

```nix
# private/private.nix
{lib, ...}: let
  dir = ./nix;
  entries = builtins.readDir dir;                 # { "foo.nix" = "regular"; ".gitkeep" = "regular"; … }
  nixFiles = lib.filter (name:
      lib.hasSuffix ".nix" name
      && builtins.elem entries.${name} ["regular" "symlink"]
    ) (builtins.attrNames entries);
  modules = map (name: dir + "/${name}") nixFiles;
in {
  imports = builtins.trace
    "Auto-importing private nix modules: ${builtins.toJSON nixFiles}"
    modules;
}
```

Step by step:

1. `builtins.readDir` lists the directory as `name → type`.
2. Only names ending in `.nix` whose type is `regular` or `symlink` are kept
   (subdirectories are **not** recursed into; `.gitkeep` is skipped).
3. Each name becomes a path and is added to `imports`.
4. `builtins.trace` prints the list during evaluation, every time, even if it's empty.

| Loader | Imported by | Directory | Module kind | Trace text |
| --- | --- | --- | --- | --- |
| `private/private.nix` | `configuration.nix` via `"${inputs.private}/private.nix"` | `private/nix/` | NixOS | `Auto-importing private nix modules: [...]` |
| `private/home_private.nix` | `home.nix` via `"${inputs.private}/home_private.nix"` | `private/home/` | Home Manager | `Auto-importing home modules: [...]` |

### Verifying the loader

After running any build or `nix eval`, look for the trace lines:

```text
trace: Auto-importing private nix modules: ["networking.nix","services.nix"]
trace: Auto-importing home modules: ["git.nix"]
```

If your file is missing from the list, it wasn't seen by the flake. Because
the files are git-ignored and the flake lives in a Git repository, whether
untracked files are visible to the `path:./private` input depends on how your
Nix version resolves relative path inputs (not tested, see
[flake.md § local path inputs](flake.md#4-local-path-inputs)). Workarounds if
they aren't seen:

```bash
# Make Git aware of the file without staging its content for commit
git add --intent-to-add private/nix/myfile.nix
```

or build from a non-Git copy of the tree (e.g. `--flake path:.`).

## 3. `.gitignore` rules

```gitignore
/private/*
!/private/private.nix
!/private/home_private.nix
!/private/README.md

!/private/home/
/private/home/*
!/private/home/.gitkeep

!/private/nix/
/private/nix/*
!/private/nix/.gitkeep
```

Everything in `private/` is ignored except the three tracked files and the two
`.gitkeep` placeholders. Other relevant ignore rules: `*.bak` (HM backups),
`*.sh`, `backup/`, `*.qcow2`, `vm_test.nix`, `result`/`result-*`.

## 4. What to put in `private/`

| Use case | Directory | Example |
| --- | --- | --- |
| Feature switches different from `configuration.nix` | `nix/` | `nixpii.system.hardware.gpu.profile = lib.mkForce "amd";` |
| Extra filesystems, network shares | `nix/` | `fileSystems."/mnt/data" = { … };` |
| Where the flake lives | `nix/` | `nixpii.system.flakePath = "/home/you/NixOS-Public";` |
| User password hash file reference | `nix/` | `users.users.nixpii.hashedPasswordFile = "/etc/nixos-secrets/nixpii.hash";` |
| Git identity, SSH client config | `home/` | `programs.git…`, `programs.ssh…` |
| Niri / compositor config files | `home/` | `xdg.configFile."niri/config.kdl".source = ./niri.kdl;` |

Example NixOS drop-in:

```nix
# private/nix/local.nix
{ lib, pkgs, ... }: {
  nixpii.system.hardware.gpu.profile = lib.mkForce "amd";
  nixpii.system.dev.ai = {
    enable = lib.mkForce true;
    acceleration = lib.mkForce "rocm";
  };
  networking.firewall.allowedTCPPorts = [ 8080 ];   # lists merge, no mkForce needed
}
```

> [!TIP]
> `configuration.nix` already defines many `nixpii.system.*` values at normal
> priority. Setting a *different* value for the same scalar option in a
> private module raises "The option … has conflicting definition values";
> use `lib.mkForce`. List and attribute-set options merge instead.

## 5. Secrets: what this mechanism is and isn't

`private/README.md` states it plainly: **`.gitignore` isn't encryption.**

| Risk | Why |
| --- | --- |
| Secrets end up in the Nix store | Any string or file referenced by a Nix expression is copied to `/nix/store`, which is world-readable. A password written inline in `private/nix/*.nix` becomes readable by every local user. |
| Accidental commit | A `git add -f` or a changed `.gitignore` publishes the file. |
| Backups | Emacs backups/autosaves are redirected out of project trees by `modules/imports/emacs.nix` to avoid copies of secrets landing in `private/home/`; other editors may not do this. |

Recommended practice:

- Keep secret *values* outside Nix expressions; reference them by **runtime
  path** strings (e.g. `hashedPasswordFile = "/etc/…";`, not `./file`).
- For declarative secrets use an encryption tool as the README suggests,
  like `sops-nix` or `agenix`. Adding one means a new flake input plus its NixOS
  module in `flake.nix` `modules`; neither is present today.
- Never place SSH private keys, API tokens or Tailscale auth keys in
  `private/` as plain Nix values.

## 6. Values that look sensitive but aren't secrets

These appear in tracked files and are configuration, not credentials:
usernames (`nixpii`, `fish`), UID/GID 1000, hostname `nixie`, timezone, DNS
resolvers (Cloudflare), Tailscale enablement (no auth key), Codeberg URL of
`ratbag-git`.
