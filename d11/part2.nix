{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  instructions = lib.reverseList (
    lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath))
  );

  findEnd =
    intervals:
    let
      inner =
        idx:
        if idx == (builtins.length intervals) - 1 then
          idx
        else if
          builtins.elemAt (builtins.elemAt intervals idx) 1 + 1
          == builtins.head (builtins.elemAt intervals (idx + 1))
        then
          inner (idx + 1)
        else
          idx;
    in
    inner;

  mergeIntervals =
    intervals:
    builtins.concatMap (
      idx:
      if
        idx > 0
        &&
          builtins.elemAt (builtins.elemAt intervals (idx - 1)) 1 + 1
          == builtins.head (builtins.elemAt intervals idx)
      then
        [ ]
      else
        let
          end = findEnd intervals idx;
        in
        [
          [
            (builtins.head (builtins.elemAt intervals idx))
            (builtins.elemAt (builtins.elemAt intervals end) 1)
          ]
        ]
    ) (builtins.genList lib.id (builtins.length intervals));

  possibleInputs =
    initInput:
    builtins.foldl'
      (
        intervals: inst:
        let
          plusInstMatch = builtins.match "acc = acc \\+ ([-0-9]+)( if acc ([><]) ([-0-9]+))?" inst;
          minusInstMatch = builtins.match "acc = ([-0-9]+) - acc( if acc ([><]) ([-0-9]+))?" inst;
          hasIfCond =
            if plusInstMatch != null then
              builtins.elemAt plusInstMatch 1 != null
            else
              builtins.elemAt minusInstMatch 1 != null;
        in
        if !hasIfCond then
          builtins.map (
            interval:
            if plusInstMatch != null then
              let
                toAdd = lib.toIntBase10 (builtins.head plusInstMatch);
                prevValueLow = (builtins.head interval) - toAdd;
                prevValueHigh = (builtins.elemAt interval 1) - toAdd;
              in
              [
                prevValueLow
                prevValueHigh
              ]
            else
              let
                subFrom = lib.toIntBase10 (builtins.head minusInstMatch);
                prevValueLow = subFrom - (builtins.elemAt interval 1);
                prevValueHigh = subFrom - (builtins.head interval);
              in
              [
                prevValueLow
                prevValueHigh
              ]
          ) intervals
        else
          mergeIntervals (
            builtins.sort (a: b: builtins.head a < builtins.head b) (
              builtins.concatMap (
                interval:
                let
                  prevValueLow =
                    if plusInstMatch != null then
                      (builtins.head interval) - lib.toIntBase10 (builtins.head plusInstMatch)
                    else
                      lib.toIntBase10 (builtins.head minusInstMatch) - (builtins.elemAt interval 1);
                  prevValueHigh =
                    if plusInstMatch != null then
                      (builtins.elemAt interval 1) - lib.toIntBase10 (builtins.head plusInstMatch)
                    else
                      lib.toIntBase10 (builtins.head minusInstMatch) - (builtins.head interval);
                  valueLow = builtins.head interval;
                  valueHigh = builtins.elemAt interval 1;

                  condIsGt =
                    if plusInstMatch != null then
                      builtins.elemAt plusInstMatch 2 == ">"
                    else
                      builtins.elemAt minusInstMatch 2 == ">";
                  condComparison =
                    if plusInstMatch != null then
                      lib.toIntBase10 (builtins.elemAt plusInstMatch 3)
                    else
                      lib.toIntBase10 (builtins.elemAt minusInstMatch 3);

                  takeIfOptions =
                    if condIsGt && prevValueHigh > condComparison then
                      [
                        [
                          (lib.max prevValueLow (condComparison + 1))
                          prevValueHigh
                        ]
                      ]
                    else if !condIsGt && prevValueLow < condComparison then
                      [
                        [
                          prevValueLow
                          (lib.min prevValueHigh (condComparison - 1))
                        ]
                      ]
                    else
                      [ ];
                  dontTakeIfOptions =
                    if condIsGt && valueLow <= condComparison then
                      [
                        [
                          valueLow
                          (lib.min valueHigh condComparison)
                        ]
                      ]
                    else if !condIsGt && valueHigh >= condComparison then
                      [
                        [
                          (lib.max valueLow condComparison)
                          valueHigh
                        ]
                      ]
                    else
                      [ ];
                in
                takeIfOptions ++ dontTakeIfOptions
              ) intervals
            )
          )
      )
      [
        [
          initInput
          initInput
        ]
      ]
      instructions;
in
builtins.foldl' (acc: interval: acc + 1 + builtins.elemAt interval 1 - builtins.head interval) 0 (
  possibleInputs 2026
)
