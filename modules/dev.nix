{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.nixpii.system;
in {
  options.nixpii.system = {
    dev = {
      alcom.enable = lib.mkEnableOption ''
        Enable Unity & Alcom together
      '';

      unity.enable = lib.mkEnableOption ''
        Enable only Unity, without Alcom
      '';

      nvim = lib.mkOption {
        type = lib.types.nullOr (
          lib.types.enum [
            "full"
            "minimal"
          ]
        );

        default = null;

        example = "full";

        description = ''
          This description is obviously not complete. Thank you for understanding
        '';
      };

      emacs = {
        enable = lib.mkEnableOption "Enable Emacs";
        config = lib.mkOption {
          type = lib.types.nullOr (
            lib.types.enum [
              "full"
              "minimal"
            ]
          );
          example = "full";
          default = null;

          description = ''
            https://gist.github.com/NicholasLYang/bbe399ce49aa05ec0c225884e87c4efd
            TODO: Actually write stuff here 
          '';
        };
        gui = lib.mkOption {
          default = false;
          example = true;
          description = "Enable the GUI version of Emacs included in this config";
          type = lib.types.bool;
        };
      };

      yazi.enable = lib.mkEnableOption "Enable Yazi";

      lazygit.enable = lib.mkEnableOption "Enable lazygit";
    };
  };

  config = lib.mkMerge [
    {
      assertions = [
        {
          assertion = !(cfg.dev.alcom.enable && cfg.dev.unity.enable);
          message = "You cannot enable both 'nixpii.system.dev.alcom' and 'nixpii.system.dev.unity' simultaneously.";
        }
      ];
    }

    (lib.mkIf (cfg.dev.nvim == null) {
      programs.neovim.enable = false;
    })

    (lib.mkIf (cfg.dev.nvim == "minimal") {
      programs.neovim.enable = true;
    })

    (lib.mkIf (cfg.dev.alcom.enable) {})

    (lib.mkIf (cfg.dev.unity.enable) {
      environment.systemPackages = [pkgs.unityhub];
    })

    (lib.mkIf (cfg.dev.yazi.enable) {
      programs.yazi.enable = true;
    })

    (lib.mkIf (cfg.dev.lazygit.enable) {
      programs.lazygit.enable = true;
    })
  ];
}
