## Solutions for Advent of Code 2026

nix lmao

run with

```nix
nix eval --impure --expr 'import ./<file>.nix { pkgs = import <nixpkgs> {}; inPath = ./<input>.txt; }'
```
