{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.nixpii.system.bootloader;
  enabledBootloadersCount = lib.count (x: x) [
    cfg.grub_minimal.enable
    cfg.grub_full.enable
    cfg.limine.enable
    cfg.systemd-boot.enable
  ];
in
{
  options.nixpii.system.bootloader = {
    grub_minimal.enable = lib.mkEnableOption ''
      Change the default bootloader to GRUB
    '';

    limine.enable = lib.mkEnableOption ''
      Change the default Bootloader to Limine, good for UEFI Secure Boot booting
    '';

    plymouth_config.enable = lib.mkEnableOption ''
      Enable the plymouth pre-configured bootscreen
    '';

    grub_full.enable = lib.mkEnableOption ''
      Enable the full GRUB config.
    '';

    grub_enable_os_prober.enable = lib.mkEnableOption ''
      Enable GRUB to use os-prober (default: false)
    '';

    systemd-boot.enable = lib.mkEnableOption "Change the default bootloader to systemd-boot";
  };

  config = lib.mkMerge [
    {
      assertions = [
        {
          assertion = enabledBootloadersCount == 1; # Exactly one bootloader, not zero, not two
          message = "Enable exactly one bootloader option (grub_minimal, grub_full, limine or systemd-boot). Currently enabled: ${toString enabledBootloadersCount}.";
        }
        {
          assertion = !(cfg.grub_enable_os_prober.enable && cfg.limine.enable); # Check if both os-prober and Limine are enabled and throw expection
          message = "Nice try, but os-prober can't be enabled when limine is enabled, it is strictly a Grub option.";
        }
        {
          assertion = !(cfg.grub_enable_os_prober.enable && cfg.systemd-boot.enable); # Check if both os-prober and systemd-boot are enabled and throw expection
          message = "Nice try, but os-prober can't be enabled when systemd-boot is enabled, it is strictly a Grub option.";
        }
      ];
    }

    # Grub section
    (lib.mkIf cfg.grub_minimal.enable {
      boot.loader.grub = {
        enable = true;
        device = "nodev";
        efiSupport = true;
        copyKernels = true;
        memtest86.enable = false;
      };
      boot.loader.efi.canTouchEfiVariables = true;
    })

    (lib.mkIf cfg.grub_full.enable {
      boot = {
        loader.grub = {
          enable = true;
          device = "nodev";
          efiSupport = true;
          copyKernels = true;
          memtest86.enable = true;
        };
        loader.efi.canTouchEfiVariables = true;
        loader.limine.enable = false;
        kernelParams = [
          "drm.panic_screen=qr_code"
          "panic=0"
          "systemd.show_status=auto"
          "boot.shell_on_fail"
        ];
        initrd.systemd.enable = true;
      };
    })

    (lib.mkIf cfg.grub_enable_os_prober.enable {
      boot.loader.grub.useOSProber = true;
    })

    # Limine section
    (lib.mkIf cfg.limine.enable {
      boot.loader.limine.enable = true;
    })

    # Plymouth
    (lib.mkIf cfg.plymouth_config.enable {
      boot.plymouth = {
        enable = true;
        theme = "blahaj";
        themePackages = [ pkgs.plymouth-blahaj-theme ];
      };
    })

    # Systemd-boot section
    (lib.mkIf cfg.systemd-boot.enable {
      boot.loader.systemd-boot.enable = true;
      boot.loader.efi.canTouchEfiVariables = true;
    })
  ];
}
