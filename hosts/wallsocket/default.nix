{delib, ...}:
delib.host {
  name = "wallsocket";

  myconfig.programs.albedo.enable = true;
  myconfig.programs.qwen-image.enable = true;
  myconfig.programs.statlocker-companion.enable = true;
  myconfig.programs.voxtype.enable = false;
  myconfig.programs.voxtype.engine = "parakeet";

  nixos = {
    # Force packages to be built with AMD ROCM support for better hardware compatibility.
    # Means more stuff needs to be built from scratch, but faster performance for things so worth it.
    nixpkgs.config.rocmSupport = true;
  };
}
