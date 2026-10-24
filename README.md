# Ovyerus' dotfiles

[NixOS](https://nixos.org), [nix-darwin](https://github.com/LnL7/nix-darwin),
and [home-manager](https://github.com/nix-community/home-manager) configurations
for my various personal machines and servers.

These configurations are not intended to be used verbatim for anyone else's
usage, and instead are provided as real world examples of daily driver Nix
configurations. But there's nothing stopping you if you really want to do that.

NixOS and nix-darwin entrypoints are in [./flake.nix](./flake.nix).

## Default editor

`myconfig.programs.editor.default` selects `"zed"` (the default) or `"vscodium"`
for `EDITOR`, `VISUAL`, Git, GitHub CLI, and jj, including jj's merge editor.
For example, to switch a host back to VSCodium, add this to its `delib.host`:

```nix
myconfig.programs.editor.default = "vscodium";
```

The selected editor's program module must remain enabled. Both editors can stay
installed; this option only changes which one other tools launch.

## License

All data in this repository is available in the public domain via the
[Unlicense](./LICENSE). Refer to https://unlicense.org/ for more info.
