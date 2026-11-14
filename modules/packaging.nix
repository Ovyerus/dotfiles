{
  delib,
  pkgs,
  ...
}:
delib.module {
  name = "packaging";

  nixos.always = {
    services.flatpak.enable = true;

    programs.appimage = let
      xdotool3 = pkgs.xdotool.overrideAttrs (_: {
        version = "3.20211022.1";
        src = pkgs.fetchurl {
          url = "https://github.com/jordansissel/xdotool/archive/v3.20211022.1/xdotool-3.20211022.1.tar.gz";
          hash = "sha256-grFalEpegv7hXg9hFr2fZCvD0LtpifwMpa2d/jXeCEc=";
        };
      });
    in {
      enable = true;
      binfmt = true;
      package = pkgs.appimage-run.override {
        extraPkgs = _: [
          xdotool3
          pkgs.webkitgtk_4_1
          pkgs.libsoup_3
          pkgs.libgpg-error
        ];
      };
    };
  };
}
