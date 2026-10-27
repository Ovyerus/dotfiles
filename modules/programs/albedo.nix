{
  delib,
  homeConfig,
  inputs,
  lib,
  pkgs,
  ...
}: let
  # albedo = pkgs.callPackage (inputs.albedo + "/default.nix") {
  #   usage-core = inputs.albedo-usage-core;
  #   # The pinned usage-core requires Zig 0.16, not nixpkgs' rolling default.
  #   zig = pkgs.zig_0_16;
  # };
  albedo = inputs.albedo.packages.${pkgs.stdenv.hostPlatform.system}.default;
  daemon = "${albedo.daemon}/bin/albedo-daemon";
  startDaemon = pkgs.writeShellScript "albedo-service" ''
    set -euo pipefail
    umask 077
    ${pkgs.coreutils}/bin/install -d -m 700 "$ALBEDO_HOME"
    # The foreground daemon expects the ephemeral client token normally supplied by the CLI.
    ALBEDO_TOKEN="$(${pkgs.python311}/bin/python3 -c 'import secrets; print(secrets.token_hex(32))')"
    export ALBEDO_TOKEN
    exec ${daemon}
  '';
in
  delib.module {
    name = "programs.albedo";

    options = delib.singleEnableOption false;

    home.ifEnabled =
      {
        home.packages = [albedo];
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        systemd.user.services.albedo = {
          Unit = {
            Description = "Albedo coding agent daemon";
            After = ["graphical-session.target"];
            PartOf = ["graphical-session.target"];
          };
          Service = {
            Type = "simple";
            ExecStart = toString startDaemon;
            WorkingDirectory = homeConfig.home.homeDirectory;
            Environment = [
              "ALBEDO_HOME=${homeConfig.home.homeDirectory}/.albedo"
              "ALBEDO_BUILD=${daemon}"
              "PATH=${homeConfig.home.profileDirectory}/bin:/etc/profiles/per-user/${homeConfig.home.username}/bin:/run/current-system/sw/bin"
            ];
            Restart = "on-failure";
            RestartSec = 5;
            # Let BEAM shut down its children before systemd cleans up any stragglers.
            KillMode = "mixed";
            TimeoutStopSec = 30;
            UMask = "0077";
          };
          Install.WantedBy = ["graphical-session.target"];
        };
      };
  }
