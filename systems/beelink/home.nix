{
  pkgs,
  username,
  ...
}:
{
  imports = [
    ../../home/options.nix
    ../../home/base.nix
  ];

  home.username = username;
  home.homeDirectory = "/home/${username}";
  home.stateVersion = "26.11";
  home.keyboard = {
    layout = "us";
  };

  # with no desktop manager and stylix this must be disabled
  dconf.enable = false;
}
