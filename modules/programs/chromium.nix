{
  delib,
  pkgs,
  ...
}:
delib.module {
  name = "programs.chromium";

  options = delib.singleEnableOption true;

  home.ifEnabled.programs.chromium.enable = true;
}
