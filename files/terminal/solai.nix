let
  # Reuse Solai's terminal colors from the existing theme asset, not a second palette.
  themes = (builtins.fromJSON (builtins.readFile ../zed/solai.json)).themes;
  names = ["black" "red" "green" "yellow" "blue" "magenta" "cyan" "white"];
  scheme = name: let
    style = (builtins.head (builtins.filter (theme: theme.name == name) themes)).style;
    player = builtins.head style.players;
  in {
    background = style."terminal.background";
    foreground = style."terminal.foreground";
    cursor_bg = player.cursor;
    cursor_border = player.cursor;
    cursor_fg = style."terminal.background";
    selection_bg = player.selection;
    selection_fg = style."terminal.foreground";
    ansi = map (color: style."terminal.ansi.${color}") names;
    brights = map (color: style."terminal.ansi.bright_${color}") names;
  };
in {
  dark = scheme "Solai Tide Dark";
  light = scheme "Solai Tide Light";
}
