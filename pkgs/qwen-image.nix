{
  lib,
  fetchurl,
  runCommand,
  writeShellApplication,
  python3,
  podman,
  curl,
}: let
  pins = builtins.fromJSON (builtins.readFile ../files/qwen-image/pins.json);
  source = fetchurl {
    name = "ComfyUI-${pins.comfy_revision}.tar.gz";
    url = "https://api.github.com/repos/Comfy-Org/ComfyUI/tarball/${pins.comfy_revision}";
    hash = pins.comfy_archive_hash;
  };
  context = runCommand "qwen-image-context" {} ''
    mkdir -p "$out"
    cp ${source} "$out/ComfyUI.tar.gz"
    cp ${../files/qwen-image/Containerfile} "$out/Containerfile"
    cp ${../files/qwen-image/requirements.lock} "$out/requirements.lock"
    cp ${../files/qwen-image/gpu-check.py} "$out/gpu-check.py"
    cp ${../files/qwen-image/pins.json} "$out/pins.json"
    cp ${../files/qwen-image/workflow.json} "$out/workflow.json"
  '';
in
  writeShellApplication {
    name = "qwen-image";
    runtimeInputs = [podman curl];
    text = ''
      exec ${lib.getExe python3} ${../files/qwen-image/launcher.py} --context ${context} "$@"
    '';
    meta = {
      description = "Manual, isolated ROCm ComfyUI launcher for Qwen Image 2.1";
      platforms = ["x86_64-linux"];
    };
  }
