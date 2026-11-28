{pkgs, ...}: {
  users.groups.nixpii = {
    gid = 1000;
  };

  users.users.nixpii = {
    isNormalUser = true;
    group = "nixpii";
    extraGroups = [
      "wheel"
      "wireshark"
      "kvm"
      "libvirt"
      "docker"
      "dialout"
      "libvirtd"
      "ydotool"
      "video"
      "render"
    ];
    uid = 1000;
    createHome = true;
    home = "/home/nixpii";
    description = "nixpii";
    shell = pkgs.zsh;
  };

  users.users.root = {
    shell = pkgs.bash;
  };

  users.users.fish = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "video"
      "render"
    ];
    createHome = true;
    description = "Fish user";
    shell = pkgs.fish;
  };

  programs.fish.enable = true;

  # Experimenting setting Fish as the default shell, may revert
}
