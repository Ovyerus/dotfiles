{
  delib,
  pkgs,
  ...
}:
delib.module {
  name = "programs.statlocker-companion";

  options = delib.singleEnableOption false;

  nixos.ifEnabled.programs.gpu-screen-recorder.enable = true;

  home.ifEnabled.home.packages = [
    (pkgs.callPackage ../../pkgs/statlocker-companion.nix {})
  ];
}
