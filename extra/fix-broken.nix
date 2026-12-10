{pkgs, ...}: {
  nixpkgs.overlays = [
    # 1. Vulkan Validation Layer override fix
    (final: prev: {
      vulkan-validation-layers = prev.vulkan-validation-layers.overrideAttrs (old: {
        cmakeFlags = ["-DUPDATE_DEPS=OFF"] ++ old.cmakeFlags;
      });
    })

    # 2. Nautilus gstreamer patch
    (final: prev: {
      nautilus = prev.nautilus.overrideAttrs (nprev: {
        buildInputs =
          nprev.buildInputs
          ++ (with pkgs.gst_all_1; [
            gst-plugins-good
            gst-plugins-bad
          ]);
      });
    })
  ];

  environment.pathsToLink = ["share/thumbnailers"];

  # Nautilus extensions

  programs.nautilus-open-any-terminal = {
    enable = false;
    terminal = "ghostty";
  };

  # This stays until packages move from GTK2 -> GTK 3 or GTK 4
  nixpkgs.config = {
    problems.handlers = {"gtk+".broken = "warn";};
  };

  environment.systemPackages = with pkgs; [
    nautilus
    gearlever
  ];
}
