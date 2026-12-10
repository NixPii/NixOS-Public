{
  config,
  lib,
  pkgs,
  ...
}: let
  ovmf = pkgs.OVMF.override {
    secureBoot = true;
    fdSize4MB = true;
    fdSize2MB = false;
    systemManagementModeRequired = true;
    tpmSupport = true;
    msVarsTemplate = true;
  };
in {
  networking.hostName = "nixie"; # Define your hostname.

  # Networking Section
  networking.networkmanager = {
    enable = true;
  };
  networking.modemmanager.enable = true;

  # Hardware Section including Bluetooth & Input
  hardware = {
    bluetooth = {
      enable = true;
      settings = {
        General = {
          Experimental = true;
          FastConnectable = true;
        };
        Policy = {
          AutoEnable = true;
        };
      };
    };

    i2c.enable = true;

    uinput.enable = true;
    usb-modeswitch.enable = true;
  };

  # Locales
  i18n = {
    defaultLocale = "en_GB.UTF-8";
    supportedLocales = [
      "C.UTF-8/UTF-8"
      "en_US.UTF-8/UTF-8"
      "en_GB.UTF-8/UTF-8"
      "hu_HU.UTF-8/UTF-8"
      "de_DE.UTF-8/UTF-8"
      "pl_PL.UTF-8/UTF-8"
    ];
  };

  # NixOS & Nix Settings
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    download-buffer-size = 134217728;
    auto-optimise-store = true;
    max-jobs = "auto";
  };
  time.timeZone = "Europe/Budapest";
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  environment.etc.hosts.enable = true;
  security.pam.services.swaylock = {};
  security.sudo.wheelNeedsPassword = true;

  # Garbage Collection
  nix.gc.automatic = true;
  nix.gc.dates = "weekly";
  nix.gc.options = "--delete-older-than 7d";
  nix.optimise.automatic = true;

  # Auto updates
  system.autoUpgrade.enable = true;
  system.autoUpgrade.dates = "weekly";
  system.autoUpgrade.flake = "${config.nixpii.system.flakePath}#nixie";

  # SWAP
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 20;
    priority = 100;
  };

  services.udev.packages = with pkgs; [
    liquidctl
  ];

  environment.variables.EDITOR = "nvim";

  environment.sessionVariables = {
    SSL_CERT_FILE = "/etc/ssl/certs/ca-bundle.crt";
    CURL_CA_BUNDLE = "/etc/ssl/certs/ca-bundle.crt";
  };

  environment.etc."ovmf/OVMF_CODE.fd".source = "${ovmf.fd}/FV/OVMF_CODE.fd";

  environment.etc."ovmf/OVMF_VARS.ms.fd".source = "${ovmf.fd}/FV/OVMF_VARS.ms.fd";
}
