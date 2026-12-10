{
  config,
  osConfig,
  lib,
  pkgs,
  ...
}: let
  cfg = osConfig.nixpii.system;
  flakePath = cfg.flakePath;
  flakeHost = "nixie";
  autoStartLsp = true;

  # Folders Emacs treats as trusted (LSP auto-start, local variables)
  trustedDirs = [
    "${flakePath}/"
  ];

  emacsPackages = epkgs': let
    epkgs = epkgs'.overrideScope (_: _: {flymake = null;});
  in
    with epkgs; [
      # Git
      magit
      diff-hl

      # Completion (telescope / nvim-cmp equivalents)
      vertico
      consult
      orderless
      marginalia
      embark
      embark-consult
      corfu
      cape

      # Languages without a built-in Emacs mode
      nix-ts-mode
      gdscript-mode # Godot

      # Tooling
      apheleia # Format on save (conform-nvim equivalent)
      envrc # direnv / nix-direnv integration, per buffer

      # UI
      catppuccin-theme

      # Tree-sitter grammars, prebuilt by nixpkgs
      (treesit-grammars.with-grammars (
        g:
          with g; [
            tree-sitter-bash
            tree-sitter-css
            tree-sitter-dockerfile
            tree-sitter-gdscript
            tree-sitter-go
            tree-sitter-gomod
            tree-sitter-gowork
            tree-sitter-html
            tree-sitter-java
            tree-sitter-json
            tree-sitter-lua
            tree-sitter-markdown
            tree-sitter-markdown-inline
            tree-sitter-nix
            tree-sitter-python
            tree-sitter-ruby
            tree-sitter-rust
            tree-sitter-toml
            tree-sitter-yaml
          ]
      ))
    ];

  # Language servers, formatters & linters
  devTools = pkgs.symlinkJoin {
    name = "emacs-dev-tools";
    paths = with pkgs; [
      # Git (magit, diff-hl) & direnv (envrc)
      git
      direnv

      # Search (consult-ripgrep, M-s r)
      ripgrep

      # Nix
      nixd
      nixfmt

      # Go
      gopls
      gofumpt

      # Python
      basedpyright
      black

      # Bash
      bash-language-server
      shellcheck
      shfmt

      # Java
      jdt-language-server

      # HTML / CSS / JSON
      vscode-langservers-extracted

      # Ruby
      solargraph

      # Rust
      rust-analyzer
      rustfmt

      # Markdown
      marksman

      # Lua
      lua-language-server
      stylua

      # YAML
      yaml-language-server
    ];
  };

  # LSP workspace settings
  lspSettings = {
    nixd = {
      nixpkgs.expr = ''(builtins.getFlake "${flakePath}").nixosConfigurations.${flakeHost}.pkgs'';
      options.main.expr = ''let f = builtins.getFlake "${flakePath}"; n = f.nixosConfigurations.${flakeHost}.options; h = n.home-manager.users.type.getSubOptions []; in f.nixosConfigurations.${flakeHost}.pkgs.lib.recursiveUpdateUntil (_: l: r: (l._type or null) == "option" || (r._type or null) == "option") n h'';
      formatting.command = [
        "nixfmt"
        "-"
      ]; # bare stdin invocation is deprecated
    };

    gopls = {
      gofumpt = true;
      completeUnimported = true;
      usePlaceholders = true;
      staticcheck = true;
      analyses = {
        unusedparams = true;
        shadow = true;
      };
      hints = {
        assignVariableTypes = true;
        compositeLiteralFields = true;
        compositeLiteralTypes = true;
        constantValues = true;
        functionTypeParameters = true;
        parameterNames = true;
        rangeVariableTypes = true;
      };
    };

    # No automatic schema catalog downloads (schemastore.org, CRD store)
    yaml = {
      schemaStore.enable = false;
      kubernetesCRDStore.enable = false;
    };

    # No prompts to apply bundled third-party library definitions
    Lua.workspace.checkThirdParty = "Disable";
  };

  # JSON text -> Emacs Lisp string literal (JSON string escapes are valid Emacs Lisp string escapes).
  # Parsed with `json-parse-string' at startup.
  lspSettingsElisp = builtins.toJSON (builtins.toJSON lspSettings);

  lspModes = [
    "nix-ts-mode"
    "go-ts-mode"
    "go-mod-ts-mode"
    "go-work-ts-mode"
    "python-ts-mode"
    "bash-ts-mode"
    "java-ts-mode"
    "json-ts-mode"
    "ruby-ts-mode"
    "rust-ts-mode"
    "html-ts-mode"
    "css-ts-mode"
    "markdown-ts-mode"
    "lua-ts-mode"
    "yaml-ts-mode"
  ];
