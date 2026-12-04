{ lib, pkgs, ... }:
let
  watched = {
    age = "1.4.0";
    age-plugin-yubikey = "0.6.0";
  };

  update-watch = pkgs.writeShellApplication {
    name = "update-watch";
    runtimeInputs = with pkgs; [
      coreutils
      libnotify
      nix
    ];
    text = ''
      state="''${XDG_STATE_HOME:-$HOME/.local/state}/update-watch"
      mkdir -p "$state"
      status=0

      check() {
        local package=$1 wanted=$2 current
        if ! current=$(nix eval --refresh --raw "github:NixOS/nixpkgs/nixos-unstable#$package.version"); then
          status=1
          return
        fi
        echo "$package: $current in nixos-unstable, waiting for $wanted"

        [[ $(printf '%s\n' "$wanted" "$current" | sort -V | head -n1) == "$wanted" ]] || return 0
        [[ ! -e "$state/$package-$wanted" ]] || return 0

        if notify-send --urgency=critical --app-name=update-watch \
          "$package $current is in nixos-unstable" \
          "Run: nix flake update nixpkgs"; then
          touch "$state/$package-$wanted"
        else
          status=1
        fi
      }

      ${lib.concatStrings (
        lib.mapAttrsToList (package: version: ''
          check ${
            lib.escapeShellArgs [
              package
              version
            ]
          }
        '') watched
      )}
      exit "$status"
    '';
  };
in
{
  home.packages = [ update-watch ];

  systemd.user.services.update-watch = {
    Unit.Description = "Notify when watched packages reach nixos-unstable";
    Service = {
      Type = "oneshot";
      ExecStart = lib.getExe update-watch;
    };
  };

  systemd.user.timers.update-watch = {
    Unit.Description = "Check for watched package updates";
    Timer = {
      OnStartupSec = "5m";
      OnUnitActiveSec = "3h";
    };
    Install.WantedBy = [ "timers.target" ];
  };
}
