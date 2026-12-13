{
  delib,
  inputs,
  host,
  lib,
  pkgs,
  ...
}:
delib.module {
  name = "programs.desktop-apps";

  options = delib.singleEnableOption true;

  home.ifEnabled = {
    home.packages = with pkgs;
      [
        alejandra
        # audacity
        blender
        btop # TODO: module & options
        # bruno
        # davinci-resolve
        # (discord.override {
        #   withOpenASAR = true;
        #   withVencord = true;
        # })
        chiri
        # comfyui
        vesktop
        gajim
        glaxnimate
        # godot_4
        # handbrake
        heynote
        herdr-desktop
        klog-time-tracker
        libreoffice
        losslesscut-bin
        lunacy
        # GTK2 is a deprecated legacy-game runtime, not Lutris's GTK3 UI.
        (lutris.override {
          buildFHSEnv = args:
            pkgs.buildFHSEnv (args
              // {
                multiPkgs = packages:
                  builtins.filter (package: package != null)
                  (args.multiPkgs (packages // {gtk2 = null;}));
              });
        })
        # mixxx
        # material-maker
        oversteer
        p7zip
        # picard
        pinta
        piper
        podman-tui
        # plasticity
        (prismlauncher.override {
          additionalLibs = [libvlc];
          jdks = [
            temurin-bin-25
            temurin-bin-21
            temurin-bin-17
            temurin-bin-8
          ];
        })
        protonup-qt
        qbittorrent
        qimgv
        remmina
        slack
        spotifast
        vlc
        vorta
        vpkedit
        winetricks
        yt-dlp
        yubioath-flutter
        zotero
      ]
      ++ lib.optionals (host.name == "wallsocket") [
        (pkgs.symlinkJoin {
          name = "rustdesk-with-xdo";
          paths = [pkgs.rustdesk];
          nativeBuildInputs = [pkgs.makeWrapper];
          postBuild = ''
            wrapProgram $out/bin/rustdesk \
              --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [pkgs.xdotool]}
          '';
        })
      ]
      ++ lib.optionals (pkgs.stdenv.hostPlatform.system == "x86_64-linux") [
        inputs.grimoire.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];
  };
}
