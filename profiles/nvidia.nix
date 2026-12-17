{ config, lib, pkgs, ... }:

{
  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };

  hardware.nvidia = {
    modesetting.enable = lib.mkDefault true;
    open = lib.mkDefault true;
    nvidiaSettings = lib.mkDefault config.services.xserver.enable;
  };

  hardware.nvidia-container-toolkit.enable = true;
  virtualisation.docker = {
    enableNvidia = true;
    daemon.settings.features.cdi = true;
  };

  environment.systemPackages = [ pkgs.cudaPackages.cudatoolkit ];
}
