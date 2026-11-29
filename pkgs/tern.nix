{
  lib,
  stdenv,
  stdenvNoCC,
  requireFile,
  autoPatchelfHook,
  copyDesktopItems,
  makeDesktopItem,
  libglvnd,
  vulkan-loader,
  wayland,
  libxkbcommon,
  libxcb,
  libpulseaudio,
  pipewire,
  pam,
  webkitgtk_4_1,
  libwpe-fdo,
}:
stdenvNoCC.mkDerivation rec {
  pname = "tern-terminal";
  version = "0.9.37";

  src = requireFile {
    name = "Tern-${version}-linux-x86_64.tar.gz";
    url = "https://build.stencil.so/d/tern/20261127-204942-a0153cb/Tern-${version}-linux-x86_64.tar.gz";
    hash = "sha256-TvZ+XgUCJWuykpl3aDLVPOviaewyrkvSXd9YNrdHuxM=";
    message = ''
      Download the Linux x86_64 archive after signing in to Stencil, then run:
        nix store add-file --name Tern-${version}-linux-x86_64.tar.gz ~/Downloads/Tern-${version}-linux-x86_64.tar.gz
    '';
  };

  nativeBuildInputs = [autoPatchelfHook copyDesktopItems];
  buildInputs = [stdenv.cc.cc.lib];
  # The GUI and embedded browser load these libraries with dlopen.
  runtimeDependencies = map lib.getLib [
    libglvnd
    vulkan-loader
    wayland
    libxkbcommon
    libxcb
    libpulseaudio
    pipewire
    pam
    webkitgtk_4_1
    libwpe-fdo
  ];

  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall
    install -Dm755 tern "$out/bin/tern"
    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/tern" --version | grep -F "tern ${version} ("
    runHook postInstallCheck
  '';

  desktopItems = [
    (makeDesktopItem {
      name = "tern";
      desktopName = "Tern";
      genericName = "Terminal emulator";
      exec = "tern";
      icon = "utilities-terminal";
      terminal = false;
      categories = ["System" "TerminalEmulator"];
    })
  ];

  meta = {
    description = "Tern terminal";
    homepage = "https://stencil.so";
    license = lib.licenses.unfree;
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    mainProgram = "tern";
    platforms = ["x86_64-linux"];
  };
}
