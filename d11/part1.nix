{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  instructions = lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath));

  doInst =
    acc: inst:
    let
      plusInstMatch = builtins.match "acc = acc \\+ ([-0-9]+)( if acc ([><]) ([-0-9]+))?" inst;
    in
    if plusInstMatch != null then
      let
        toAdd = lib.toIntBase10 (builtins.head plusInstMatch);
        hasIfCond = builtins.elemAt plusInstMatch 1 != null;
        condIsGt = builtins.elemAt plusInstMatch 2 == ">";
        condComparison = if hasIfCond then lib.toIntBase10 (builtins.elemAt plusInstMatch 3) else 0;
      in
      if !hasIfCond || (condIsGt && acc > condComparison) || (!condIsGt && acc < condComparison) then
        acc + toAdd
      else
        acc
    else
      let
        minusInstMatch = builtins.match "acc = ([-0-9]+) - acc( if acc ([><]) ([-0-9]+))?" inst;
        subFrom = lib.toIntBase10 (builtins.head minusInstMatch);
        hasIfCond = builtins.elemAt minusInstMatch 1 != null;
        condIsGt = builtins.elemAt minusInstMatch 2 == ">";
        condComparison = if hasIfCond then lib.toIntBase10 (builtins.elemAt minusInstMatch 3) else 0;
      in
      if !hasIfCond || (condIsGt && acc > condComparison) || (!condIsGt && acc < condComparison) then
        subFrom - acc
      else
        acc;
in
builtins.foldl' doInst 2026 instructions
