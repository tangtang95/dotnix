# Base Home Manager module shared by all hosts.
#
# Keep this file focused on CLI tooling and shell ergonomics. Desktop/session
# modules (sway, waybar, browsers, GUI apps, ...) belong in ./home.nix.
{
  pkgs,
  ...
}: {
  imports = [
    ./programs/git.nix
  ];

  home.packages = with pkgs; [
    # search & system inspection
    ripgrep
    fd
    bottom
    dust
    fastfetch

    # file/stream processors
    jq
    yq
    zip
    unzip

  ];

  programs = {
    fish = {
      enable = true;
      interactiveShellInit = ''
        set fish_greeting # Disable greeting
      '';
    };
    starship = {
      enable = true;
      enableFishIntegration = true;
    };
    fzf = {
      enable = true;
      enableFishIntegration = true;
    };
    zoxide.enable = true;
    bat.enable = true;
    eza = {
      enable = true;
      icons = "auto";
    };
    delta = {
      enable = true;
      enableGitIntegration = true;
    };
    yazi = {
      enable = true;
      enableFishIntegration = true;
      shellWrapperName = "y";
    };
    lazygit.enable = true;
  };

}
