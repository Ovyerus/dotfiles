{
  delib,
  homeConfig,
  inputs,
  lib,
  pkgs,
  ...
}: let
  servicePath = lib.makeBinPath (
    [homeConfig.home.profileDirectory]
    ++ lib.optional (homeConfig.nix.package != null) homeConfig.nix.package
    ++ ["/etc/profiles/per-user/${homeConfig.home.username}" "/run/current-system/sw"]
  );
in
  delib.module {
    name = "programs.albedo";

    options = delib.singleEnableOption false;

    home.always.imports = [inputs.albedo.homeModules.default];

    home.ifEnabled =
      {
        programs.albedo.enable = true;
        services.albedo.enable = pkgs.stdenv.hostPlatform.isLinux;
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        systemd.user.services.albedo = {
          Unit = {
            After = ["graphical-session.target"];
            PartOf = ["graphical-session.target"];
          };
          Service = {
            UMask = "0077";
            # Keep system commands available to agents as well as profile packages.
            Environment = lib.mkAfter ["\"PATH=${servicePath}\""];
          };
          Install.WantedBy = lib.mkForce ["graphical-session.target"];
        };
      };
  }
