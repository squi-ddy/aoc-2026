{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath));

  grid = builtins.map (
    line: lib.imap0 (i: char: if char == "#" then i else -1) (lib.stringToCharacters line)
  ) input;

  validSquare =
    xs: xe: ys:
    let
      ye = xe - xs + ys;
    in
    ye < builtins.length grid
    && (
      let
        yeRow = builtins.elemAt grid ye;
      in
      (builtins.elemAt yeRow xs) >= 0 && (builtins.elemAt yeRow xe) >= 0
    );

  testPrev =
    state: next:
    if next >= 0 then
      {
        inherit (state) ys;
        past = state.past ++ [ next ];
        count = state.count + lib.count (xs: validSquare xs next state.ys) state.past;
      }
    else
      state;

  sum = list: builtins.foldl' builtins.add 0 list;
in
sum (
  lib.imap0 (
    ys: row:
    (builtins.foldl' testPrev {
      past = [ ];
      count = 0;
      inherit ys;
    } row).count
  ) grid
)
