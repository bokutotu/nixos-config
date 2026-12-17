{ pkgs, ... }:

{
  nixpkgs.config.allowUnfree = true;

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    substituters = [
      "https://cache.nixos.org"
      "https://cache.iog.io"
      "https://cache.zw3rk.com"
    ];
    trusted-public-keys = [
      "cache.iog.io:WRJe6Seo/cztEAe2f1vTQw26eX+7A37tnps9jdUsgJA="
      "loony-tools:pr9m4BkM/5/eSTZlkQyRt57Jz7OMBxNSUiMC4FkcNfk="
    ];
  };

  programs.fish.enable = true;
  programs.nix-ld.enable = true;

  virtualisation.docker.enable = true;

  users.users.hikaru = {
    isNormalUser = true;
    shell = pkgs.fish;
    extraGroups = ["wheel" "networkmanager" "video" "audio" "docker" ];
  };

  time.timeZone = "Asia/Tokyo";

  environment.systemPackages = [ pkgs.docker ];

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "hm-backup";
    users.hikaru = import ../home/hikaru.nix;
  };
}
