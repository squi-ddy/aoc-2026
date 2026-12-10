## Solutions for Advent of Code 2026

nix lmao

run with

```nix
nix eval --option max-call-depth 100000 --impure --expr 'import ./<file>.nix { pkgs = import <nixpkgs> {}; inPath = ./<input>.txt; }'
```
