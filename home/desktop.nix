{ config, lib, pkgs, ... }:

let
  loginScan = pkgs.writeShellApplication {
    name = "vulnix-login";
    runtimeInputs = [ pkgs.vulnix pkgs.jq pkgs.coreutils ];
    text = ''
      args=(--system --closure --json)
      if [[ -e "$HOME/.nix-profile" ]]; then
        args+=(--profile "$HOME/.nix-profile")
      fi

      report=$(mktemp "$STATE_DIRECTORY/.report.XXXXXX")
      trap 'rm -f "$report"' EXIT
      scan() {
        local status=0
        vulnix "''${args[@]}" > "$report" || status=$?
        # Exit 2 can mean either findings or a failed scan. Require a valid report.
        [[ $status == 0 || $status == 2 ]] || return "$status"
        jq -er --argjson status "$status" '
          select(type == "array" and ((length > 0) == ($status == 2)))
          | "Vulnix: \([.[].name] | unique | length) package versions, \([.[].affected_by[]] | unique | length) distinct CVE candidates"
        ' "$report"
      }

      if ! scan; then
        echo "Vulnix scan failed; retrying in 30 seconds" >&2
        sleep 30
        scan
      fi
      mv "$report" "$STATE_DIRECTORY/latest.json"
    '';
  };
in
{
  home.pointerCursor = {
    package = pkgs.adwaita-icon-theme;
    name = "Adwaita";
    size = 42;

    x11.enable = true;
    gtk.enable = true;
  };

  home.file = {
    ".config/alacritty/alacritty.toml".source = ./files/alacritty/alacritty.toml;
    ".local/bin/external-monitor-ls" = {
      source = ./files/bin/external-monitor-ls;
      executable = true;
    };
    ".local/bin/external-monitor-use" = {
      source = ./files/bin/external-monitor-use;
      executable = true;
    };
    ".local/bin/external-monitor-off" = {
      source = ./files/bin/external-monitor-off;
      executable = true;
    };
    ".local/bin/keyboard-ls" = {
      source = ./files/bin/keyboard-control.py;
      executable = true;
    };
    ".local/bin/keyboard-disable" = {
      source = ./files/bin/keyboard-control.py;
      executable = true;
    };
    ".local/bin/keyboard-enable" = {
      source = ./files/bin/keyboard-control.py;
      executable = true;
    };
    ".local/bin/i3-window-switcher" = {
      source = ./files/bin/i3-window-switcher;
      executable = true;
    };
    ".config/i3/config".text = ''
set $mod Mod4
set $term alacritty
set $menu dmenu_run

font pango:JetBrainsMono Nerd Font 10

exec --no-startup-id dunst
exec fcitx5 -d

bindsym $mod+Return exec $term
bindsym $mod+d exec $menu
bindsym $mod+Tab exec --no-startup-id ${config.home.homeDirectory}/.local/bin/i3-window-switcher
bindsym F11 fullscreen toggle
bindsym $mod+l exec i3lock -c 000000
bindsym Print exec maim -s | xclip -selection clipboard -t image/png
bindsym Shift+Print exec maim | xclip -selection clipboard -t image/png
bindsym $mod+Shift+q kill
bindsym $mod+Shift+c reload
bindsym $mod+Shift+e exec i3-nagbar -t warning -m 'Exit i3?' -B 'Yes' 'i3-msg exit'

bindsym $mod+r mode "resize"

mode "resize" {
    bindsym h resize shrink width 10 px
    bindsym l resize grow width 10 px
    bindsym k resize shrink height 10 px
    bindsym j resize grow height 10 px

    bindsym Return mode "default"
    bindsym Escape mode "default"
}

bindsym $mod+1 workspace number 1
bindsym $mod+2 workspace number 2
bindsym $mod+3 workspace number 3
bindsym $mod+4 workspace number 4
bindsym $mod+5 workspace number 5
bindsym $mod+6 workspace number 6
bindsym $mod+7 workspace number 7
bindsym $mod+8 workspace number 8
bindsym $mod+9 workspace number 9
bindsym $mod+0 workspace number 10
bindsym $mod+Shift+1 move container to workspace number 1
bindsym $mod+Shift+2 move container to workspace number 2
bindsym $mod+Shift+3 move container to workspace number 3
bindsym $mod+Shift+4 move container to workspace number 4
bindsym $mod+Shift+5 move container to workspace number 5
bindsym $mod+Shift+6 move container to workspace number 6
bindsym $mod+Shift+7 move container to workspace number 7
bindsym $mod+Shift+8 move container to workspace number 8
bindsym $mod+Shift+9 move container to workspace number 9
bindsym $mod+Shift+0 move container to workspace number 10

floating_modifier $mod

bar {
    status_command i3status
}
'';
  };

  home.packages = [
    pkgs.firefox
    pkgs.brave
    pkgs.google-chrome
    pkgs.blender
    pkgs.obsidian
    pkgs.chatgpt
    pkgs.slack
    pkgs.spotify
    pkgs.alacritty
    pkgs.dmenu
    pkgs.dunst
    pkgs.i3status
    pkgs.i3lock
    pkgs.maim
    pkgs.slop
    pkgs.xclip
    pkgs.xorg.xrandr
    pkgs.xorg.xinput
    pkgs.python3
  ];

  systemd.user.services.vulnix = {
    Unit = {
      Description = "Scan the running NixOS system and user profile for known vulnerabilities";
      After = [ "graphical-session.target" ];
      PartOf = [ "graphical-session.target" ];
    };
    Install.WantedBy = [ "graphical-session.target" ];
    Service = {
      Type = "oneshot";
      ExecStart = lib.getExe loginScan;
      StateDirectory = "vulnix";
      StateDirectoryMode = "0700";
      Nice = 10;
    };
  };

  programs.fish = {
    loginShellInit = ''
      if status --is-login; and test -z "$DISPLAY"; and test "$XDG_VTNR" = 1
          set -gx XDG_CURRENT_DESKTOP i3
          set -gx XDG_SESSION_TYPE x11
          set -gx GTK_IM_MODULE fcitx
          set -gx QT_IM_MODULE fcitx
          set -gx XMODIFIERS @im=fcitx

          # Fcitx saves its profile on exit. Retire the Mozc override before
          # starting X so Fcitx reads the new /etc/xdg/fcitx5/profile instead.
          set -l fcitxProfile "${config.xdg.configHome}/fcitx5/profile"
          if test -f "$fcitxProfile"; and grep -qx 'DefaultIM=mozc' "$fcitxProfile"
              mv -n "$fcitxProfile" "$fcitxProfile.mozc"
          end

          exec startx
      end
    '';
  };
}
