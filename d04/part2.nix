# raise max-call-depth to like 100000 for this :)
{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = builtins.concatLists (
    builtins.map lib.stringToCharacters (
      lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath))
    )
  );

  # find the char the group must have
  getGroupChar = list: lib.foldr (char: acc: if char == "?" then acc else char) "?" list;

  # check if the group obeys the char restriction
  isGroupCharValid =
    list: char: char == "?" || builtins.all (testChar: char == testChar || testChar == "?") list;

  # split into mod groups and check each one
  isNValid =
    n: list:
    builtins.all (
      modGrp:
      let
        group = builtins.genList (
          mult:
          let
            listIdx = n * mult + modGrp;
          in
          if listIdx < builtins.length list then builtins.elemAt list listIdx else "?"
        ) ((builtins.length list) / n + 1);
        groupChar = getGroupChar group;
      in
      isGroupCharValid group groupChar
    ) (builtins.genList lib.id n);

in
lib.foldr (n: ans: if isNValid n input then n else ans) 0 (
  builtins.genList (builtins.add 1) (builtins.length input)
)
