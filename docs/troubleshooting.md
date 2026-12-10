# Troubleshooting

Things that tend to break in this repo, why they break, and how to fix them.

- Related: [Deployment](deployment.md) · [Hosts](hosts.md)

## General debugging toolkit

| Goal | Command |
| --- | --- |
| Full stack trace on evaluation errors | `sudo nixos-rebuild build --flake .#nixie --show-trace` |
| Readable build progress | `nom build .#nixosConfigurations.nixie.config.system.build.toplevel` |
| Inspect an option's final value | `nix eval .#nixosConfigurations.nixie.config.<path>` |
| See where an option is defined | `nixos-option <path>` (non-flake) or `nix repl` → `:lf .` → `nixosConfigurations.nixie.options.<path>.definitionsWithLocations` |
| Compare generations | `nvd diff /run/current-system ./result` |
| Service logs | `journalctl -u <service> -b` |
| Kernel log (GPU) | `journalctl -k -b` |
| Previous boot | `journalctl -b -1` |

The README's issue checklist (GPU model, nixpkgs revision, kernel version,
selected GPU profile, NVIDIA driver version, Wayland/X11, `nixos-rebuild`,
`journalctl` and kernel logs, tested commit, local changes) is a good list of
what to collect.

---

## Build aborts: "No hardware configuration found"

