{
  delib,
  homeConfig,
  lib,
  pkgs,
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
    desktopFile =
      if cfg.default == "zed"
      then "dev.zed.Zed.desktop"
      else "codium.desktop";
    textFileTypes = {
      "application/json" = ["json" "jsonc"];
      "application/ld+json" = ["jsonld"];
      "application/toml" = ["toml"];
      "application/xml" = ["xml"];
      "application/yaml" = ["yaml" "yml"];
      "application/x-yaml" = [];
      "application/x-docbook+xml" = [];
      "application/x-wine-extension-ini" = ["ini"];
      "application/x-shellscript" = ["sh" "bash" "zsh"];
      "application/x-zerosize" = [];
      "text/plain" = ["txt" "conf"];
      "text/markdown" = ["md" "markdown"];
      "text/x-cmake" = ["cmake"];
      "text/x-nix" = ["nix"];
      "text/x-toml" = [];
      "text/yaml" = [];
      "text/x-csrc" = ["c"];
      "text/x-chdr" = ["h"];
      "text/x-c++src" = ["cpp" "cc"];
      "text/x-c++hdr" = ["hpp"];
      "text/x-python" = ["py"];
      "text/x-ruby" = ["rb"];
      "text/x-lua" = ["lua"];
      "text/x-rust" = ["rs"];
      "text/x-go" = ["go"];
      "text/x-java" = ["java"];
      "text/javascript" = ["js" "jsx" "mjs" "cjs"];
      "application/javascript" = [];
      "text/typescript" = ["ts" "tsx"];
      "text/css" = ["css" "scss"];
      "text/x-elixir" = ["ex" "exs" "heex"];
      "text/x-erlang" = ["erl" "hrl"];
      "text/x-fish" = ["fish"];
      "text/x-gleam" = ["gleam"];
      "text/x-typst" = ["typ"];
      "text/x-vue" = ["vue"];
      "text/x-svelte" = ["svelte"];
      "text/x-astro" = ["astro"];
      "text/x-makefile" = [];
      "text/x-dockerfile" = [];
    };
    fileAssociations =
      lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
        defaultEditorMimeApps = homeConfig.lib.dag.entryAfter ["linkGeneration"] ''
          # Update only editor types; keep unrelated desktop defaults writable and intact.
          mimeApps=${lib.escapeShellArg "${homeConfig.xdg.configHome}/mimeapps.list"}
          if [[ ( -e "$mimeApps" || -L "$mimeApps" ) && ! -w "$mimeApps" ]]; then
            errorEcho "Cannot update editor defaults: $mimeApps is read-only."
            exit 1
          fi
          run ${pkgs.coreutils}/bin/env XDG_CONFIG_HOME=${lib.escapeShellArg homeConfig.xdg.configHome} \
            ${pkgs.xdg-utils}/bin/xdg-mime default ${desktopFile} ${lib.escapeShellArgs (lib.attrNames textFileTypes)}
        '';
      }
      // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin (let
        appsDirectory =
          if homeConfig.targets.darwin.copyApps.enable
          then "${homeConfig.home.homeDirectory}/${homeConfig.targets.darwin.copyApps.directory}"
          else if homeConfig.targets.darwin.linkApps.enable
          then "${homeConfig.home.homeDirectory}/${homeConfig.targets.darwin.linkApps.directory}"
          else "${selected.package}/Applications";
        appName =
          if cfg.default == "zed"
          then "Zed"
          else "VSCodium";
      in {
        defaultEditorLaunchServices =
          homeConfig.lib.dag.entryAfter
          (["linkGeneration"] ++ lib.optional homeConfig.targets.darwin.copyApps.enable "copyApps") ''
            app=${lib.escapeShellArg "${appsDirectory}/${appName}.app"}
            run /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$app"
            # The bundle may not exist yet during a dry run.
            if [[ ! -v DRY_RUN ]]; then
              bundleId=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Contents/Info.plist")
              for type in public.plain-text public.source-code public.script \
                ${lib.escapeShellArgs (map (ext: ".${ext}") (lib.concatLists (lib.attrValues textFileTypes)))}; do
                run ${pkgs.duti}/bin/duti -s "$bundleId" "$type" all
              done
            fi
          '';
      });
  in {
    assertions = [
      {
        assertion = selected.enable && selected.package != null;
        message = "programs.editor.default requires the selected editor to be enabled with a non-null package.";
      }
    ];

    home.activation = fileAssociations;
    home.sessionVariables = {
      EDITOR = command;
      VISUAL = command;
    };

    programs.zed-editor.defaultEditor = cfg.default == "zed";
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
