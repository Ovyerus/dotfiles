{
  delib,
  pkgs,
  ...
}:
delib.module {
  name = "programs.lutris";

  options = delib.singleEnableOption false;

  home.ifEnabled.programs.lutris = {
    enable = true;
  };
}