**Cause:** `system/hardware-configuration.nix` is a deliberate `throw`
placeholder ([hosts.md](hosts.md#21-the-placeholder)). Every evaluation,
including `nix flake check` and VM builds, hits it.

**Fix:** generate the real file on the target machine:

```bash
sudo nixos-generate-config --show-hardware-config > ./system/hardware-configuration.nix
```

For evaluation-only testing, temporarily import `system/hw-test.nix` instead
(see [hosts.md § hw-test](hosts.md#3-systemhw-testnix-test-hardware)).

## "The option `nixpii.gpu' does not exist" (or `nixpii.ai`)

**Cause:** following the text of a GPU/AI evaluation warning, which still uses
outdated paths (or an older copy of the README).

**Fix:** use `nixpii.system.hardware.gpu.*` and `nixpii.system.dev.ai.*`
([options-reference.md](options-reference.md)).

## Warning: "Generic GPU profile is selected" / "No GPU profile has been selected"

Expected with the committed `configuration.nix` (`profile = "generic"`). Set
the profile that matches your GPU. The warning isn't fatal.

## "conflicting definition values" for a `nixpii.system.*` option

**Cause:** the option is set in `configuration.nix` *and* to a different value
in a private module (or elsewhere) at the same priority.

**Fix:** change it in one place only, or use `lib.mkForce` in the private
module.

## Kernel setting is ignored

**Cause:** the default kernel in `modules/gpu.nix` is only `mkDefault`, so a
normal setting should win, unless you use the `nvidia-10series`,
`nvidia-legacy` or `nouveau` profile, which pin kernels with `mkForce` because
those drivers need them. Another module setting a *different* kernel with
`mkDefault` causes a conflict error instead.

**Fix:** set it normally (`boot.kernelPackages = pkgs.linuxPackages_latest;`).
Only use `lib.mkForce` if you really want to override a legacy profile's pin,
because that can break the driver.

Check the result:

```bash
nix eval .#nixosConfigurations.nixie.config.boot.kernelPackages.kernel.version
```

## Bootloader assertion failures

Messages such as "Enable exactly one bootloader option … Currently enabled: 0"
or "Nice try, but os-prober can't be enabled when limine is enabled" come from
`modules/bootloader.nix`. Enable exactly one of `systemd-boot`, `grub_minimal`,
`grub_full`, `limine` (zero is an error too since T2.2.0); use
`grub_enable_os_prober` only with GRUB.

## Wrong session starts after login

With `desktop.niri.enable = true` (the module default), the default session is
Niri (`mkOverride 900`). Pick another session in Ly, or set it normally in a
private module: `services.displayManager.defaultSession = "plasma";`.

## NVIDIA: black screen / driver fails to build

- Make sure the profile matches the GPU generation (Turing+ → `nvidia`,
  Pascal → `nvidia-10series`, Kepler → `nvidia-legacy`).
- Legacy profiles pin kernels 6.12 / 6.6 with `mkForce`; if those kernel
  attributes are removed from nixpkgs after an update, evaluation fails.
  Adjust the pin in `modules/gpu.nix`.
- Inspect `journalctl -k -b | grep -i nvidia`.
- Boot an older generation or, with specialisations enabled, the
  `NVIDIA-Fallback` (Nouveau) entry.

The README notes NVIDIA receives less physical testing than AMD.

## Ollama doesn't use the GPU

- `nixpii.system.dev.ai.enable` must be `true` (it's `false` in the
  committed config).
- `acceleration` must match the hardware (`rocm` for AMD, `cuda` for NVIDIA).
- For unsupported AMD chips, set `rocm.overrideGfx` (e.g. `"11.0.0"`).
- If you see the warning "nixpii.ai.rocm options are configured, but …", ROCm
  options are set while `acceleration` isn't `"rocm"`.
- Logs: `journalctl -u ollama -b`.

## Private modules aren't loaded

Check the evaluation trace:

```text
trace: Auto-importing private nix modules: []
```

- File must end in `.nix` and be directly inside `private/nix/` or
  `private/home/` (no subdirectories).
- NixOS modules go in `nix/`, Home Manager modules in `home/`. Mixing them up
  causes "option does not exist" errors.
- If the file exists but isn't listed, it may be invisible to the flake
  because it's untracked; see [secrets.md § verifying the loader](secrets.md#verifying-the-loader).

## Home Manager activation fails on existing files

**Cause:** a file HM wants to manage already exists. HM renames it to
`*.bak` (`backupFileExtension = "bak"`), but fails if that `.bak` already
exists.

**Fix:** inspect `journalctl -u home-manager-nixpii -b`, move/delete the old
`.bak` file, and rebuild.

## Insecure or broken package errors

- "Package 'electron-X' is marked as insecure": since T2.2.0 no insecure
  package is permitted. Find which package pulls it in (the error names it),
  then either drop that package or, after checking why it's flagged, permit
  that exact version in a private module:
  `nixpkgs.config.permittedInsecurePackages = [ "electron-X.Y.Z" ];`
- Packages depending on GTK2 are allowed with a warning via
  `nixpkgs.config.problems.handlers."gtk+".broken = "warn"`. Other "broken"
  packages still fail.

## Gear Lever fails to build or launch

T2.2.0 removed the old wrapper overlay, so `gearlever` is the plain nixpkgs
package. If it fails to build, or launches without finding its tools, the old
fix may still be needed. It rewrote `makeWrapperArgs` and added
`gappsWrapperArgs` in `preFixup` (see `git log -p -- extra/fix-broken.nix`).
Inspect `pkgs.gearlever.makeWrapperArgs` in `nix repl` before re-adding it.

## DNS doesn't resolve

`system/firewall.nix` forces systemd-resolved to use Cloudflare with
`DNSOverTLS = "yes"` and `DNSSEC = "yes"`. Networks that block TCP 853, or
captive portals, will fail.

```bash
resolvectl status
```

```bash
resolvectl query nixos.org
```

Temporary workaround: override in a private module, e.g.
`services.resolved.settings.Resolve.DNSOverTLS = lib.mkForce "opportunistic";`.

## Tailscale issues

Tailscale runs with `TS_DEBUG_FIREWALL_MODE=nftables` and the firewall uses
`checkReversePath = "loose"`. Check `journalctl -u tailscaled -b` and
`sudo nft list ruleset`.

## `nh` / auto-upgrade can't find the flake

`programs.nh.flake` and `system.autoUpgrade.flake` come from
`nixpii.system.flakePath` (default `/home/nixpii/NixOS-Public`, with a warning
while unset). If the repository is elsewhere, the `rebuild`/`ntest` aliases and
the weekly upgrade fail. Set `flakePath` to the real location. Check:
`systemctl status nixos-upgrade.service`.

## nixd / Emacs LSP shows no NixOS options

Both editor configs evaluate `builtins.getFlake "${flakePath}"` using
`nixpii.system.flakePath`. Make sure it points at the real checkout. In Emacs,
LSP only auto-starts for files inside that directory (`trusted-content`);
elsewhere run `M-x eglot`.

## Emacs isn't installed

Emacs needs **both** `nixpii.system.dev.emacs.enable = true` and
`nixpii.system.dev.emacs.config = "full"`. Setting only `config` prints a
warning saying Emacs isn't enabled.

## `test` no longer runs `nh os test`

The alias was renamed to `ntest` in T2.2.0 so it stops shadowing the shell's
`test` builtin.

## VR libraries aren't found by foreign binaries

`modules/vr.nix` enables nix-ld (`mkDefault true`) and adds its libraries. If
it still fails, check whether some module sets
`programs.nix-ld.enable = false;`, and whether the missing library is in the
list in `modules/vr.nix`.

## Disk usage grows quickly

- `hardware.gpu.specialisations.enable` multiplies system closures.
- `virt.qemu_full`, ROCm (`rocmSupport = true` with `amd`) and AI tooling are
  large.
- GC runs weekly (7-day retention); run `sudo nix-collect-garbage -d` and
  `nix-store --optimise` (aliases `garbage-collect`, `optimise`) manually if
  needed.
