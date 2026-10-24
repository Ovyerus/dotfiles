{
  delib,
  homeConfig,
  lib,
  ...
}:
delib.module {
  name = "programs.editor";

  options.programs.editor.default = delib.enumOption ["zed" "vscodium"] "zed";

  home.always = {cfg, ...}: let
    selected =
      if cfg.default == "zed"
      then homeConfig.programs.zed-editor
      else homeConfig.programs.vscodium;
    executable =
      if selected.package == null
      then ""
      # Resolve through the profile so Home Manager's extraPackages wrapper runs.
      else selected.package.meta.mainProgram;
    command = "${executable} --wait";
  in {
    assertions = [
      {
        assertion = selected.enable && selected.package != null;
        message = "programs.editor.default requires the selected editor to be enabled with a non-null package.";
      }
    ];

    home.sessionVariables = {
      EDITOR = command;
      VISUAL = command;
    };

    programs.git.settings.core.editor = command;
    programs.gh.settings.editor = command;
    programs.jujutsu.settings = {
      ui = {
        editor = command;
        merge-editor = lib.mkForce cfg.default;
      };
      merge-tools.zed = lib.mkIf (cfg.default == "zed") {
        program = executable;
        # Zed resolves Git-style conflict markers in-place, not via --merge.
        merge-args = ["--wait" "$output"];
        merge-tool-edits-conflict-markers = true;
        conflict-marker-style = "git";
      };
    };
  };
}
