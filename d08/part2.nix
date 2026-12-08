{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath));

  seed = lib.stringToCharacters (builtins.elemAt (lib.splitString ": " (builtins.elemAt input 0)) 1);
  passStart =
    100000000000000
    + (lib.toIntBase10 (builtins.elemAt (lib.splitString ": " (builtins.elemAt input 1)) 1))
    - 1;
  passLen = lib.toIntBase10 (builtins.elemAt (lib.splitString ": " (builtins.elemAt input 2)) 1);
  passEnd = passStart + passLen;

  seedLen = builtins.length seed;

  # return the largest n such that n*n + n <= 2x
  solveQuad =
    x:
    let
      inner =
        lo: hi:
        if lo > hi then
          hi
        else
          let
            mid = (lo + hi) / 2;
          in
          if mid * mid + mid <= 2 * x then inner (mid + 1) hi else inner lo (mid - 1);
    in
    inner 0 1000000000;

  getStr =
    start: end: rev:
    if start == end then
      [ ]
    else if end <= seedLen then
      if rev then
        builtins.genList (i: builtins.elemAt seed (end - i - 1)) (end - start)
      else
        builtins.genList (i: builtins.elemAt seed (start + i)) (end - start)
    else if start < seedLen then
      let
        startStr = getStr start seedLen rev;
        endStr = getStr seedLen end rev;
      in
      if rev then endStr ++ startStr else startStr ++ endStr
    else
      let
        startAdj = start - seedLen;
        endAdj = end - seedLen;
        startN = solveQuad startAdj;
        endN = solveQuad endAdj;
        startIdx = startAdj - (startN * (startN + 1)) / 2;
        endIdx = endAdj - (endN * (endN + 1)) / 2;
        startStrIdx = if startN == endN then 2 * endN - endIdx + 1 else startN;
        startStr = getStr startStrIdx (2 * startN - startIdx + 1) (!rev);
      in
      builtins.foldl' (
        state: n:
        let
          startIdx = if n == endN then 2 * n - endIdx + 1 else n;
          nextStr = getStr startIdx (2 * n + 1) (!rev);
        in
        if rev then nextStr ++ state else state ++ nextStr
      ) startStr (builtins.genList (i: startN + i + 1) (endN - startN));
in
lib.concatStrings (getStr passStart passEnd false)
