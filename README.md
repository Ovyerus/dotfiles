# Ovyerus' dotfiles

[NixOS](https://nixos.org), [nix-darwin](https://github.com/LnL7/nix-darwin),
and [home-manager](https://github.com/nix-community/home-manager) configurations
for my various personal machines and servers.

These configurations are not intended to be used verbatim for anyone else's
usage, and instead are provided as real world examples of daily driver Nix
configurations. But there's nothing stopping you if you really want to do that.

NixOS and nix-darwin entrypoints are in [./flake.nix](./flake.nix).

## Rebuild output

`just switch` (Linux/macOS) and `just boot` (Linux) stream structured Nix logs
through `nix-output-monitor`. Failed rebuilds still fail the recipe. The monitor
is installed through Home Manager and included in the dev shell, so
`nix develop -c just switch` also works before the first activation.

These remain deployment commands: `switch` activates the configuration and
`boot` changes the next-boot generation. Monitoring does not change the target
selection or make either command a validation-only build.

## Darwin Tailscale SSH

`setsuna` and `shimmer` use nix-darwin's CLI-only `tailscaled` service through
`myconfig.tailscale.enable`. The Homebrew GUI and its Fish alias are removed.
Tailscale SSH is supported by this variant, not the macOS GUI variants. Apple's
Remote Login setting is unchanged: this does not enable a separate LAN-facing
OpenSSH server. Any previously enabled Remote Login remains your responsibility.

The CLI variant has no menu-bar UI and cannot use exit nodes on macOS (it can
advertise one). It also lacks the GUI's automatic updates; update through Nix.
See the [variant comparison](https://tailscale.com/docs/concepts/macos-variants)
and [Tailscale SSH documentation](https://tailscale.com/docs/features/tailscale-ssh).

### One-time migration, on each Mac

Do this at the Mac, not over its Tailscale connection. Removing the GUI and
rebooting disconnects the old VPN. No authentication keys are stored in Nix.

1. While the GUI VPN still works, build the new configuration so dependencies
   and remote-builder outputs are cached. On `setsuna`:
   ```sh
   nix build --no-link .#darwinConfigurations.setsuna.system
   nix develop -c nom --help
   ```
   On `shimmer`, use `.#darwinConfigurations.shimmer.system` instead.
2. Disconnect and quit Tailscale. Uninstall the Homebrew GUI:
   ```sh
   brew uninstall --cask tailscale-app
   ```
   If it was installed another way, remove that application instead. Follow any
   macOS prompts to remove its VPN/system extension, empty the Trash if needed,
   and reboot before switching variants. Do not delete Tailscale state manually
   or run a later `--zap` cleanup after the CLI daemon has been authenticated.
3. From a local terminal in this checkout, apply the already-built configuration
   with an explicit host. On `setsuna`:
   ```sh
   sudo darwin-rebuild switch --flake .#setsuna
   ```
   On `shimmer`, use `--flake .#shimmer`. Future switches can use the monitored
   `just switch` recipe when the Mac's short hostname matches its flake host.
   Activation refuses to proceed while `/Applications/Tailscale.app` exists,
   before either launchd or Homebrew cleanup runs. Do not run the GUI alongside
   the CLI daemon. Start a fresh shell to discard the old Fish alias.
4. Authenticate the native daemon and enable its SSH server. On `setsuna`:
   ```sh
   sudo /run/current-system/sw/bin/tailscale up --ssh --hostname=setsuna
   ```
   On `shimmer`, use `--hostname=shimmer`. Follow the sign-in link and approve
   the device in the admin console if required. This may create a new node/IP;
   keep the old console entry until the new one has been verified. For an
   already-authenticated CLI node, use `sudo /run/current-system/sw/bin/tailscale
   set --ssh` instead of resetting its other connection preferences with `up`.
5. In the Tailscale admin console, ensure the tailnet policy permits both network
   access to TCP 22 and SSH access as local user `ovy`. For personally owned,
   untagged devices, these example rules restrict access to the source user's
   own devices and require a periodic identity check:
   ```json
   "grants": [
     {
       "src": ["autogroup:member"],
       "dst": ["autogroup:self"],
       "ip": ["tcp:22"]
     }
   ],
   "ssh": [
     {
       "action": "check",
       "src": ["autogroup:member"],
       "dst": ["autogroup:self"],
       "users": ["ovy"]
     }
   ]
   ```
   Merge appropriate rules into the existing policy; do not replace it wholesale.
   Tagged devices or devices owned by another identity need a suitably scoped
   policy instead. Root SSH access is not granted by this example.
6. On the Mac, check `tailscale status`, `tailscale ip -4`, and the managed
   service with `sudo launchctl print system/com.tailscale.tailscaled`. The daemon
   starts at boot and launchd restarts it if it exits. From `wallsocket`,
   verify access to both hosts:
   ```sh
   tailscale ssh ovy@setsuna
   tailscale ssh ovy@shimmer
   ```
   Use the new Tailscale IP or actual MagicDNS name if the name was deduplicated.
   A headless SSH session does not guarantee access to macOS privacy-protected
   folders; check on-device privacy permissions if needed. Reboot and retest
   before relying on unattended access. Restarting `tailscaled` ends SSH sessions.

To roll back, disable the Darwin daemon in the configuration and apply locally
before reinstalling the GUI. Restore `tailscale-app` to the Homebrew cask list
as well, so future cleanup does not remove it. Do not simply reinstall the GUI
while the managed CLI daemon is still enabled. No VPN migration or remote
activation is performed by editing these files.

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
The Denix adapter imports `inputs.albedo.homeModules.default` and enables its
client and Linux daemon service. Local overrides keep the existing graphical
session start/stop policy, private umask, and access to system commands alongside
the upstream profile/Nix PATH.

The pinned Tangled `main` flake supplies both the package and Home Manager module.
Upstream owns the daemon launch, authentication, restart handling, and shutdown
policy; no custom daemon wrapper or token generator remains. It uses
`KillMode=process` so daemon stops do not kill session kernels, restarts crashes
after three seconds, and avoids retrying a home already owned by another daemon.

Albedo keeps its existing state and credentials in `~/.albedo`. No declarative
settings, skills, or MCP imports are enabled here, so activation does not merge
or replace the existing JSON configuration or credentials.

After applying the configuration, inspect it with:

```sh
systemctl --user status albedo.service
tail -f ~/.albedo/daemon.log
```

Apply service changes through a normal rebuild when ready. Finish active work
before applying, since changing the unit can restart the daemon.
If a standalone daemon already owns `~/.albedo`, stop it when ready before the
service takes over; do not run two daemons against the same state directory.

## Statlocker Companion

`myconfig.programs.statlocker-companion.enable` is opt-in and enabled only on
`wallsocket`. It installs the pinned Linux companion natively, without the
AppImage FHS user namespace that prevents it reading Proton game processes.
Launch `statlocker-companion` or its desktop entry; do not launch the original
AppImage alongside it.

Version 1.2.0 uses the manually downloaded AppImage as a hash-checked source.
Seed it once before building (already done on wallsocket):

```sh
nix store add-file --name statlocker-companion_1.2.0_amd64.AppImage \
  ~/Downloads/statlocker-companion_amd64.AppImage
```

The installation keeps the existing companion settings, database, and clips.
It does not start automatically or change capture preferences. Keep in-app
automatic installation of updates disabled and update the pinned package
instead. The launcher supplies its immutable Nix-store path for protocol
registration, so browser callbacks return through the native wrapper; launch
`statlocker-companion` once after a package update to refresh that handler.
The vendor updater may still check for releases, but cannot replace the
read-only Nix-store package.

The native GPU Screen Recorder module manages a root-owned
`/run/wrappers/bin/gsr-kms-server` with `cap_sys_admin+ep`. This powerful
capability is confined to the immutable KMS helper, not the companion or a
user-writable AppImage runtime. The companion copies a minimal compatibility
tree into its normal `gsr` cache: an unprivileged `/bin/sh` forwarder calls
`/run/current-system/sw/bin/gpu-screen-recorder`, and the KMS helper is a symlink
to `/run/wrappers/bin/gsr-kms-server`. Those stable paths follow system upgrades
without cached references to garbage-collected store packages. The vendor's
portable recorder, self-modifying hooks, and private libraries are not used.
An app-private copy adapter keeps only the copied runtime directories writable;
all unrelated copy operations retain ordinary `cp` behavior.

It permits monitor capture; recording still needs to be verified explicitly
after applying the configuration. No global ptrace-policy relaxation is
configured. If the compatibility script itself changes, remove only the
`gsr/.statlocker-src` marker while the companion is stopped so it refreshes that
runtime; the app's vendor cache key uses file size and mtime, not content.

Before the first native launch, remove the previous manual capability from the
old downloaded helper, while it is still the original regular file:

```sh
sudo setcap -r ~/.local/share/statlocker-companion/gsr/bin/gsr-kms-server
```

Do not run that cleanup against a symlink to `/run/wrappers` or the Nix store.

## Voxtype

`myconfig.programs.voxtype.enable` is opt-in and enabled only on `wallsocket`.
The setup adapts [orual's profile](https://github.com/orual/flake/tree/942bdcbbca41cfab5cec85da74ee76184155e4db/modules/home/profiles/voxtype):
local English dictation and meetings, a GTK4 recording
indicator, and an isolated meeting launcher. The upstream flake supplies the CPU
ONNX package; Home Manager's native `services.voxtype` supplies the service because
the pinned upstream module's engine enum omits Cohere. No CUDA/MIGraphX acceleration
is enabled. Cohere transcribes after recording stops, rather than streaming text.
Model revisions and hashes are pinned in `files/voxtype/models.nix`, including
the small GTCRN meeting enhancer that upstream otherwise downloads on first use.
Expect several GB of model downloads and RAM use. Only the selected engine's
models are fetched. To switch both dictation and meetings to Parakeet, set:

```nix
myconfig.programs.voxtype.engine = "parakeet";
```

That uses Parakeet Unified streaming for dictation and TDT v3 for meetings. The
default is `"cohere"`, using the same Cohere model for dictation and meetings.
`wallsocket` currently selects `"parakeet"` to try streaming dictation. Remove its
`engine` override to return both dictation and meetings to Cohere.

`voxtype.service` starts with the graphical session and restarts on failure.
Recording starts only when requested. On KDE, **Meta+Alt+V** toggles dictation;
**Meta+Alt+Shift+V** cancels it. The same actions are available in the app launcher.
These desktop-entry shortcut defaults are adjustable in KDE's Shortcuts settings;
existing user assignments win. Meta+G is left to Grid View. After applying the
configuration, log out and back in for the shortcuts and new `uinput` group to apply.

Dotool types into the focused window, falling back to the Wayland clipboard.
Only `/dev/uinput` access is granted, not raw-keyboard access via the `input` group.
Voxtype's built-in keyboard listener stays disabled. Unlike the friend's profile,
voice-triggered Enter and experimental backspace/retype corrections are disabled.
Keep the intended text field focused; Parakeet streaming types while you speak.

```sh
systemctl --user status voxtype.service
journalctl --user -u voxtype.service
voxtype record toggle  # same as the KDE shortcut
voxtype record cancel
```

Meetings are manual, not another automatic service. Start `voxtype-meeting daemon`
in a terminal, then control it from another:

```sh
voxtype-meeting start --title "Meeting"
voxtype-meeting stop
voxtype-meeting list
```

The launcher isolates its control sockets from dictation while preserving the
real PipeWire/PulseAudio sockets. It captures the default microphone and output
monitor only during a meeting, attributing speakers by source, not ML voice ID.
Meetings use 30-second chunks, a three-hour limit, no retained audio, and no AI
summaries. Transcripts remain under `~/.local/share/voxtype/meetings` (or the
corresponding XDG data directory) until manually removed; they are not auto-pruned.
Stop the meeting before closing its daemon terminal. Recording other people still
requires their consent.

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

## Tern

The local `tern` flake package repackages the vendor's x86_64 Linux binary;
`pkgs/tern.nix` patches its interpreter and runtime library paths and supplies a
desktop entry. It is not installed by a host or selected as the default terminal.
Try it with:

```sh
nix build --no-link .#tern
nix run .#tern
```

Version 0.9.37's [archive](https://build.stencil.so/d/tern/20261127-204942-a0153cb/Tern-0.9.37-linux-x86_64.tar.gz)
requires a Stencil login. Download it in a browser, then seed the hash-pinned
`requireFile` source without putting credentials in Nix:

```sh
nix store add-file --name Tern-0.9.37-linux-x86_64.tar.gz ~/Downloads/Tern-0.9.37-linux-x86_64.tar.gz
```

Update the version, build URL, and source hash together for a new release.
The Nix-store executable is immutable; updates should go through the derivation,
not the application's self-updater.

## License

All data in this repository is available in the public domain via the
[Unlicense](./LICENSE). Refer to https://unlicense.org/ for more info.
