{
  delib,
  pkgs,
  ...
}:
delib.module {
  name = "programs.qwen-image";

  options = delib.singleEnableOption false;

  nixos.ifEnabled = {myconfig, ...}: let
    inherit (myconfig.constants) username;
  in {
    virtualisation.podman.enable = true;
    users.users.${username}.extraGroups = ["render"];
    systemd.tmpfiles.rules = ["d /var/lib/qwen-image 0700 ${username} users -"];
  };

  home.ifEnabled.home.packages = [
    (pkgs.callPackage ../../pkgs/qwen-image.nix {})
  ];
}
