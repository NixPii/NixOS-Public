{
  config,
  options,
  lib,
  ...
}: let
  defaultFlakePath = "/home/nixpii/NixOS-Public";

  # True when nobody set nixpii.system.flakePath, so the default is in use.
  # (Option defaults have priority 1500; anything set by hand is lower.)
  usingDefault = options.nixpii.system.flakePath.highestPrio >= 1500;
in {
  options.nixpii.system.flakePath = lib.mkOption {
    type = lib.types.str;
    default = defaultFlakePath;
    example = "/home/yourname/NixOS-Public";
    description = ''
      Absolute path of the local checkout of this flake.

      Used by:
        - nh (programs.nh.flake / NH_OS_FLAKE, the rebuild & ntest aliases)
        - system.autoUpgrade
        - nixd in Neovim and Emacs (option completion)
        - Emacs trusted-content (LSP auto-start)
    '';
  };

  config = lib.mkIf usingDefault {
    warnings = [
      ''
        nixpii.system.flakePath is not set, so the default is used:
        ${defaultFlakePath}

        nh, system.autoUpgrade and nixd (Neovim / Emacs) all read this path.
        If your checkout lives somewhere else, set it in configuration.nix
        (or a private module), for example:
        nixpii.system.flakePath = "/home/yourname/NixOS-Public";

        Setting it, even to the default value, silences this warning.
      ''
    ];
  };
}
