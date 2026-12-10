# Deployment: Install, Rebuild, Update, Roll Back

- Related: [Hosts](hosts.md) · [Flake](flake.md) ·
  [Troubleshooting](troubleshooting.md)

> [!NOTE]
> Everything below is either plain NixOS/Nix or something this repo defines
> (aliases, `nh`). There are no install scripts (`*.sh` is git-ignored).

## 1. Prerequisites

From the repository README:

- ≥ 12 GB RAM, ≥ 120 GB free disk, AMD or NVIDIA dGPU (iGPUs untested).
- UEFI firmware: every bootloader option in `modules/bootloader.nix` is
  EFI-oriented.
- Use the **`main`** branch for normal installs; `testing` is unstable.
- Flakes enabled (the configuration itself enables `nix-command flakes`, but
  the installer may need `--extra-experimental-features`).

## 2. Path expectations

One option, `nixpii.system.flakePath` (default `/home/nixpii/NixOS-Public`),
tells the config where the flake is checked out:

| Consumer | Value used |
| --- | --- |
| `programs.nh.flake` (`programs/packages.nix`) | `flakePath` |
| `system.autoUpgrade.flake` (`system/sysconfig.nix`) | `"${flakePath}#nixie"` |
| nixd / Emacs trusted dir (`modules/imports/*.nix`) | `flakePath` |

