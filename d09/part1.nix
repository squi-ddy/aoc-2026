{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = builtins.map (cell: [ "#" ] ++ lib.stringToCharacters cell ++ [ "#" ]) (
    lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath))
  );

  widthWithPad = builtins.length (builtins.head input);
  grid = [ (lib.replicate widthWithPad "#") ] ++ input ++ [ (lib.replicate widthWithPad "#") ];

  gridAsAttrs = lib.mergeAttrsList (
    builtins.concatMap (
      rowIdx:
      builtins.map (
        colIdx:
        let
          elem = (builtins.elemAt (builtins.elemAt grid rowIdx) colIdx);
        in
        if elem != "." then
          {
            "${builtins.toString rowIdx} ${builtins.toString colIdx}" = [
              elem
              rowIdx
              colIdx
            ];
          }
        else
          { }
      ) (builtins.genList lib.id widthWithPad)
    ) (builtins.genList lib.id (height + 2))
  );

  width = widthWithPad - 2;
  height = builtins.length input;

  cellFlags =
    grid: rowIdx: colIdx:
    let
      above = builtins.head (
        grid."${builtins.toString (rowIdx - 1)} ${builtins.toString colIdx}" or [ "." ]
      );
      below = builtins.head (
        grid."${builtins.toString (rowIdx + 1)} ${builtins.toString colIdx}" or [ "." ]
      );
      left = builtins.head (
        grid."${builtins.toString rowIdx} ${builtins.toString (colIdx - 1)}" or [ "." ]
      );
      right = builtins.head (
        grid."${builtins.toString rowIdx} ${builtins.toString (colIdx + 1)}" or [ "." ]
      );
      aboveIsObs = if above == "#" || above == "-" || above == "L" || above == "J" then 1 else 0;
      belowIsObs = if below == "#" || below == "-" || below == "F" || below == "7" then 1 else 0;
      leftIsObs = if left == "#" || left == "|" || left == "7" || left == "J" then 1 else 0;
      rightIsObs = if right == "#" || right == "|" || right == "L" || right == "F" then 1 else 0;
      aboveMustConnect = if above == "|" || above == "F" || above == "7" then 1 else 0;
      belowMustConnect = if below == "|" || below == "L" || below == "J" then 1 else 0;
      leftMustConnect = if left == "-" || left == "L" || left == "F" then 1 else 0;
      rightMustConnect = if right == "-" || right == "J" || right == "7" then 1 else 0;
    in
    [
      (aboveIsObs + belowIsObs + leftIsObs + rightIsObs == 2)
      (aboveMustConnect + belowMustConnect + leftMustConnect + rightMustConnect == 2)
      "${builtins.toString aboveIsObs}${builtins.toString belowIsObs}${builtins.toString leftIsObs}${builtins.toString rightIsObs}"
      "${builtins.toString aboveMustConnect}${builtins.toString belowMustConnect}${builtins.toString leftMustConnect}${builtins.toString rightMustConnect}"
      [
        (above == ".")
        (below == ".")
        (left == ".")
        (right == ".")
      ]
    ];

  obsCharMap = {
    "1100" = "-";
    "1010" = "F";
    "1001" = "7";
    "0110" = "L";
    "0101" = "J";
    "0011" = "|";
  };

  knownCharMap = {
    "1100" = "|";
    "1010" = "J";
    "1001" = "L";
    "0110" = "7";
    "0101" = "F";
    "0011" = "-";
  };

  beginningTiles = lib.mergeAttrsList (
    builtins.concatMap (
      rowIdx:
      builtins.map
        (colIdx: {
          "${builtins.toString rowIdx} ${builtins.toString colIdx}" = [
            rowIdx
            colIdx
          ];
        })
        (
          builtins.filter (
            colIdx:
            let
              flags = cellFlags gridAsAttrs rowIdx colIdx;
            in
            !(gridAsAttrs ? "${builtins.toString rowIdx} ${builtins.toString colIdx}")
            && (builtins.head flags || builtins.elemAt flags 1)
          ) (builtins.genList (i: i + 1) width)
        )
    ) (builtins.genList (i: i + 1) height)
  );

  fillGrid =
    { grid, pending }:
    if pending == { } then
      grid
    else
      fillGrid (
        # operate on all pending tiles in one pass
        builtins.foldl'
          (
            { grid, pending }@acc:
            searchRowColIdx:
            let
              searchRowIdx = builtins.head searchRowColIdx;
              searchColIdx = builtins.elemAt searchRowColIdx 1;
            in
            if grid ? "${builtins.toString searchRowIdx} ${builtins.toString searchColIdx}" then
              acc
            else
              let
                searchCellFlags = cellFlags grid searchRowIdx searchColIdx;
                searchCell =
                  if builtins.head searchCellFlags then
                    obsCharMap.${builtins.elemAt searchCellFlags 2}
                  else
                    knownCharMap.${builtins.elemAt searchCellFlags 3};
                searchEmptyFlags = builtins.elemAt searchCellFlags 4;
                newGrid = grid // {
                  "${builtins.toString searchRowIdx} ${builtins.toString searchColIdx}" = [
                    searchCell
                    searchRowIdx
                    searchColIdx
                  ];
                };
                newPending =
                  pending
                  // (lib.mergeAttrsList (
                    builtins.map
                      ({ rowIdx, colIdx, ... }: {
                        "${builtins.toString rowIdx} ${builtins.toString colIdx}" = [
                          rowIdx
                          colIdx
                        ];
                      })
                      (
                        builtins.filter
                          (
                            {
                              idx,
                              rowIdx,
                              colIdx,
                            }:
                            builtins.elemAt searchEmptyFlags idx
                            && (
                              let
                                flags = cellFlags newGrid rowIdx colIdx;
                              in
                              builtins.head flags || builtins.elemAt flags 1
                            )
                          )
                          [
                            {
                              idx = 0;
                              rowIdx = searchRowIdx - 1;
                              colIdx = searchColIdx;
                            }
                            {
                              idx = 1;
                              rowIdx = searchRowIdx + 1;
                              colIdx = searchColIdx;
                            }
                            {
                              idx = 2;
                              rowIdx = searchRowIdx;
                              colIdx = searchColIdx - 1;
                            }
                            {
                              idx = 3;
                              rowIdx = searchRowIdx;
                              colIdx = searchColIdx + 1;
                            }
                          ]
                      )
                  ));
              in
              {
                grid = newGrid;
                pending = newPending;
              }
          )
          {
            inherit grid;
            pending = { };
          }
          (builtins.attrValues pending)
      );

  timeValues = {
    "#" = 0;
    "|" = 2;
    "-" = 3;
    "F" = 5;
    "7" = 7;
    "L" = 11;
    "J" = 13;
  };

  calcTime =
    grid:
    builtins.foldl' (
      sum: gridVal:
      let
        baseTime = timeValues.${builtins.head gridVal};
        positionVal = (builtins.elemAt gridVal 1) + 1000 * (builtins.elemAt gridVal 2) - 1000;
      in
      sum + baseTime * positionVal
    ) 0 (builtins.attrValues grid);
in
calcTime (fillGrid {
  grid = gridAsAttrs;
  pending = beginningTiles;
})
