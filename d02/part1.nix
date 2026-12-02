{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = lib.stringToCharacters (lib.removeSuffix "\n" (builtins.readFile inPath));

  modulo = num: by: num - (num / by) * by;
  wpMap = {
    "r" = 0;
    "o" = 1;
    "y" = 2;
    "g" = 3;
    "b" = 4;
    "v" = 5;
  };
  nextPos = curr: wp: (curr / 6) * 6 + wpMap.${wp} + (if modulo curr 6 < wpMap.${wp} then 0 else 6);
in
builtins.foldl' (curr: wp: nextPos curr wp) 0 input
