set shell := ["bash", "-euo", "pipefail", "-c"]

[private]
default:
  just --list

update:
  nix flake update

[linux]
boot:
  sudo nixos-rebuild boot -L --log-format internal-json -v 2>&1 | nom --json

[linux]
switch:
  sudo nixos-rebuild switch -L --show-trace --log-format internal-json -v 2>&1 | nom --json

[macos]
switch:
  sudo darwin-rebuild switch --flake . -L --log-format internal-json -v 2>&1 | nom --json
