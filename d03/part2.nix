{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath));

  grid = builtins.map (
    line: lib.imap0 (i: char: if char == "#" then i else -1) (lib.stringToCharacters line)
  ) input;

  validSquare =
    x1: y1: x2: y2:
    let
      x3 = x1 - y2 + y1;
      y3 = y1 + x2 - x1;
      x4 = x2 - y2 + y1;
      y4 = y2 + x2 - x1;
    in
    y4 < builtins.length grid
    && x3 >= 0
    && (builtins.elemAt (builtins.elemAt grid y3) x3) >= 0
    && (builtins.elemAt (builtins.elemAt grid y4) x4) >= 0;

  testPrev =
    state: x2:
    if x2 >= 0 then
      {
        inherit (state) y2;
        past = state.past ++ [
          [
            x2
            state.y2
          ]
        ];
        count =
          state.count
          + lib.count (
            x1y1:
            let
              x1 = builtins.elemAt x1y1 0;
              y1 = builtins.elemAt x1y1 1;
            in
            x1 < x2 && (validSquare x1 y1 x2 state.y2)
          ) state.past;
      }
    else
      state;

  sum = list: builtins.foldl' builtins.add 0 list;
in
(builtins.foldl' (state: row: builtins.foldl' testPrev (state // { y2 = state.y2 + 1; }) row) {
  count = 0;
  past = [ ];
  y2 = -1;
} grid).count
