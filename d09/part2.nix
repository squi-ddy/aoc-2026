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

  connections = {
    "-" = [
      {
        dRow = 0;
        dCol = -1;
      }
      {
        dRow = 0;
        dCol = 1;
      }
    ];
    "|" = [
      {
        dRow = -1;
        dCol = 0;
      }
      {
        dRow = 1;
        dCol = 0;
      }
    ];
    "7" = [
      {
        dRow = 0;
        dCol = -1;
      }
      {
        dRow = 1;
        dCol = 0;
      }
    ];
    "F" = [
      {
        dRow = 0;
        dCol = 1;
      }
      {
        dRow = 1;
        dCol = 0;
      }
    ];
    "J" = [
      {
        dRow = 0;
        dCol = -1;
      }
      {
        dRow = -1;
        dCol = 0;
      }
    ];
    "L" = [
      {
        dRow = 0;
        dCol = 1;
      }
      {
        dRow = -1;
        dCol = 0;
      }
    ];
  };

  getParent =
    components: cellStr:
    let
      parent = components.${cellStr}.parent;
    in
    if parent == cellStr then
      {
        inherit components;
        parent = cellStr;
      }
    else
      let
        parPar = getParent components parent;
      in
      {
        components = parPar.components // {
          ${cellStr} = {
            inherit (parPar) parent;
            inherit (parPar.components.${cellStr}) size;
          };
        };
        parent = parPar.parent;
      };
  mergeCells =
    components: cell1Str: cell2Str:
    let
      cell1Par = getParent components cell1Str;
      cell2Par = getParent cell1Par.components cell2Str;
      newComponents = cell2Par.components;
    in
    if cell1Par.parent == cell2Par.parent then
      newComponents
    else
      let
        cell1Size = newComponents.${cell1Str}.size;
        cell2Size = newComponents.${cell2Str}.size;
      in
      newComponents
      // (
        if cell1Size > cell2Size then
          {
            ${cell2Str} = {
              parent = cell1Par.parent;
              size = cell1Size + cell2Size;
            };
            ${cell1Str} = {
              parent = cell1Par.parent;
              size = cell1Size + cell2Size;
            };
          }
        else
          {
            ${cell2Str} = {
              parent = cell2Par.parent;
              size = cell1Size + cell2Size;
            };
            ${cell1Str} = {
              parent = cell2Par.parent;
              size = cell1Size + cell2Size;
            };
          }
      );

  gridWithComponents =
    let
      componentsInit = lib.mergeAttrsList (
        builtins.map (
          cell:
          if builtins.head cell == "#" then
            { }
          else
            let
              rowIdx = builtins.elemAt cell 1;
              colIdx = builtins.elemAt cell 2;
            in
            {
              "${builtins.toString rowIdx} ${builtins.toString colIdx}" = {
                parent = "${builtins.toString rowIdx} ${builtins.toString colIdx}";
                size = 1;
              };
            }
        ) (builtins.attrValues gridAsAttrs)
      );
    in
    {
      grid = gridAsAttrs;
      components = builtins.foldl' (
        components: cell:
        if builtins.head cell == "#" then
          components
        else
          let
            mergeTargets = connections.${builtins.head cell};
            rowIdx = builtins.elemAt cell 1;
            colIdx = builtins.elemAt cell 2;
          in
          builtins.foldl' (
            components: target:
            let
              targetRow = rowIdx + target.dRow;
              targetCol = colIdx + target.dCol;
            in
            if gridAsAttrs ? "${builtins.toString targetRow} ${builtins.toString targetCol}" then
              mergeCells components "${builtins.toString rowIdx} ${builtins.toString colIdx}"
                "${builtins.toString targetRow} ${builtins.toString targetCol}"
            else
              components
          ) components mergeTargets
      ) componentsInit (builtins.attrValues gridAsAttrs);
      valid = true;
    };

  numUnfilled = (width + 2) * (height + 2) - (builtins.length (builtins.attrNames gridAsAttrs));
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
    {
      gridWithComponents,
      pending,
      numUnfilled,
    }:
    if pending == { } || !gridWithComponents.valid then
      { inherit gridWithComponents numUnfilled; }
    else
      fillGrid (
        # operate on all pending tiles in one pass
        builtins.foldl'
          (
            {
              gridWithComponents,
              pending,
              numUnfilled,
            }@acc:
            searchRowColIdx:
            if !gridWithComponents.valid then
              acc
            else
              let
                searchRowIdx = builtins.head searchRowColIdx;
                searchColIdx = builtins.elemAt searchRowColIdx 1;
                searchCellFlags = cellFlags gridWithComponents.grid searchRowIdx searchColIdx;
                searchCell =
                  if builtins.head searchCellFlags then
                    obsCharMap.${builtins.elemAt searchCellFlags 2}
                  else
                    knownCharMap.${builtins.elemAt searchCellFlags 3};
                searchEmptyFlags = builtins.elemAt searchCellFlags 4;
                searchMergeTargets = connections.${searchCell};
                searchMergeTarget1Rel = builtins.head searchMergeTargets;
                searchMergeTarget2Rel = builtins.elemAt searchMergeTargets 1;
                searchMergeTarget1Cell = "${builtins.toString (searchRowIdx + searchMergeTarget1Rel.dRow)} ${
                  builtins.toString (searchColIdx + searchMergeTarget1Rel.dCol)
                }";
                searchMergeTarget2Cell = "${builtins.toString (searchRowIdx + searchMergeTarget2Rel.dRow)} ${
                  builtins.toString (searchColIdx + searchMergeTarget2Rel.dCol)
                }";

                searchMergeTargetsExist =
                  gridWithComponents.components ? searchMergeTarget1Cell
                  && gridWithComponents.components ? searchMergeTarget2Cell;

                searchMergeTarget1Parent = getParent gridWithComponents.components searchMergeTarget1Cell;
                searchMergeTarget2Parent = getParent searchMergeTarget1Parent.components searchMergeTarget2Cell;
              in
              if
                searchMergeTargetsExist
                && searchMergeTarget1Parent.parent == searchMergeTarget2Parent.parent
                && numUnfilled > 1
              then
                # invalid
                {
                  inherit numUnfilled;
                  gridWithComponents = {
                    valid = false;
                  };
                  pending = [ ];
                }
              else
                let
                  newComponents =
                    if searchMergeTargetsExist then
                      searchMergeTarget2Parent.components
                    else
                      gridWithComponents.components;

                  componentsWithSearch = newComponents // {
                    "${builtins.toString searchRowIdx} ${builtins.toString searchColIdx}" = {
                      parent = "${builtins.toString searchRowIdx} ${builtins.toString searchColIdx}";
                      size = 1;
                    };
                  };
                  newGridWithComponents = {
                    grid = gridWithComponents.grid // {
                      "${builtins.toString searchRowIdx} ${builtins.toString searchColIdx}" = [
                        searchCell
                        searchRowIdx
                        searchColIdx
                      ];
                    };
                    components = builtins.foldl' (
                      components: target:
                      let
                        targetRow = searchRowIdx + target.dRow;
                        targetCol = searchColIdx + target.dCol;
                      in
                      if gridWithComponents.grid ? "${builtins.toString targetRow} ${builtins.toString targetCol}" then
                        mergeCells components "${builtins.toString searchRowIdx} ${builtins.toString searchColIdx}"
                          "${builtins.toString targetRow} ${builtins.toString targetCol}"
                      else
                        components
                    ) componentsWithSearch searchMergeTargets;
                    valid = true;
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
                                  flags = cellFlags newGridWithComponents.grid rowIdx colIdx;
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
                  gridWithComponents = newGridWithComponents;
                  pending = newPending;
                  numUnfilled = numUnfilled - 1;
                }
          )
          {
            inherit gridWithComponents numUnfilled;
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
[
  numUnfilled
  (fillGrid {
    inherit numUnfilled gridWithComponents;
    pending = beginningTiles;
  }).gridWithComponents
]
# gridWithComponents
# mergeCells gridWithComponents.components "3 1" "3 5"
