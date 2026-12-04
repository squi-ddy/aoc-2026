# raise max-call-depth to like 100000 for this :)
{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = builtins.concatLists (
    builtins.map lib.stringToCharacters (
      lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath))
    )
  );

  modulo = num: by: num - (num / by) * by;

  isNValid =
    n: state: char:
    if !state.valid || char == "?" then
      state // { idx = state.idx + 1; }
    else
      let
        pastIdx = modulo state.idx n;
        pastChar = state.past."${builtins.toString pastIdx}";
      in
      if pastChar == "?" || pastChar == char then
        state
        // {
          idx = state.idx + 1;
          past = state.past // {
            "${builtins.toString pastIdx}" = char;
          };
        }
      else
        { valid = false; };
in
builtins.foldl' (
  ans: n:
  if ans != 0 then
    ans
  else if
    (builtins.foldl' (isNValid n) {
      valid = true;
      past = lib.genAttrs (builtins.genList builtins.toString n) (lib.const "?");
      idx = 0;
    } input).valid
  then
    n
  else
    0
) 0 (builtins.genList (builtins.add 1) (builtins.length input))
