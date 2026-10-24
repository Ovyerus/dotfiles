{
  delib,
  pkgs,
  ...
}:
delib.module {
  name = "programs.desktop-apps";

  options = delib.singleEnableOption true;

  home.ifEnabled = {
    home.packages = with pkgs; [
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
      comfyui
      vesktop
      gajim
      glaxnimate
      # godot_4
      # handbrake
      heynote
      klog-time-tracker
      libreoffice
      losslesscut-bin
      lunacy
      lutris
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
      slack
      vlc
      vorta
      vpkedit
      winetricks
      yt-dlp
      yubioath-flutter
    ];
  };
}
