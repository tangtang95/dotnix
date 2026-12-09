{
  pkgs,
  config,
  lib,
  username,
  installGui ? true,
  ...
}: {
  imports =
    [
      ./options.nix
      ./programs/git.nix
    ]
    ++ (
      if installGui
      then [
        ./programs/sway.nix
        ./programs/waybar.nix
        ./programs/common-gui.nix
        ./programs/rclone.nix # TODO: move it to default imports when ready
      ]
      else []
    );

  home.username = username;
  home.homeDirectory = "/home/${username}";
  home.stateVersion = "25.05";
  home.keyboard = {
    layout = "us";
  };
  home.packages = with pkgs; [
    # new coreutils
    ripgrep
    ripgrep-all
    fd
    bottom
    dust
    tailspin

    # web tools
    wget
    termscp
    bandwhich

    # file processors
    jq
    jqp
    yq
    zip
    unzip
    hexyl

    # text editors
    vim
    delta

    # languages
    (rust-bin.stable.latest.default.override {
      extensions = ["rust-analyzer" "rust-src" "llvm-tools"];
      targets = ["i686-pc-windows-msvc"];
    })
    zigpkgs."0.16.0"
    (python3.withPackages (ps: with ps; [pip]))
    uv
    (lua51Packages.lua.withPackages (ps: with ps; [jsregexp luarocks]))
    gnumake
    nodejs
    go
    typst
    gcc

    # language tools
    tree-sitter

    # debuggers
    lldb

    # benchmarking tools
    samply
    hyperfine

    # others
    presenterm
    python313Packages.weasyprint # for presenterm export pdf
    just
    fastfetch # fetch OS info
    onefetch # fetch git info
    tokei
    tealdeer
    wl-clipboard
    xdg-utils
    watchexec
    nerd-fonts.jetbrains-mono
    noto-fonts-cjk-sans
    noto-fonts-cjk-serif
    wine

    # my packages
    myPackages.iroga
  ];
  home.sessionVariables = {
    BROWSER = config.default.browser;
    TERMINAL = config.default.terminal;
    EDITOR = "nvim";
    NVIM_USE_NIXOS_MODULE = "true";

    # Python environment
    UV_PYTHON_DOWNLOADS = "never";
  };

  home.pointerCursor = {
    enable = true;
    name = "phinger-cursors-light";
    package = pkgs.phinger-cursors;
    size = 32;
    gtk.enable = true;
    sway.enable = true;
  };

  # zellij static config file (because limitation in nix to kdl converter)
  xdg.configFile."zellij/config.kdl".source = ../config/zellij.kdl;

  # HACK: fix kde theme https://github.com/nix-community/stylix/issues/2183
  xdg.configFile."kdeglobals".text =
    ''
      [UiSettings]
      ColorScheme=*
    '';

  # enable user fonts
  fonts.fontconfig = {
    enable = true;
  };

  programs = {
    home-manager.enable = true;
    fish = {
      enable = true;
      interactiveShellInit = ''
        set fish_greeting # Disable greeting
      '';
      shellAliases = {
        pbcopy = "wl-copy";
        pbpaste = "wl-paste";
      };
    };
    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
    eza = {
      enable = true;
      icons = "auto";
    };
    bat.enable = true;
    zoxide = {
      enable = true;
    };
    starship = {
      enable = true;
      enableFishIntegration = true;
    };
    fzf = {
      enable = true;
      enableFishIntegration = true;
    };
    delta = {
      enable = true;
      enableGitIntegration = true;
    };
    zellij = {
      enable = true;
      enableFishIntegration = true;
    };
    yazi = {
      enable = true;
      enableFishIntegration = true;
      shellWrapperName = "y";
    };
    lazygit.enable = true;
    btop.enable = true;
    neovim = {
      enable = true;
      defaultEditor = true;
      vimAlias = true;
      withRuby = true;
      withPython3 = true;
      extraPackages = with pkgs; [
        # lsp only for nixos
        nixd
        gopls
        unstable.zls
        lua-language-server
        marksman

        # formatters only for nixos
        alejandra

        # dap (debugger tool)
        vscode-extensions.vadimcn.vscode-lldb
      ];
      initLua = lib.mkForce "";
    };
    # ai
    opencode = {
      enable = true;
      package = pkgs.unstable.opencode;
      tui = lib.mkForce {}; # tui settings is deprecated
      cli = {
        autoupdate = false;
        theme = {
          name = "stylix";
        };

        # Friendly alias for the pulled HF model
        model = "ollama/qwen3.8-27b-q3";

        providers.ollama.models = {
          "qwen3.8-27b-q3" = {
            modelID = "hf.co/unsloth/Qwen3.8-27B-GGUF:UD-Q3_K_XL";
            name = "Qwen3.8 27B Q3 (local)";
            capabilities = {
              tools = true;
              input = ["text"];
              output = ["text"];
            };
            limit = {
              context = 32768;
              input = 24576;
              output = 8192;
            };
          };
        };
      };
    };
  };
}
