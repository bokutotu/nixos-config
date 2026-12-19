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

  # Both the daily timer and the cleanup alias start nix-gc.service. Inspect
  # projects as their owner, without evaluating their flakes or sourcing .envrc.
  systemd.services.prune-devenv-roots = {
    description = "Release obsolete standalone devenv roots before Nix GC";
    wantedBy = [ "nix-gc.service" ];
    before = [ "nix-gc.service" ];
    path = [ config.nix.package ];
    serviceConfig = {
      Type = "oneshot";
      User = "hikaru";
    };
    scriptArgs = "--apply";
    script = ''
      set -euo pipefail
      find -P "$HOME" -xdev -ignore_readdir_race -type d -name .devenv -prune -print0 |
      while IFS= read -r -d "" dir; do
        [[ -d "$dir/gc" && ! -L "$dir/gc" ]] || continue
        project=''${dir%/.devenv}
        [[ -f "$project/flake.nix" && -f "$project/.envrc" && ! -L "$project/.direnv" ]] || continue
        for marker in "$project"/devenv.{nix,yaml,lock,local.nix,local.yaml}; do
          if [[ -e "$marker" || -L "$marker" ]]; then continue 2; fi
        done
        grep -Eq '^[[:space:]]*use[[:space:]]+flake([[:space:]]|$)' "$project/.envrc" || continue

        # The current devenv profile must be reachable from nix-direnv. Keep
        # the union of all shell closures; skip the project on lookup failure.
        profile=$(readlink -- "$dir/profile") || continue
        [[ "$profile" == /nix/store/*-devenv-profile ]] || continue
        shells=()
        for link in "$project"/.direnv/flake-profile-*; do
          if [[ -L "$link" ]]; then shells+=("$link"); fi
        done
        (( ''${#shells[@]} )) || continue
        live=$(nix-store --query --requisites "''${shells[@]}") || continue
        grep -Fxq -- "$profile" <<< "$live" || continue

        for link in "$dir/gc"/*; do
          target=$(readlink -- "$link") || continue
          [[ "$target" =~ ^/nix/store/[a-z0-9]{32}-[^/]+$ ]] || continue
          if grep -Fxq -- "$target" <<< "$live"; then continue; fi
          printf 'Obsolete devenv root: %s -> %s\n' "$link" "$target"
          if [[ ''${1-} == --apply ]]; then
            # A concurrent shell refresh may have replaced either link.
            [[ $(readlink -- "$dir/profile") == "$profile" ]] || break
            [[ $(readlink -- "$link") == "$target" ]] || continue
            unlink -- "$link"
          fi
        done
      done
    '';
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
