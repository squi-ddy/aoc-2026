{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = builtins.concatLists (
    builtins.map lib.stringToCharacters (
      lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath))
    )
  );

  # recur check if the group is valid
  isGroupValid =
    list: n: modG:
    let
      inner = (
        char: mul:
        let
          idx = n * mul + modG;
        in
        if idx >= builtins.length list then
          true
        else
          let
            lChar = builtins.elemAt list idx;
          in
          if lChar == "?" then
            inner char (mul + 1)
          else if char != "?" && lChar != char then
            false
          else
            inner lChar (mul + 1)
      );
    in
    inner;

  # split into mod groups and check each one
  isNValid = n: list: builtins.all (modG: isGroupValid list n modG "?" 0) (builtins.genList lib.id n);
in
lib.foldr (n: ans: if isNValid n input then n else ans) 0 (
  builtins.genList (builtins.add 1) (builtins.length input)
)
