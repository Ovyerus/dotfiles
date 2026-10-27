[private]
default:
  just --list

update:
  nix flake update

[linux]
boot:
  sudo nixos-rebuild boot -L

[linux]
switch:
  sudo nixos-rebuild switch -L --show-trace

[macos]
switch:
  sudo darwin-rebuild switch --flake . -L
