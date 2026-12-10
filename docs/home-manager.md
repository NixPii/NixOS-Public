# Home Manager

Home Manager (HM) manages the user environment of `nixpii`. It runs as a
NixOS module, so `nixos-rebuild` builds and activates the HM generation
together with the system.

- Related: [Flake § inline HM module](flake.md#33-inline-home-manager-module) ·
  [Modules § Emacs](modules.md#modulesimportsemacsnix-emacs-home-manager) ·
  [Modules § Alcom](modules.md#modulesimportsalcomnix-alcom--unity-home-manager) ·
  [Secrets](secrets.md)

## 1. Integration

From `flake.nix`:

```nix
home-manager = {
  useGlobalPkgs = true;
  useUserPackages = true;
  users.nixpii.imports = [ ./home.nix catppuccin.homeModules.catppuccin ];
  extraSpecialArgs = { inherit inputs; };
  backupFileExtension = "bak";
};
```

```mermaid
flowchart TD
  NIX[NixOS evaluation] -->|home-manager.nixosModules.home-manager| HMN[home-manager.users.nixpii]
  HMN --> HOME[home.nix]
  HMN --> CAT[catppuccin.homeModules.catppuccin]
  HOME --> TH[home/theming.nix]
  HOME --> HP[home/home-packages.nix]
  HOME --> AL[modules/imports/alcom.nix]
  HOME --> EM[modules/imports/emacs.nix]
  HOME --> PR["${inputs.private}/home_private.nix"]
  PR --> PH["private/home/*.nix"]
  NIX -. osConfig .-> AL
  NIX -. osConfig .-> EM
```

Module arguments available in HM modules here:

| Argument | Source |
| --- | --- |
| `config`, `lib`, `pkgs` | HM (with `pkgs` = system pkgs because of `useGlobalPkgs`) |
| `osConfig` | HM's NixOS integration; the evaluated NixOS config |
| `inputs` | `extraSpecialArgs` |

`nixpkgs-stable` is **not** available in HM modules.

`lib.hm` (used by `alcom.nix` for `lib.hm.dag.entryAfter`) is HM's library
extension.

## 2. `home.nix`

### Identity and locale

| Setting | Value |
| --- | --- |
| `home.username` / `home.homeDirectory` | `nixpii` / `/home/nixpii` |
| `home.stateVersion` | `"26.05"` |
| `home.language.base`, `.time` | `en_GB.UTF-8` |
| `home.language.monetary`, `.paper`, `.measurement` | `hu_HU.UTF-8` |

### Imports

`./home/theming.nix`, `./home/home-packages.nix`,
`./modules/imports/alcom.nix`, `./modules/imports/emacs.nix`,
`"${inputs.private}/home_private.nix"`.

### Shells

**Bash**: enabled; `bashrcExtra` sets `PS1='\u@\[\e[92m\]\H\[\e[0m\] \w\n> '`.

**Zsh**: enabled with `dotDir = config.home.homeDirectory` (keeps `.zshrc` in
`$HOME`), completion, syntax highlighting, autosuggestions, Oh My Zsh and the
following:

```nix
initContent = lib.mkBefore ''
  export ZSH="${pkgs.oh-my-zsh}/share/oh-my-zsh"
  fastfetch
'';
```

`mkBefore` places this at the start of the generated init content, so
`fastfetch` runs at the beginning of every interactive zsh.

Zsh aliases:

| Alias | Command | Note |
| --- | --- | --- |
| `rebuild` | `nh os switch` | uses `NH_OS_FLAKE` from `programs.nh.flake` |
| `ntest` | `nh os test` | renamed from `test` in T2.2.0 so the shell builtin `test` is no longer shadowed |
| `garbage-collect` | `nix-collect-garbage -d` | without `sudo`, old generations are deleted only for profiles the user owns (system generations need `sudo`) |
| `garbage-weekly` | `nix-collect-garbage --delete-older-than 7d` | |
| `optimise` | `nix-store --optimise` | |
| `ls`, `la`, `lah`, `ll`, `l.`, `lt` | `eza …` variants with icons/hyperlinks | |
| `c` | `clear` | |
| `v`, `vim` | `nvim` | |

Oh My Zsh plugins (51): aliases, alias-finder, colored-man-pages,
common-aliases, conda, conda-env, copypath, docker, docker-compose, dotnet,
dotenv, emoji, fzf, pyenv, python, sudo, tailscale, zsh-interactive-cd,
copyfile, copybuffer, dirhistory, colorize, command-not-found, git,
git-auto-fetch, git-commit, git-escape-magic, git-extras, gitfast, git-flow,
github, gitignore, git-prompt, jj, gpg-agent, gradle, history,
history-substring-search, kate, man, nmap, perms, qrcode, safe-paste, screen,
ssh, ssh-agent, themes, torrent, vi-mode, golang.

**oh-my-posh**: enabled for zsh with the `catppuccin` theme.

The `catimg` command (T2.1.5 changelog) is installed system-wide from
`programs/packages.nix`; the former `catimg` oh-my-zsh plugin was dropped.

### Programs and services

| Program | Configuration |
| --- | --- |
| `programs.fuzzel` | enabled; colours commented out (catppuccin HM module themes it, see below) |
| `programs.ghostty` | theme "Catppuccin Macchiato", font "0xProto Nerd Font", `ctrl+t=new_tab` |
| `programs.kitty` | theme file `Catppuccin-Macchiato`, 0xProto Nerd Font 12, bash/zsh integration |
| `programs.onlyoffice` | `UITheme = "theme-contrast-dark"`, `titlebar = "OnlyOffice"` |
| `programs.swaylock` | Catppuccin colour settings (base `1e1e2e`, ring/text colours) |
| `programs.direnv` | zsh + bash integration, `nix-direnv` |
| `programs.vesktop` | enabled |
| `services.swaync` | enabled (notification daemon for Wayland compositors) |
| `fonts.fontconfig.enable` | `true` (also set in `home/theming.nix`) |
| `xdg.userDirs` | enabled, `createDirectories = true` |
| `home.pointerCursor` | Bibata-Modern-Ice, 24 px, GTK + X11; the only cursor theme in the config |

### OpenVR path registry

```nix
xdg.configFile."openvr/openvrpaths.vrpath".text = builtins.toJSON {
  version = 1; jsonid = "vrpathreg"; external_drivers = null;
  config = [ "${steam}/config" ]; log = [ "${steam}/logs" ];
  runtime = [ "${pkgs.opencomposite}/lib/opencomposite" ];
};   # steam = "${config.xdg.dataHome}/Steam"
```

Makes OpenVR games use **OpenComposite** (OpenVR → OpenXR), which together
with WiVRn (`modules/vr.nix`) lets SteamVR titles run without SteamVR. This is
written unconditionally, even when VR and Steam are disabled, and it pulls
`opencomposite` into the HM closure.

## 3. `home/home-packages.nix`

Despite its name, it contains no packages; it writes desktop helper files:

| File | Purpose |
| --- | --- |
| `~/.config/xfce4/helpers.rc` | `TerminalEmulator=ghostty`; Thunar/Xfce "open terminal here" uses Ghostty (changelog V1.0.1). |
| `~/.local/share/xfce4/helpers/ghostty.desktop` | Xfce helper definition for Ghostty with working-directory flags. |
| `xdg.desktopEntries."Steam-BigPicture"` | Launcher that shuts Steam down, kills leftovers, and restarts it in Big Picture mode (Steam Controller use). |

## 4. `home/theming.nix`

### catppuccin HM module

```nix
catppuccin = {
  enable = true; autoEnable = false;
  flavor = "macchiato"; accent = "pink";
  fuzzel.enable = true;
  fzf = { enable = true; flavor = "macchiato"; };
  eza.enable = true;
  vscode.profiles."catppuccin".enable = true;
};
```

`autoEnable = false` means only the explicitly listed ports are themed
(fuzzel, fzf, eza, a VS Code profile). **(upstream semantics)**

### GTK

| Setting | Value |
| --- | --- |
| `gtk.colorScheme` | `dark` |
| `gtk.theme` | overridden `catppuccin-gtk` (macchiato, pink, standard) → `catppuccin-macchiato-pink-standard` |
| `gtk.iconTheme` | `catppuccin-papirus-folders` (macchiato, mauve) → `Papirus-Dark` |
| GTK cursor | not set here; `home.pointerCursor.gtk.enable` (in `home.nix`) applies Bibata-Modern-Ice to GTK |
| `gtk.font` | Noto Sans 10 |
| `gtk.gtk3.extraConfig` | common settings + XFT antialias/hinting (`hintmedium`, `rgb`) |
| `gtk.gtk4` | `theme = null` (keep libadwaita/Nautilus native); common settings |

`commonGtkSettings`: cursor blink (1000 ms), decoration layout
`icon:minimize,maximize,close`, animations on, event sounds on, input feedback
sounds off, primary-button-warps-slider, sound theme `freedesktop`.

### Qt

```nix
qt = {
  enable = true;
  platformTheme.name = "qtct";
  style.name = "kvantum";
  kvantum = { enable = true; themes = [ catppuccinKvantum ]; settings.General.theme = "catppuccin-macchiato-pink"; };
  qt5ctSettings = qtctSettings;   # style kvantum, icons Papirus-Dark, xdg-desktop-portal dialogs, "Noto Sans,10"
  qt6ctSettings = qtctSettings;
};
```

### Cursor

Bibata-Modern-Ice is the cursor everywhere. It's set once, in `home.nix`:

```nix
home.pointerCursor = {
  enable = true; name = "Bibata-Modern-Ice"; package = pkgs.bibata-cursors; size = 24;
  gtk.enable = true;   # GTK apps
  x11.enable = true;   # X11 / XWayland
};
```

`home/theming.nix` deliberately does **not** set `gtk.cursorTheme`, so there is
no second cursor theme competing with it (a Catppuccin Frappe Blue cursor was
removed in T2.2.0).

## 5. HM modules stored in `modules/imports/`

| File | Gate (`osConfig`) | Summary |
| --- | --- | --- |
| `modules/imports/emacs.nix` | `nixpii.system.dev.emacs.enable` and `dev.emacs.config == "full"` | Full Emacs IDE config; see [modules.md](modules.md#modulesimportsemacsnix-emacs-home-manager). |
| `modules/imports/alcom.nix` | `nixpii.system.dev.alcom.enable` | Alcom + Unity Hub + FHS editor wrapper; see [modules.md](modules.md#modulesimportsalcomnix-alcom--unity-home-manager). |

They are imported by relative path from `home.nix`, so they are part of every
HM evaluation and decide internally (via `lib.mkIf`) whether to emit config.

## 6. Private HM modules

`"${inputs.private}/home_private.nix"` auto-imports every `*.nix` file in
`private/home/`. Typical uses: Git identity, SSH config, personal
programs. See [secrets.md](secrets.md).

```nix
# private/home/git.nix
{ ... }: {
  programs.git = {
    enable = true;
    settings.user = { name = "Your Name"; email = "you@example.org"; };
  };
}
```

(The exact `programs.git` option names depend on the HM revision in
`flake.lock`.)

## 7. File collisions and backups

When HM wants to create a file that already exists and isn't managed by HM,
it moves the old file to `<name>.bak` (`backupFileExtension = "bak"`). If a
`.bak` already exists, activation can still fail. Delete or rename the old
backup. See [troubleshooting.md](troubleshooting.md#home-manager-activation-fails-on-existing-files).

## 8. Extending

- New user setting used everywhere: put it in `home.nix` or a new file in
  `home/` and add it to `home.nix` `imports`.
- Setting controlled by a system switch: declare the option in a NixOS module
  under `modules/`, then write an HM module that reads
  `osConfig.nixpii.system.<…>` (pattern of `alcom.nix`) and import it from
  `home.nix`.
- Adding a second HM user: add `home-manager.users.<name>` in `flake.nix`'s
  inline module with its own `home.nix`. The existing `home.nix` hard-codes
  `nixpii` paths.
