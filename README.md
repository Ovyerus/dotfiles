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

## Albedo

`myconfig.programs.albedo.enable` is opt-in and enabled only on `wallsocket`.
It installs `albedo` and starts `albedo.service` as the normal user with the
Linux graphical session. It stops at logout; no root service or lingering is
configured. Crashes restart after five seconds.

Albedo keeps its existing state and credentials in `~/.albedo`. The service
creates a fresh local client token at runtime; no credentials are stored in Nix.
Its PATH includes the Home Manager profile and system packages.

The Git source is pinned from `master` on Tangled. It is a non-flake input because
upstream's archive URL shorthand fails under Lix; `default.nix` is upstream's
supported package entrypoint. The separate `albedo-usage-core` archive pin must
stay in sync with Albedo's own `usage-core` input when updating it. That pinned
source is built with Zig 0.16 rather than nixpkgs' rolling default.

After applying the configuration, inspect it with:

```sh
systemctl --user status albedo.service
journalctl --user -u albedo.service
```

If a manually started daemon is already using `~/.albedo`, finish its work and
stop it before starting the service. Do not run two daemons against the same
state directory. While service-managed, use `systemctl --user restart albedo`
rather than accepting a CLI prompt to replace its daemon with another build.

## Kitty

Kitty uses Iosevka Solai Term at 12pt, 8px padding, and 75% opacity (iTerm's 25%
transparency). Its Solai Tide dark/light palettes share the existing Zed colors
through `files/terminal/solai.nix`. Native automatic theme files follow the OS
appearance, using Solai Tide Dark when there is no preference.

The native titlebar stays draggable, with a simple, always-visible tab strip at
the top. The `splits` layout supports explicit right/down splits; pane zoom
switches to `stack`, and splitting again returns to `splits`.

Blur is set to 64 on macOS. On KDE, Kitty requests blur but KWin's **Blur** desktop
effect controls its strength globally. No compositor-wide settings are changed.

| Action | macOS | Linux |
| --- | --- | --- |
| New tab / window | Cmd+T / Cmd+N | Ctrl+Shift+T / Ctrl+Shift+N |
| Close pane | Cmd+W | Ctrl+Shift+W |
| Split right / down | Cmd+D / Cmd+Shift+D | Ctrl+Shift+D / Ctrl+Shift+E |
| Focus pane | Cmd+Option+arrow | Ctrl+Shift+arrow |
| Zoom pane | Cmd+Shift+Enter | Ctrl+Shift+Enter |
| Search / clear scrollback | Cmd+F / Cmd+K | Ctrl+Shift+F / Ctrl+Shift+K |
| Next / previous tab | Ctrl+Tab / Ctrl+Shift+Tab | Ctrl+Tab / Ctrl+Shift+Tab |
| Select tab | Cmd+1…9 | Ctrl+Shift+1…9 |

Built-in shortcuts remain enabled. Numbered tab shortcuts select the last tab
when fewer tabs exist. New tabs, windows, and splits inherit the current directory.
Closing a pane running a command asks for confirmation; an idle shell closes
directly. Scrollback search uses the existing `moor` pager, not an iTerm-style
search overlay. Command notifications and scrollback settings are retained.

## License

All data in this repository is available in the public domain via the
[Unlicense](./LICENSE). Refer to https://unlicense.org/ for more info.
