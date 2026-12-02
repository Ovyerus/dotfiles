# Repository Guidelines

## Project Overview

Personal NixOS, nix-darwin, and Home Manager configurations for daily-driver machines. These are host-specific configurations, not a reusable application or turnkey setup for other users. `wallsocket` targets x86_64 Linux; `setsuna` and `shimmer` target Apple Silicon macOS.

## Architecture & Data Flow

- `flake.nix` supplies locked inputs to `denix.lib.configurations`, which discovers `hosts/` and `modules/` and produces `nixosConfigurations` and `darwinConfigurations`.
- Hosts use `delib.host`; reusable configuration uses `delib.module`. Module facets (`nixos`, `darwin`, `home`) separate system configuration from Home Manager configuration. Read the facets rather than assuming a directory implies one platform.
- Feature modules commonly declare `options = delib.singleEnableOption true` and gate settings with `.ifEnabled`; `.always` applies unconditional settings. Host `myconfig.<feature>.enable` overrides determine which features actually apply.
- Dependency injection starts with flake `specialArgs`: `inputs`, `moduleSystem`, and `homeManagerUser` (`ovy`). `modules/config/args.nix` injects shared/per-facet `_module.args`; other config modules supply `host`, `hosts`, constants, and `homeConfig`.
- System services use native NixOS/Darwin options; per-user programs and services use Home Manager. Files in `files/` supply app configuration and policy data. Activation applies the resulting declarative configuration to the selected machine.

## Key Directories

- `hosts/<name>/`: host feature overrides in `default.nix`; platform, compatibility versions, and machine-specific hardware in `hardware.nix`.
- `modules/config/`: shared identity, host discovery, argument plumbing, user creation, and Home Manager adaptation; changes affect multiple hosts.
- `modules/`: reusable OS features; `modules/programs/` contains application/shell configuration; `modules/darwin/` contains macOS-specific configuration.
- `files/`: Git allowed signers, Karabiner bindings, Zed theme, and nixpkgs policy. Preserve device conditions and asset metadata.
- `pkgs/`: local package expressions; `iconifydl.nix` is a pinned `buildGoModule` derivation, not locally maintained Go source.

## Development Commands

Run from the repository root:

```sh
nix develop                         # Dev shell; adds just and nix-output-monitor
just --list                         # Available platform-specific recipes
nix fmt                             # Alejandra; modifies source files
nix build --no-link .#iconifydl       # Build local package without a result link

# Evaluate host derivations without building or activating:
nix eval --raw .#nixosConfigurations.wallsocket.config.system.build.toplevel.drvPath
nix eval --raw .#darwinConfigurations.setsuna.system.drvPath
nix eval --raw .#darwinConfigurations.shimmer.system.drvPath

# Build-only system validation (use a matching builder/platform):
nix build --no-link .#nixosConfigurations.wallsocket.config.system.build.toplevel
nix build --no-link .#darwinConfigurations.setsuna.system
```

- `just update` runs `nix flake update` and changes dependency pins; do not use it as a validation step.
- `just boot` changes the next-boot NixOS generation. `just switch` activates the running NixOS/macOS configuration. These are deployment commands, not smoke tests; run only when deployment is requested.
- Linux rebuild recipes do not explicitly pass `--flake`; verify target selection before using them. The macOS recipe passes `--flake .`.
- There is no application run command or dedicated test/lint recipe.

## Code Conventions & Common Patterns

- Use Alejandra formatting: two-space indentation and existing attrset/function-argument layout. Module names usually follow paths: `programs.git`, `darwin.homebrew`; the 1Password module is named `_1password`.
- Extend the existing Denix module/facet pattern rather than adding a parallel import/configuration mechanism. Declare only the function arguments needed by a module.
- Keep platform-specific package and option references in the appropriate facet or explicit platform condition. A default-enabled module can still be disabled by a host.
- Use Nix module merge semantics deliberately: `lib.mkDefault` for overridable defaults; `lib.mkForce` only for intentional overrides. Home Manager ordering uses its DAG helpers where needed, e.g. SSH configuration in `modules/1password.nix`.
- Validation/error handling is primarily option typing, assertions, and evaluation failures; fix invalid options or conflicting definitions rather than bypassing them. Async lifecycle belongs to configured services, not an application-level async framework.
- Preserve host `system.stateVersion` and `home.stateVersion` compatibility declarations; do not bump them merely because inputs were updated. Keep filesystem UUIDs, boot settings, user identities, and hardware policy host-specific.
- Homebrew activation enables auto-update, upgrades, and `zap` cleanup. Treat activation changes as operationally consequential.

## Important Files

- `flake.nix` / `flake.lock`: discovery, outputs, dependency declarations and resolved pins.
- `justfile` / `.envrc`: operational recipes and direnv's `use flake` integration.
- `modules/config/{args,hosts,home,constants,user}.nix`: shared configuration plumbing and identity.
- `modules/nix.nix`: Lix, Nix settings, overlays, and Darwin build-machine configuration.
- `files/nixpkgs-config.nix`: unfree/insecure-package policy; do not broaden exceptions casually.
- `modules/programs/core-cli.nix` and `modules/programs/git.nix`: representative cross-platform CLI and Home Manager patterns.

## Runtime/Tooling Preferences

Use Nix with `nix-command` and flakes enabled; deployed systems select Lix. The dev shell adds `just` and `nix-output-monitor`; do not assume it supplies every editor or QA tool. Optional direnv integration loads that shell through `.envrc`. Alejandra is the flake formatter; editor configuration also references `nil`.

Dependencies are managed through flake inputs and Nix derivations, not a Node/Bun package manager. macOS additionally uses Homebrew through declarative modules. Keep credentials out of tracked configuration; `age/`, `.direnv`, and `result` are ignored, not proof of a configured secrets workflow.

## Testing & QA

The Qwen launcher has isolated stdlib tests: `python -B -m unittest discover -s files/qwen-image -p test_launcher.py`. They mock containers and downloads; they do not prove GPU inference. There is no general CI workflow, flake `checks`, or coverage threshold. Use the host evaluation commands above as the minimum configuration check, then build affected outputs when practical. Shared module or input changes should evaluate all three platform-matched hosts; host-only changes should evaluate that host. Both configuration sets expose all host names, so attribute existence alone does not prove platform suitability.

Evaluation does not prove successful builds or runtime behavior. For service, desktop, or activation changes, verify the affected behavior on the intended machine after an explicitly requested deployment. Report which evaluation, build, and runtime checks actually ran; do not describe evaluation as a test-suite pass.
