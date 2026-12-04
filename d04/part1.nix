{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  inputs = builtins.map lib.stringToCharacters (
    lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath))
  );

  modulo = num: by: num - (num / by) * by;

  isNValid =
    n: state: char:
    if !state.valid || char == "?" then
      state // { idx = state.idx + 1; }
    else
      let
        pastIdx = modulo state.idx n;
        pastChar = builtins.elemAt state.past pastIdx;
      in
      if pastChar == "?" || pastChar == char then
        state
        // {
          idx = state.idx + 1;
          past = lib.replaceElemAt state.past pastIdx char;
        }
      else
        { valid = false; };
in
builtins.foldl' builtins.add 0 (
  builtins.map (
    input:
    (builtins.foldl'
      (
        state: _:
        if state.ans != -1 then
          state
        else if
          (builtins.foldl' (isNValid state.n) {
            valid = true;
            past = lib.replicate state.n "?";
            idx = 0;
          } input).valid
        then
          { ans = state.n; }
        else
          state // { n = state.n + 1; }
      )
      {
        ans = -1;
        n = 1;
      }
      (lib.replicate (builtins.length input) 0)
    ).ans
  ) inputs
)
