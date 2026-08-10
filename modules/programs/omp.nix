{
  delib,
  inputs,
  pkgs,
  ...
}:
delib.module {
  name = "programs.omp";

  home.always = {
    # imports = [inputs.omp-nix.homeManagerModules.omp];

    # oh-my-pi.enable = true;
    home.packages = [inputs.omp-nix.packages.${pkgs.stdenv.hostPlatform.system}.omp];
  };
}
