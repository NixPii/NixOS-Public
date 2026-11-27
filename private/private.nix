{lib, ...}: let
  dir = ./nix;

  entries = builtins.readDir dir;

  nixFiles = lib.filter (
    name:
      lib.hasSuffix ".nix" name
      && builtins.elem entries.${name} ["regular" "symlink"]
  ) (builtins.attrNames entries);

  modules = map (name: dir + "/${name}") nixFiles;
in {
  imports =
    builtins.trace
    "Auto-importing private nix modules: ${builtins.toJSON nixFiles}"
    modules;
}
