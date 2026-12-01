{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath));

  counter = builtins.foldl' (
    acc: elem: if acc ? ${elem} then acc // { ${elem} = acc.${elem} + 1; } else acc // { ${elem} = 1; }
  ) { } input;
  sortedCounts = lib.sort (a: b: a.value < b.value) (lib.attrsToList counter);
in
lib.toIntBase10 ((lib.elemAt sortedCounts 0).name)
* lib.toIntBase10 ((lib.elemAt sortedCounts 1).name)
* lib.toIntBase10 ((lib.elemAt sortedCounts 2).name)
