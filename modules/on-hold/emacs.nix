{...}: {
  programs.emacs = {
    enable = true;
    extraPackages = epkgs:
    with epkgs; [
      # Git
      magit

      # Completion
      vertico
      consult
      orderless
      marginalia
      embark

      # YouTube
      beacon
      clippy
      minimap

      # Development
      nix-mode
      nixfmt
      pretty-sha-path
      corfu
      cape

      
    ];

    extraConfig = ''
      ;; Disable Emacs auto update
      (setq package-archives nil)

      ;; Completion
      (vertico-mode 1)
      (marginalia-mode 1)
      (global-corfu-mode 1)
      (setq completion-styles '(orderless basic))

      ;; Nav
      (global-set-key (kbd "C-s") #'consult-line)
      (global-set-key (kbd "C-x b") #'consult-buffer)
      (global-set-key (kbd "C-x g") #'magit-status)'';
  };
}
