{
  lib,
  appimageTools,
  requireFile,
  stdenvNoCC,
  autoPatchelfHook,
  wrapGAppsHook3,
  makeWrapper,
  coreutils,
  runtimeShell,
  webkitgtk_4_1,
  libsoup_3,
  libgpg-error,
  alsa-lib,
  libglvnd,
  desktop-file-utils,
  xdg-utils,
  ...
}: let
  version = "1.2.0";
  appimage = requireFile {
    name = "statlocker-companion_${version}_amd64.AppImage";
    url = "https://statlocker.gg/";
    hash = "sha256-BrKFzjvSi2NvD3sn6xfvIVPKcOs/SU8glHsdrgzBClA=";
    message = ''
      Download the Linux x86_64 AppImage to ~/Downloads, then seed the required
      file in the Nix store with:
        nix store add-file --name statlocker-companion_${version}_amd64.AppImage ~/Downloads/statlocker-companion_amd64.AppImage
    '';
  };
  extracted = appimageTools.extract {
    pname = "statlocker-companion";
    inherit version;
    src = appimage;
  };
in
  stdenvNoCC.mkDerivation {
    pname = "statlocker-companion";
    inherit version;
    src = extracted;
    nativeBuildInputs = [autoPatchelfHook wrapGAppsHook3 makeWrapper];
    buildInputs = [alsa-lib webkitgtk_4_1 libsoup_3 libgpg-error];
    # libepoxy loads GLES/EGL dynamically; DT_NEEDED alone cannot discover them.
    appendRunpaths = ["${lib.getLib libglvnd}/lib"];
    dontBuild = true;
    dontStrip = true;

    installPhase = ''
      runHook preInstall
      app="$out/usr"
      resources="$app/lib/statlocker-companion/resources"
      pixbuf="$app/lib/gdk-pixbuf-2.0/2.10.0"
      mkdir -p "$out/bin" "$out/share/applications" \
        "$out/share/icons/hicolor/256x256/apps"
      cp -a usr "$out/"
      rm -rf "$resources/gsr" "$resources/gsr.AppImage"
      substituteInPlace "$pixbuf/loaders.cache" \
        --replace-fail "/usr/lib/x86_64-linux-gnu/gdk-pixbuf-2.0/2.10.0/loaders" \
        "$pixbuf/loaders"
      substituteInPlace "$app/lib/gtk-3.0/3.0.0/immodules.cache" \
        --replace-fail "/usr/lib/x86_64-linux-gnu/gtk-3.0" "$app/lib/gtk-3.0"
      install -m644 statlocker-companion.desktop $out/share/applications/
      install -m644 statlocker-companion.png $out/share/icons/hicolor/256x256/apps/
      makeWrapper "$app/bin/statlocker-companion" "$out/bin/statlocker-companion" \
        --set APPDIR $out \
        --set APPIMAGE $out/bin/statlocker-companion \
        --set GTK_DATA_PREFIX $out \
        --set GDK_BACKEND x11 \
        --prefix XDG_DATA_DIRS : "$app/share" \
        --set GSETTINGS_SCHEMA_DIR "$app/share/glib-2.0/schemas" \
        --set GI_TYPELIB_PATH "$app/lib/girepository-1.0" \
        --set GTK_EXE_PREFIX "$app" \
        --set GTK_PATH "$app/lib/gtk-3.0" \
        --set GTK_IM_MODULE_FILE "$app/lib/gtk-3.0/3.0.0/immodules.cache" \
        --set GDK_PIXBUF_MODULE_FILE "$pixbuf/loaders.cache" \
        --set GIO_EXTRA_MODULES "$app/lib/x86_64-linux-gnu/gio/modules" \
        --prefix PATH : ${lib.makeBinPath [desktop-file-utils xdg-utils]} \
        --prefix PATH : $out/libexec/statlocker-companion \
        --run 'export OWD="''${OWD:-$PWD}"; cd ${placeholder "out"}/usr'
      runHook postInstall
    '';
    postFixup = ''
      mkdir -p "$out/libexec/statlocker-companion"
      # Vendor cp -a would leave the recorder cache read-only with store modes.
      cat > "$out/libexec/statlocker-companion/cp" <<'EOF'
      #!${runtimeShell}
      source="${placeholder "out"}/usr/lib/statlocker-companion/resources/gsr"
      destination="''${XDG_DATA_HOME:-$HOME/.local/share}/statlocker-companion/gsr"
      if [ "$#" -eq 3 ] && [ "$1" = -a ] &&
         [ "$2" = "$source" ] && [ "$3" = "$destination" ]; then
        shift
        ${coreutils}/bin/cp -a --no-preserve=ownership -- "$@" || exit "$?"
        exec ${coreutils}/bin/chmod u+w -- "$2" "$2/bin" "$2/shared" "$2/shared/bin"
      fi
      exec ${coreutils}/bin/cp "$@"
      EOF
      chmod 755 "$out/libexec/statlocker-companion/cp"

      gsr=$out/usr/lib/statlocker-companion/resources/gsr
      mkdir -p "$gsr/bin" "$gsr/shared/bin"
      cat > "$gsr/bin/gpu-screen-recorder" <<'EOF'
      #!/bin/sh
      unset LD_LIBRARY_PATH
      exec /run/current-system/sw/bin/gpu-screen-recorder "$@"
      EOF
      chmod 755 "$gsr/bin/gpu-screen-recorder"
      ln -s ../../bin/gpu-screen-recorder "$gsr/shared/bin/gpu-screen-recorder"
      ln -s /run/wrappers/bin/gsr-kms-server "$gsr/bin/gsr-kms-server"
      ln -s /run/wrappers/bin/gsr-kms-server "$gsr/shared/bin/gsr-kms-server"
    '';
    meta = {
      description = "Companion app for recording and reviewing gameplay statistics";
      homepage = "https://statlocker.gg/";
      license = lib.licenses.unfree;
      platforms = ["x86_64-linux"];
      mainProgram = "statlocker-companion";
    };
  }
