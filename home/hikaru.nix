{ config, ... }:

{
  imports = [ ./dev-shell.nix ];

  home.username = "hikaru";
  home.homeDirectory = "/home/hikaru";
  home.stateVersion = config.home.version.release;
}
