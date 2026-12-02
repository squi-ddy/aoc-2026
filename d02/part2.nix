{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = lib.stringToCharacters (lib.removeSuffix "\n" (builtins.readFile inPath));

  wpMap = {
    "r" = 6;
    "o" = 1;
    "y" = 2;
    "g" = 3;
    "b" = 4;
    "v" = 5;
  };
  counter = builtins.foldl' (acc: elem: acc // { ${elem} = acc.${elem} + 1; }) {
    "r" = 0;
    "o" = 0;
    "y" = 0;
    "g" = 0;
    "b" = 0;
    "v" = 0;
  } input;
  sortedCounter = lib.sort (a: b: wpMap.${a.name} > wpMap.${b.name}) (lib.attrsToList counter);
  transition =
    lastAndAcc: nextPos: nextCount:
    if nextCount == 0 then
      lastAndAcc
    else
      {
        last = nextPos;
        acc = lastAndAcc.acc + 6 * nextCount - lastAndAcc.last + nextPos;
      };
in
(builtins.foldl' (acc: next: transition acc wpMap.${next.name} next.value) {
  last = 6;
  acc = 0;
} sortedCounter).acc