Until you set it, every build prints a warning. Set it in `configuration.nix`
(there's a commented line ready) or in a private module:

```nix
nixpii.system.flakePath = "/home/yourname/NixOS-Public";
```

## 3. First installation

```mermaid
flowchart TD
  A[Boot NixOS installer] --> B[Partition, format, mount at /mnt]
  B --> C[Clone repository]
  C --> D[Generate hardware-configuration.nix<br/>into system/]
  D --> E[Edit configuration.nix:<br/>GPU profile, bootloader, desktops]
  E --> F[Adapt user-specific values<br/>username, Ly default_user, paths]
  F --> G[nixos-install --flake .#nixie]
  G --> H[Set passwords, reboot]
```

1. Partition and mount the target at `/mnt` (standard NixOS procedure).
2. Clone the repository, e.g. into `/mnt/home/nixpii/NixOS-Public`.
3. Replace the throwing placeholder:

   ```bash
   sudo nixos-generate-config --root /mnt --show-hardware-config > system/hardware-configuration.nix
   ```

4. In `configuration.nix`, set at least:
   - `nixpii.system.hardware.gpu.profile` (e.g. `"amd"`);
   - exactly one bootloader (default: `systemd-boot.enable = true`).
5. If you aren't `nixpii`, adapt `users/users.nix`, `home.nix`, the
   `home-manager.users.nixpii` key in `flake.nix`, Ly's `default_user`, and
   the hard-coded paths above. See [development.md](development.md#adapting-the-flake-for-another-user).
6. Install:

   ```bash
   sudo nixos-install --flake .#nixie
   ```

7. Set passwords (none are declared in the repository):

   ```bash
   sudo nixos-enter --root /mnt -c 'passwd nixpii'
   ```

8. Reboot. Ly will offer the installed sessions; Niri is the default while
   `desktop.niri.enable = true` (Plasma 6 is installed too).

## 4. Rebuilding

### Recommended testing-branch workflow (from README)

```bash
sudo nixos-rebuild build --flake .#nixie --show-trace
```

```bash
sudo nixos-rebuild boot --flake .#nixie --show-trace
```

Reboot into the new generation, verify, then use `switch` normally.

### Command reference

| Command | Effect |
| --- | --- |
| `sudo nixos-rebuild build --flake .#nixie` | Build only; creates `./result`. |
| `sudo nixos-rebuild test --flake .#nixie` | Activate now, don't add a boot entry. |
| `sudo nixos-rebuild boot --flake .#nixie` | Add boot entry, activate on next boot. |
| `sudo nixos-rebuild switch --flake .#nixie` | Build, activate and add boot entry. |
| `rebuild` (zsh alias) | `nh os switch` using `NH_OS_FLAKE` = `nixpii.system.flakePath`. |
| `ntest` (zsh alias) | `nh os test`. |
| `nvd diff /run/current-system result` | Compare package versions (installed: `nvd`). |
| `nom build .#nixosConfigurations.nixie.config.system.build.toplevel` | Build with `nix-output-monitor` (installed). |

Home Manager is activated as part of every `switch`/`test`/`boot`. There's no
separate `home-manager switch`.

### Checks

```bash
nix flake check
```

The README notes this catches evaluation problems but not hardware-specific
failures. It will fail on the throwing `hardware-configuration.nix` placeholder
until a real one exists.

## 5. VM testing

```bash
nix build '.#nixosConfigurations.nixie.config.system.build.vm' -o result
```

```bash
./result/bin/run-nixie-vm
```

(The script name follows NixOS's `run-<hostname>-vm` convention.)
Recommended VM settings from the README: `hardware.gpu.profile = "generic"`,
`dev.ai.enable = false`. The VM build still evaluates
`system/hardware-configuration.nix`, so a real or stand-in hardware file is
required (see [hosts.md § hw-test](hosts.md#3-systemhw-testnix-test-hardware)).

## 6. Updating inputs

```bash
nix flake update
```

```bash
nix flake update nixpkgs home-manager
```

Then rebuild. Version history entries such as "Updated Flake inputs"
correspond to committing a new `flake.lock`.

Watch for, after an update:

- "insecure package" errors (e.g. an old Electron): the blanket exception
  was removed in T2.2.0.
- Gear Lever building and launching without the old wrapper overlay (removed in
  T2.2.0).
- `hardware.nvidia.branch` values (`legacy_580`, `legacy_470`) and pinned
  kernels (`linuxPackages_6_12`, `_6_6`) still existing in nixpkgs.

## 7. Automatic maintenance

| Mechanism | Schedule | Configured in |
| --- | --- | --- |
| `system.autoUpgrade` | weekly, flake `"${flakePath}#nixie"` | `system/sysconfig.nix` |
| `nix.gc` | weekly, `--delete-older-than 7d` | `system/sysconfig.nix` |
| `nix.optimise` | automatic | `system/sysconfig.nix` |
| `nix.settings.auto-optimise-store` | on every store write | `system/sysconfig.nix` |
| `programs.nh.clean` | **disabled** | `programs/packages.nix` |

> [!NOTE]
> `system.autoUpgrade` builds whatever is at the configured path with the
> lock file found there. No `--update-input`/`--recreate-lock-file` flags are
> configured, so auto-upgrade does **not** update inputs by itself; it
> re-applies the local checkout. **(based on NixOS defaults for
> `system.autoUpgrade.flags`, which isn't set here)** If the path doesn't
> exist, the upgrade service fails.

## 8. Rolling back

| Situation | Action |
| --- | --- |
| New generation boots but is broken | `sudo nixos-rebuild switch --rollback` |
| New generation doesn't boot | Pick an older generation in the boot menu (systemd-boot/GRUB/Limine). |
| Specific older generation | `sudo nix-env -p /nix/var/nix/profiles/system --list-generations`, then `sudo nix-env -p /nix/var/nix/profiles/system --switch-generation N` and `sudo /nix/var/nix/profiles/system/bin/switch-to-configuration switch` |
| Revert the configuration source | `git checkout <commit>` and rebuild |

> [!WARNING]
> Automatic GC deletes generations older than **7 days** every week. If you
> test risky changes (README: "keep a known-good generation available"),
> either rebuild a known-good commit before GC runs, or pin it with a GC root,
> e.g. `sudo nix-store --add-root /nix/var/nix/gcroots/known-good -r /run/current-system`.

## 9. GPU specialisations at boot

With `hardware.gpu.specialisations.enable = true`, the boot menu contains the
AMD base entry plus entries tagged `NVIDIA-Open`, `NVIDIA-10Series`,
`NVIDIA-Legacy`, `NVIDIA-Fallback`. To switch at runtime to a specialisation
of the current generation:

```bash
sudo /run/current-system/specialisation/nvidia/bin/switch-to-configuration test
```

(Specialisation directory names: `nvidia`, `nvidia-10series`, `nvidia-legacy`,
`nvidia-nouveau`.) Changing kernel/driver usually needs a reboot instead.
