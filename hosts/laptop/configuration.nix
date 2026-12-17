{ config, profiles, pkgs, ... }:

let
  # Keep the current system and one rollback target.
  keepGenerations = 2;
in
{
  imports = [
    ./hardware-configuration.nix
    profiles.dev-shell
    profiles.desktop
    profiles.nvidia
  ];

  environment.systemPackages = [ pkgs.go-grip ];

  networking.networkmanager.enable = true;

  services.cloudflare-warp.enable = true;

  services.libinput.touchpad = {
    tapping = true;
    naturalScrolling = true;
  };

  services.power-profiles-daemon.enable = false;

  services.logind.settings.Login = {
    HandleLidSwitchDocked = "ignore";
    HandleLidSwitchExternalPower = "ignore";
  };

  services.tlp = {
    enable = true;
    settings = {
      START_CHARGE_THRESH_BAT0 = 40;
      STOP_CHARGE_THRESH_BAT0 = 80;
      CPU_SCALING_GOVERNOR_ON_AC = "performance";
    };
  };

  boot.kernel.sysctl = {
    "kernel.perf_event_paranoid" = -1;
    "kernel.kptr_restrict" = 0;
  };

  hardware.nvidia = {
    prime = {
      offload = {
        enable = true;
        enableOffloadCmd = true;
      };

      intelBusId = "PCI:0@0:2:0";
      nvidiaBusId = "PCI:1@0:0:0";
    };
  };

  nix.settings.auto-optimise-store = true;
  nix.gc = {
    automatic = true;
    dates = "daily";
  };

  # Prune only the NixOS profile before the standard garbage collector runs.
  systemd.services.nix-gc.preStart = ''
    ${config.nix.package}/bin/nix-env --profile /nix/var/nix/profiles/system --delete-generations +${toString keepGenerations}
  '';

  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = keepGenerations;
  };
  boot.loader.efi.canTouchEfiVariables = true;

  home-manager.users.hikaru._module.args.configurationName = "laptop";

  system.stateVersion = config.system.nixos.release;
}