in {
  config = lib.mkIf (cfg.dev.emacs.enable && cfg.dev.emacs.config == "full") {
    programs.emacs = {
      enable = true;
      package =
        if cfg.dev.emacs.gui == true
        then pkgs.emacs
        else pkgs.emacs-nox;

      extraPackages = emacsPackages;

      extraConfig = ''
        ;;; -*- lexical-binding: t -*-

        ;; Variables/functions set here before their package is loaded
        ;; (silences byte-compiler warnings, no runtime effect).
        (defvar treesit-auto-install-grammar)
        (defvar network-security-level)
        (defvar gnutls-verify-error)
        (defvar gnutls-min-prime-bits)
        (defvar display-line-numbers-type)
        (defvar catppuccin-flavor)
        (defvar corfu-auto)
        (defvar corfu-auto-delay)
        (defvar corfu-auto-prefix)
        (defvar corfu-cycle)
        (defvar eglot-autoshutdown)
        (defvar eglot-events-buffer-config)
        (defvar eglot-server-programs)
        (defvar apheleia-mode-alist)
        (defvar which-key-idle-delay)
        (declare-function diff-hl-magit-pre-refresh "diff-hl")
        (declare-function diff-hl-magit-post-refresh "diff-hl")

        ;; -----------------------------------------------------------
        ;; Security & reproducibility
        ;; -----------------------------------------------------------

        ;; Packages come from Nix only: no package.el archives.
        (setq package-archives nil)

        ;; Grammars come from Nix only: never git clone + compile them.
        (setq treesit-auto-install-grammar 'never)

        ;; Strict TLS for anything that does use the network (eww, url.el).
        (setq network-security-level 'high
              gnutls-verify-error t
              gnutls-min-prime-bits 3072)

        ;; Content Emacs may run code from (Flymake, language servers).
        ;; `trusted-content' is a risky local variable, so files and
        ;; .dir-locals.el cannot change it.
        (unless (eq trusted-content :all)
          (dolist (dir '(${lib.concatMapStringsSep " " builtins.toJSON trustedDirs}))
            (add-to-list 'trusted-content (abbreviate-file-name dir))))

        ;; Keep backups, auto-saves and lock files (foo~, #foo#, .#foo) out
        ;; of project trees, e.g. out of private/home/ in this repository.
        ;; Private to the user, since they can hold copies of secrets.
        (let ((backups (locate-user-emacs-file "backups/"))
              (auto-saves (locate-user-emacs-file "auto-saves/"))
              (locks (locate-user-emacs-file "locks/")))
          (dolist (dir (list backups auto-saves locks))
            (make-directory dir t)
            (set-file-modes dir #o700))
          (setq backup-directory-alist `(("." . ,backups))
                auto-save-file-name-transforms `((".*" ,auto-saves t))
                lock-file-name-transforms `((".*" ,locks t))
                backup-by-copying t))

        ;; -----------------------------------------------------------
        ;; Dev tools (Nix store paths, Emacs only)
        ;; -----------------------------------------------------------
        (let ((bin "${devTools}/bin"))
          (setenv "PATH" (concat bin path-separator (getenv "PATH")))
          (add-to-list 'exec-path bin))

        ;; -----------------------------------------------------------
        ;; Editor defaults (mirrors the nvf options)
        ;; -----------------------------------------------------------
        (setq-default indent-tabs-mode nil
                      tab-width 2
                      standard-indent 2)
        (setq display-line-numbers-type 'relative
              use-short-answers t
              ring-bell-function #'ignore)
        (add-hook 'prog-mode-hook #'display-line-numbers-mode)
        (global-hl-line-mode 1)
        (electric-pair-mode 1)
        (savehist-mode 1)
        (save-place-mode 1)
        (recentf-mode 1)

        ;; -----------------------------------------------------------
        ;; Learning aids (all built in; the standard key bindings stay)
        ;; -----------------------------------------------------------
        ;; Press a prefix such as C-x and wait: a popup lists what comes next.
        (setq which-key-idle-delay 0.5)
        (which-key-mode 1)
        ;; After C-x o, C-x { and similar, keep pressing just the last key.
        (repeat-mode 1)
        ;; Right-click shows a menu of what can be done at that spot.
        (context-menu-mode 1)
        ;; Typing replaces the selected text, like in other editors.
        (delete-selection-mode 1)
        ;; Reload files that changed on disk (git checkout, formatters).
        (global-auto-revert-mode 1)
        (column-number-mode 1)
        ;; Put the cursor in help windows, so `q' closes them right away.
        (setq help-window-select t)

        ;; -----------------------------------------------------------
        ;; Terminal
        ;; -----------------------------------------------------------
        ;; Mouse support is left to Emacs: it turns `xterm-mouse-mode' on by
        ;; itself in kitty. While it is on, select with Shift+drag to use
        ;; kitty's own selection, and kill (C-w / M-w) to copy to the system
        ;; clipboard. Paste from other programs with kitty's Ctrl+Shift+V.
        (menu-bar-mode -1) ; F10 still opens the menu
        ;; Unicode box-drawing borders for child frames (Corfu popup).
        (standard-display-unicode-special-glyphs)

        ;; -----------------------------------------------------------
        ;; Theme (24-bit colour via kitty's COLORTERM=truecolor)
        ;; -----------------------------------------------------------
        (setq catppuccin-flavor 'mocha)
        (load-theme 'catppuccin t)

        ;; -----------------------------------------------------------
        ;; Completion
        ;; -----------------------------------------------------------
        (vertico-mode 1)
        (marginalia-mode 1)
        (setq completion-styles '(orderless basic)
              completion-category-defaults nil
              completion-category-overrides '((file (styles partial-completion))))

        (setq corfu-auto t
              corfu-auto-delay 0.2
              corfu-auto-prefix 2
              corfu-cycle t)
        (global-corfu-mode 1)
        (add-hook 'completion-at-point-functions #'cape-file)
        (add-hook 'completion-at-point-functions #'cape-dabbrev)

        ;; These replace standard commands with nicer versions on the same
        ;; keys. C-s stays the standard incremental search, as in C-h t.
        (keymap-global-set "M-s l" #'consult-line) ; search lines, with a list
        (keymap-global-set "C-x b" #'consult-buffer) ; also lists recent files
        (keymap-global-set "M-y" #'consult-yank-pop)
        (keymap-global-set "M-g g" #'consult-goto-line)
        (keymap-global-set "M-g i" #'consult-imenu)
        (keymap-global-set "M-g f" #'consult-flymake)
        (keymap-global-set "M-s r" #'consult-ripgrep)
        (keymap-global-set "M-s f" #'consult-find)
        ;; Terminals have no way to send C-. (the usual binding), hence C-c e.
        (keymap-global-set "C-c e" #'embark-act)
        (keymap-global-set "C-h B" #'embark-bindings)
        (with-eval-after-load 'embark
          (require 'embark-consult))

        ;; -----------------------------------------------------------
        ;; Git (lazygit / fugitive / gitsigns equivalents)
        ;; -----------------------------------------------------------
        (keymap-global-set "C-x g" #'magit-status)
        (global-diff-hl-mode 1)
        (diff-hl-flydiff-mode 1)
        (add-hook 'magit-pre-refresh-hook #'diff-hl-magit-pre-refresh)
        (add-hook 'magit-post-refresh-hook #'diff-hl-magit-post-refresh)

        ;; -----------------------------------------------------------
        ;; Tree-sitter major modes
        ;; -----------------------------------------------------------
        (autoload 'markdown-ts-mode "markdown-ts-mode" nil t)
        (setopt treesit-enabled-modes
                '(bash-ts-mode css-ts-mode dockerfile-ts-mode go-ts-mode
                  go-mod-ts-mode go-work-ts-mode java-ts-mode json-ts-mode
                  lua-ts-mode python-ts-mode ruby-ts-mode rust-ts-mode
                  toml-ts-mode yaml-ts-mode))
        (add-to-list 'major-mode-remap-alist '(mhtml-mode . html-ts-mode))
        (add-to-list 'major-mode-remap-alist '(gdscript-mode . gdscript-ts-mode))
        (dolist (entry '(("\\.nix\\'" . nix-ts-mode)
                         ("\\.go\\'" . go-ts-mode)
                         ("/go\\.mod\\'" . go-mod-ts-mode)
                         ("/go\\.work\\'" . go-work-ts-mode)
                         ("\\.rs\\'" . rust-ts-mode)
                         ("\\.ya?ml\\'" . yaml-ts-mode)
                         ("\\.lua\\'" . lua-ts-mode)
                         ("\\.toml\\'" . toml-ts-mode)
                         ("\\(?:Docker\\|Container\\)file\\(?:\\..*\\)?\\'" . dockerfile-ts-mode)
                         ("\\.md\\'" . markdown-ts-mode)))
          (add-to-list 'auto-mode-alist entry))

        ;; -----------------------------------------------------------
        ;; LSP (eglot, built in)
        ;; -----------------------------------------------------------
        (setq eglot-autoshutdown t
              eglot-events-buffer-config '(:size 0 :format full))

        (with-eval-after-load 'eglot
          (dolist (server
                   '(((nix-ts-mode nix-mode) . ("nixd"))
                     ((python-ts-mode python-mode) . ("basedpyright-langserver" "--stdio"))
                     ((ruby-ts-mode ruby-mode) . ("solargraph" "stdio"))
                     ((html-ts-mode mhtml-mode) . ("vscode-html-language-server" "--stdio"))
                     ((css-ts-mode css-mode) . ("vscode-css-language-server" "--stdio"))
                     ((json-ts-mode js-json-mode)
                      . ("vscode-json-language-server" "--stdio"
                         :initializationOptions (:handledSchemaProtocols ["file"])))
                     ((markdown-ts-mode) . ("marksman" "server"))
                     ((yaml-ts-mode yaml-mode)
                      . (emacs-yaml-server "yaml-language-server" "--stdio"))))
            (add-to-list 'eglot-server-programs server))
          ;; Showing diagnostics from a running server runs no file code.
          ;; Same as upstream Emacs commit 135e6f63, which nixpkgs' 31.1
          ;; Flymake trust patch (abc802ee) leaves out; without it Flymake
          ;; drops eglot diagnostics outside `trusted-content'.
          (put 'eglot-flymake-backend 'flymake-always-safe t)
          (with-no-warnings ; predicate defclass generates, defined at runtime
            (defclass emacs-yaml-server (eglot-lsp-server) ()
              :documentation "yaml-language-server without remote schemas."))
          (add-hook 'eglot-connect-hook #'emacs--yaml-no-remote-schemas))

        ;; YAML files can name http(s) schemas (`$schema', modelines), which
        ;; yaml-language-server would download. After this notification it
        ;; asks the client (eglot) for them instead, which refuses, so no
        ;; request leaves the machine. Local `file' schemas still work.
        (declare-function jsonrpc-notify "jsonrpc")
        (declare-function eieio-object-class "eieio")
        (defun emacs--yaml-no-remote-schemas (server)
          "Make yaml-language-server SERVER not download http(s) schemas."
          (when (eq (eieio-object-class server) 'emacs-yaml-server)
            (jsonrpc-notify server :yaml/registerContentRequest nil)))

        (setq-default eglot-workspace-configuration
                      (json-parse-string ${lspSettingsElisp}
                                         :object-type 'plist
                                         :array-type 'array
                                         :false-object :json-false
                                         :null-object nil))
        ${lib.optionalString autoStartLsp ''
          (declare-function eglot-ensure "eglot")
          (defun emacs--eglot-ensure-if-trusted ()
            "Start eglot for this buffer if its file is in `trusted-content'."
            (if (trusted-content-p)
                (eglot-ensure)
              (message "LSP not started: %s is outside `trusted-content' (M-x eglot to start it)"
                       (buffer-name))))
          (dolist (mode '(${lib.concatStringsSep " " lspModes}))
            (add-hook (intern (concat (symbol-name mode) "-hook"))
                      #'emacs--eglot-ensure-if-trusted))
        ''}
        ;; -----------------------------------------------------------
        ;; Formatting on save (apheleia, like conform-nvim)
        ;; -----------------------------------------------------------
        (defvar apheleia-formatters)
        (with-eval-after-load 'apheleia
          ;; nixfmt >= 1.0 wants `-' for stdin
          (setf (alist-get 'nixfmt apheleia-formatters) '("nixfmt" "-"))
          (dolist (entry '((nix-ts-mode . nixfmt)
                           (go-ts-mode . gofumpt)
                           (bash-ts-mode . shfmt)
                           (sh-mode . shfmt)
                           (python-ts-mode . black)
                           (lua-ts-mode . stylua)))
            (setf (alist-get (car entry) apheleia-mode-alist) (cdr entry))))
        (dolist (hook '(nix-ts-mode-hook go-ts-mode-hook bash-ts-mode-hook sh-mode-hook
                        python-ts-mode-hook lua-ts-mode-hook))
          (add-hook hook #'apheleia-mode))

        ;; Rust: format through rust-analyzer, which passes the crate's
        ;; edition to rustfmt (rustfmt on stdin would assume 2015). Only runs
        ;; when a server is connected, so saving never fails because of it.
        (declare-function eglot-managed-p "eglot")
        (declare-function eglot-server-capable "eglot")
        (declare-function eglot-format-buffer "eglot")
        (defun emacs--lsp-format ()
          "Format the buffer with the language server, if one is connected."
          (when (and (fboundp 'eglot-managed-p)
                     (eglot-managed-p)
                     (eglot-server-capable :documentFormattingProvider))
            (eglot-format-buffer)))
        (add-hook 'rust-ts-mode-hook
                  (lambda () (add-hook 'before-save-hook #'emacs--lsp-format nil t)))

        ;; -----------------------------------------------------------
        ;; Terminal (nvf <leader>tt / <leader>tv)
        ;; -----------------------------------------------------------
        (defun emacs--term (side size)
          "Open a terminal running $SHELL in a SIZE line/column window on SIDE."
          (let ((window (split-window nil (- size) side)))
            (select-window window)
            (ansi-term (or (getenv "SHELL") shell-file-name))))
        (keymap-global-set "C-c t t" (lambda () (interactive) (emacs--term 'below 15)))
        (keymap-global-set "C-c t v" (lambda () (interactive) (emacs--term 'right 60)))

        ;; -----------------------------------------------------------
        ;; Cheat sheet: shown when Emacs starts without a file, C-c h
        ;; -----------------------------------------------------------
        (defconst emacs--cheatsheet
          '(("Survival"
             ("C-g" "cancel whatever is going on (press it whenever stuck)")
             ("C-x C-c" "quit Emacs (asks about unsaved files)")
             ("C-x C-f" "open a file (also creates new ones)")
             ("C-x C-s" "save")
             ("C-x b" "switch buffer: open files and recent files")
             ("C-x k" "close a buffer")
             ("C-/" "undo        C-M-_  redo")
             ("C-z" "hides Emacs in the shell: type fg to get it back"))
            ("Moving"
             ("C-f  C-b" "forward / back one character")
             ("M-f  M-b" "forward / back one word")
             ("C-n  C-p" "next / previous line")
             ("C-a  C-e" "start / end of line")
             ("M-<  M->" "start / end of the file")
             ("C-v  M-v" "page down / up       C-l  centre the screen")
             ("M-g g" "go to line number"))
            ("Editing"
             ("C-SPC" "start selecting (then move), C-g stops")
             ("C-w  M-w" "cut / copy (also to the system clipboard)")
             ("C-y" "paste          M-y  pick from older copies")
             ("C-k" "cut to end of line")
             ("M-d" "cut next word")
             ("M-;" "comment / uncomment"))
            ("Searching"
             ("C-s  C-r" "search forward / back (C-s again: next match)")
             ("M-%" "search and replace (y / n for each match)")
             ("M-s l" "search lines in this file, as a list")
             ("M-s r" "search the whole project (ripgrep)")
             ("C-x p f" "open a file in this project"))
            ("Windows"
             ("C-x 2  C-x 3" "split below / right")
             ("C-x o" "next window (then just o, o, ...)")
             ("C-x 1" "only this window      C-x 0  close this window"))
            ("Code"
             ("M-.  M-," "go to definition / come back")
             ("M-?" "find all uses")
             ("M-g f" "list errors and warnings")
             ("M-x eglot-rename" "rename a symbol everywhere")
             ("C-c e" "actions for the thing at the cursor (embark)")
             ("C-c t t" "terminal below      C-c t v  terminal on the right"))
            ("Git"
             ("C-x g" "magit: s stage, c c commit, P p push, ? all keys"))
            ("Learning (start here)"
             ("C-h t" "the built-in tutorial: about 30 minutes, do it first")
             ("C-h k" "press a key: shows what it does")
             ("C-h f  C-h v" "explain a command / a setting")
             ("C-h m" "keys of the current mode")
             ("C-h l" "the last keys you pressed")
             ("C-h C-q" "Emacs' own quick reference")
             ("M-x" "run any command by name, shows its key if it has one")
             ("C-c h" "this page")))
          "Sections of (TITLE (KEYS DESCRIPTION)...) for the cheat sheet.")

        (defun emacs-cheatsheet ()
          "Show the cheat sheet buffer and return it."
          (interactive)
          (let ((buffer (get-buffer-create "*Start here*")))
            (with-current-buffer buffer
              (let ((inhibit-read-only t))
                (erase-buffer)
                (insert (propertize "Emacs cheat sheet" 'face 'bold)
                        "      q closes it, C-c h brings it back\n\n"
                        "C-x  means: hold Ctrl, press x.    M-x  means: hold Alt, press x.\n"
                        "C-x C-f  means: C-x, then C-f.     C-x b  means: C-x, let go, b.\n\n")
                (dolist (section emacs--cheatsheet)
                  (insert (propertize (car section) 'face 'bold) "\n")
                  (dolist (row (cdr section))
                    (insert "  " (propertize (car row) 'face 'help-key-binding)
                            (make-string (max 1 (- 18 (length (car row)))) ?\s)
                            (cadr row) "\n"))
                  (insert "\n")))
              (special-mode)
              (goto-char (point-min)))
            (when (called-interactively-p 'any)
              (pop-to-buffer buffer))
            buffer))
        (keymap-global-set "C-c h" #'emacs-cheatsheet)
        (setq inhibit-startup-screen t
              initial-buffer-choice #'emacs-cheatsheet)

        ;; -----------------------------------------------------------
        ;; direnv (enable last, so its hook runs before the mode hooks)
        ;; -----------------------------------------------------------
        (envrc-global-mode 1)
      '';
    };
  };
}
