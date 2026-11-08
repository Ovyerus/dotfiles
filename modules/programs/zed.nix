{
  delib,
  pkgs,
  ...
}:
delib.module {
  name = "programs.zed";

  options = delib.singleEnableOption true;

  home.ifEnabled = {
    xdg.configFile."zed/themes/solai.json".source = ../../files/zed/solai.json;

    programs.zed-editor = {
      enable = true;
      extraPackages = with pkgs; [
        # npm-backed web servers, Tailwind, ESLint, and Prettier.
        nodejs

        # ElixirLS, mix format, and the Erlang/Ruby extension runtimes.
        beamPackages.elixir
        beamPackages.erlang
        beamPackages.rebar3
        elixir-ls
        erlang-language-platform
        ruby

        # Prefer Nix-built native servers to downloaded Linux binaries.
        docker-language-server
        just-lsp
        taplo
        tinymist

        # Explicitly configured Nix language servers and formatter.
        nil
        nixd
        alejandra
      ];
      extensions = [
        "html"
        "toml"
        "git-firefly"
        "dockerfile"
        "sql"
        "ruby"
        "vue"
        "svelte"
        "elixir"
        "astro"
        "nix"
        "docker-compose"
        "just"
        "nvim-nightfox"
        "discord-presence"
        "typst"
        "wakatime"
        "charmed-icons"
        "erlang"
        "gleam"
        "elixir-snippets"
      ];

      userKeymaps = [
        {
          # Match editor.acceptSuggestionOnEnter = off; Tab still completes.
          context = "Editor && showing_completions";
          bindings.enter = "editor::Newline";
        }
      ];

      mutableUserSettings = true; # temporary
      userSettings = {
        load_direnv = "direct";
        disable_ai = true;
        auto_update = false;
        base_keymap = "VSCode";
        icon_theme = "Base Charmed Icons";
        prettier = {
          allowed = true;
          proseWrap = "always";
        };
        autoscroll_on_clicks = true;
        ui_font_size = 16;
        buffer_font_size = 16.0;
        ui_font_family = ".ZedSans";
        buffer_font_family = "Iosevka Solai";
        buffer_font_fallbacks = ["Menlo" "Monaco" "Courier New" "monospace"];
        terminal = {
          font_size = 14.0;
          font_family = "Iosevka Solai Term";
          font_fallbacks = ["Consolas" "Courier New" "monospace"];
          max_scroll_history_lines = 9999999999;
        };
        sticky_scroll.enabled = true;
        minimap.show = "never";
        cursor_animation.enabled = true;
        use_system_path_prompts = false;
        project_panel = {
          dock = "left";
          indent_size = 16;
          indent_guides.show = "always";
        };
        diagnostics.inline = {
          enabled = true;
          max_severity = "warning";
        };
        diff_view_style = "split";
        minimum_split_diff_width = 0;
        line_ending = "prefer_lf";
        file_types.tailwindcss = ["*.css"];
        colorize_brackets = false;
        show_whitespaces = "none";
        soft_wrap = "none";
        hard_tabs = false;
        tab_size = 2;
        theme = {
          mode = "system";
          light = "Solai Tide Light";
          dark = "Solai Tide Dark";
        };
        format_on_save = "on";

        lsp = {
          elixir-ls.settings = {
            suggestSpecs = false;
            fetchDeps = false;
            mixEnv = "dev";
          };
          vtsls.settings.typescript.updateImportsOnFileMove.enabled = "never";
        };

        languages = {
          Nix = {
            language_servers = ["nil" "nixd"];
            formatter.external = {"command" = "alejandra";};
          };
          Elixir = {
            format_on_save = "on";
            formatter.external = {
              command = "mix";
              arguments = ["format" "--stdin-filename" "{buffer_path}" "-"];
            };
          };
          HEEx = {
            format_on_save = "on";
            formatter.external = {
              command = "mix";
              arguments = ["format" "--stdin-filename" "{buffer_path}" "-"];
            };
            language_servers = ["elixir-ls" "tailwindcss-language-server"];
          };
        };
      };
    };
  };
}
