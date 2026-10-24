{
  delib,
  lib,
  pkgs,
  ...
}: let
  solai = import ../../files/terminal/solai.nix;
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  mod =
    if isDarwin
    then "cmd"
    else "ctrl+shift";
  paneMod =
    if isDarwin
    then "cmd+alt"
    else "ctrl+shift";
  theme = colors:
    {
      inherit (colors) background foreground;
      cursor = colors.cursor_bg;
      cursor_text_color = colors.cursor_fg;
      selection_background = colors.selection_bg;
      selection_foreground = colors.selection_fg;
      active_border_color = colors.selection_bg;
      inactive_border_color = colors.background;
      active_tab_background = colors.selection_bg;
      active_tab_foreground = colors.foreground;
      inactive_tab_background = colors.background;
      inactive_tab_foreground = colors.foreground;
      tab_bar_background = colors.background;
      tab_bar_margin_color = colors.background;
    }
    // lib.listToAttrs (lib.imap0 (index: color: lib.nameValuePair "color${toString index}" color) (colors.ansi ++ colors.brights));
  themeText = colors:
    lib.generators.toKeyValue {
      mkKeyValue = key: value: "${key} ${value}";
    } (theme colors);
in
  delib.module {
    name = "programs.kitty";

    options = delib.singleEnableOption true;

    home.ifEnabled = {
      programs.kitty = {
        enable = true;
        font.name = "Iosevka Solai Term";
        font.size = 12;
        shellIntegration.enableFishIntegration = true;
        settings =
          theme solai.dark
          // {
            cursor_shape = "block";
            cursor_shape_unfocused = "hollow";
            scrollback_lines = 10000;
            scrollback_pager = "moor +INPUT_LINE_NUMBER";
            scrollback_pager_history_size = 5;
            window_padding_width = 8;
            # Keep a native, draggable titlebar instead of a borderless window.
            hide_window_decorations = false;
            enabled_layouts = "splits,stack";
            tab_bar_edge = "top";
            tab_bar_min_tabs = 1;
            tab_bar_style = "separator";
            tab_separator = "\" │ \"";
            tab_bar_margin_width = 8;
            active_tab_font_style = "normal";
            inactive_tab_font_style = "normal";
            tab_activity_symbol = "●";
            tab_title_template = "{index} {bell_symbol}{activity_symbol}{title}";
            paste_actions = "quote-urls-at-prompt,confirm-if-large";

            background_opacity = "0.75";
            background_blur = 64;

            notify_on_cmd_finish = "unfocused 10.0 bell";
            macos_option_as_alt = "left";
            wayland_enable_ime = false;
          };
        keybindings =
          {
            "${mod}+t" = "launch --type=tab --cwd=current";
            "${mod}+n" = "launch --type=os-window --cwd=current";
            "${mod}+w" = "close_window_with_confirmation ignore-shell";
            # Explicit split layout also leaves a zoomed (stack) view before splitting.
            "${mod}+d" = "combine : goto_layout splits : launch --location=vsplit --cwd=current";
            "${
              if isDarwin
              then "cmd+shift+d"
              else "ctrl+shift+e"
            }" = "combine : goto_layout splits : launch --location=hsplit --cwd=current";
            "${
              if isDarwin
              then "cmd+shift+enter"
              else "ctrl+shift+enter"
            }" = "toggle_layout stack";
            "${mod}+f" = "search_scrollback";
            "${mod}+k" = "clear_terminal to_cursor active";
            "${paneMod}+left" = "neighboring_window left";
            "${paneMod}+right" = "neighboring_window right";
            "${paneMod}+up" = "neighboring_window top";
            "${paneMod}+down" = "neighboring_window bottom";
            "ctrl+tab" = "next_tab";
            "ctrl+shift+tab" = "previous_tab";
          }
          // lib.listToAttrs (map (index: lib.nameValuePair "${mod}+${toString index}" "goto_tab ${toString index}") (lib.range 1 9));
      };

      # Kitty discovers these filenames itself and switches them with the OS appearance.
      xdg.configFile = {
        "kitty/dark-theme.auto.conf".text = themeText solai.dark;
        "kitty/light-theme.auto.conf".text = themeText solai.light;
        "kitty/no-preference-theme.auto.conf".text = themeText solai.dark;
      };
    };
  }
