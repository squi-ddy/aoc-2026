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
        cell1Size = newComponents.${cell1Par.parent}.size;
        cell2Size = newComponents.${cell2Par.parent}.size;
      in
      newComponents
      // (
        if cell1Size > cell2Size then
          {
            ${cell2Par.parent} = {
              parent = cell1Par.parent;
            };
            ${cell1Par.parent} = {
              parent = cell1Par.parent;
              size = cell1Size + cell2Size;
            };
          }
        else
          {
            ${cell1Par.parent} = {
              parent = cell2Par.parent;
            };
            ${cell2Par.parent} = {
              parent = cell2Par.parent;
              size = cell1Size + cell2Size;
            };
          }
      );

  findNextEmpty =
    grid:
    { row, col }@guess:
    if !grid ? "${builtins.toString row} ${builtins.toString col}" then
      guess
    else if col + 1 == widthWithPad then
      findNextEmpty grid {
        row = row + 1;
        col = 1;
      }
    else
      findNextEmpty grid {
        row = row;
        col = col + 1;
      };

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
      nextEmpty = findNextEmpty gridAsAttrs {
        row = 1;
        col = 1;
      };
      numUnfilled = (width + 2) * (height + 2) - (builtins.length (builtins.attrNames gridAsAttrs));
    };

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
      (aboveIsObs + belowIsObs + leftIsObs + rightIsObs >= 2)
      (aboveMustConnect + belowMustConnect + leftMustConnect + rightMustConnect >= 2)
      "${builtins.toString aboveIsObs}${builtins.toString belowIsObs}${builtins.toString leftIsObs}${builtins.toString rightIsObs}"
      "${builtins.toString aboveMustConnect}${builtins.toString belowMustConnect}${builtins.toString leftMustConnect}${builtins.toString rightMustConnect}"
      [
        (above == ".")
        (below == ".")
        (left == ".")
        (right == ".")
      ]
      (
        aboveIsObs + belowIsObs + leftIsObs + rightIsObs > 2
        || aboveMustConnect + belowMustConnect + leftMustConnect + rightMustConnect > 2
      )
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

  fillGridCell =
    origGridWithComponents: emptyFlags: rowIdx: colIdx: cell:
    let
      componentsWithFill = origGridWithComponents.components // {
        "${builtins.toString rowIdx} ${builtins.toString colIdx}" = {
          parent = "${builtins.toString rowIdx} ${builtins.toString colIdx}";
          size = 1;
        };
      };
      newGridWithComponents = rec {
        grid = origGridWithComponents.grid // {
          "${builtins.toString rowIdx} ${builtins.toString colIdx}" = [
            cell
            rowIdx
            colIdx
          ];
        };
        components = builtins.foldl' (
          components: target:
          let
            targetRow = rowIdx + target.dRow;
            targetCol = colIdx + target.dCol;
          in
          if
            origGridWithComponents.grid ? "${builtins.toString targetRow} ${builtins.toString targetCol}"
          then
            mergeCells components "${builtins.toString rowIdx} ${builtins.toString colIdx}"
              "${builtins.toString targetRow} ${builtins.toString targetCol}"
          else
            components
        ) componentsWithFill (connections.${cell});
        valid = true;
        nextEmpty = findNextEmpty grid origGridWithComponents.nextEmpty;
        numUnfilled = origGridWithComponents.numUnfilled - 1;
      };
      newPending = lib.mergeAttrsList (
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
                builtins.elemAt emptyFlags idx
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
                  rowIdx = rowIdx - 1;
                  colIdx = colIdx;
                }
                {
                  idx = 1;
                  rowIdx = rowIdx + 1;
                  colIdx = colIdx;
                }
                {
                  idx = 2;
                  rowIdx = rowIdx;
                  colIdx = colIdx - 1;
                }
                {
                  idx = 3;
                  rowIdx = rowIdx;
                  colIdx = colIdx + 1;
                }
              ]
          )
      );
    in
    {
      gridWithComponents = newGridWithComponents;
      pending = newPending;
    };

  fillGrid =
    {
      gridWithComponents,
      pending,
    }:
    if pending == { } || !gridWithComponents.valid || gridWithComponents.numUnfilled == 0 then
      gridWithComponents
    else
      fillGrid (
        # operate on all pending tiles in one pass
        builtins.foldl'
          (
            {
              gridWithComponents,
              pending,
            }@acc:
            searchRowColIdx:
            if !gridWithComponents.valid || gridWithComponents.numUnfilled == 0 then
              acc
            else
              let
                searchRowIdx = builtins.head searchRowColIdx;
                searchColIdx = builtins.elemAt searchRowColIdx 1;
              in
              if
                gridWithComponents.grid ? "${builtins.toString searchRowIdx} ${builtins.toString searchColIdx}"
              then
                acc
              else
                let
                  searchCellFlags = cellFlags gridWithComponents.grid searchRowIdx searchColIdx;
                  searchCell =
                    if builtins.head searchCellFlags then
                      obsCharMap.${builtins.elemAt searchCellFlags 2}
                    else
                      knownCharMap.${builtins.elemAt searchCellFlags 3};
                  searchEmptyFlags = builtins.elemAt searchCellFlags 4;
                  searchIsInvalid = builtins.elemAt searchCellFlags 5;
                in
                if searchIsInvalid then # invalid
                  {
                    gridWithComponents.valid = false;
                    pending = [ ];
                  }
                else
                  let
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
                      gridWithComponents.components ? ${searchMergeTarget1Cell}
                      && gridWithComponents.components ? ${searchMergeTarget2Cell};

                    searchMergeTarget1Parent = getParent gridWithComponents.components searchMergeTarget1Cell;
                    searchMergeTarget2Parent = getParent searchMergeTarget1Parent.components searchMergeTarget2Cell;
                  in
                  if
                    searchMergeTargetsExist
                    && searchMergeTarget1Parent.parent == searchMergeTarget2Parent.parent
                    && gridWithComponents.numUnfilled > 1
                  then
                    # invalid
                    {
                      gridWithComponents.valid = false;
                      pending = [ ];
                    }
                  else
                    let
                      newComponents =
                        if searchMergeTargetsExist then
                          searchMergeTarget2Parent.components
                        else
                          gridWithComponents.components;

                      fillResult = fillGridCell (
                        gridWithComponents // { components = newComponents; }
                      ) searchEmptyFlags searchRowIdx searchColIdx searchCell;
                    in
                    {
                      inherit (fillResult) gridWithComponents;
                      pending = pending // fillResult.pending;
                    }
          )
          {
            inherit gridWithComponents;
            pending = { };
          }
          (builtins.attrValues pending)
      );

  guessAndFill =
    gridWithComponents:
    if !gridWithComponents.valid then
      {
        valid = false;
      }
    else if gridWithComponents.numUnfilled == 0 then
      {
        inherit gridWithComponents;
        valid = true;
      }
    else
      let
        nextEmpty = gridWithComponents.nextEmpty;
        nextEmptyCellFlags = cellFlags gridWithComponents.grid nextEmpty.row nextEmpty.col;
        # since this cannot be determined, it can max have 1 obstruction + 1 must connect
        nextEmptyObs = builtins.elemAt nextEmptyCellFlags 2;
        candidatesObs =
          if nextEmptyObs == "1000" then
            [
              "-"
              "7"
              "F"
            ]
          else if nextEmptyObs == "0100" then
            [
              "-"
              "L"
              "J"
            ]
          else if nextEmptyObs == "0010" then
            [
              "|"
              "F"
              "L"
            ]
          else if nextEmptyObs == "0001" then
            [
              "|"
              "7"
              "J"
            ]
          else
            [
              "-"
              "|"
              "F"
              "L"
              "7"
              "J"
            ];

        nextEmptyMustConnect = builtins.elemAt nextEmptyCellFlags 3;
        candidatesMustConnect =
          if nextEmptyMustConnect == "1000" then
            [
              "|"
              "L"
              "J"
            ]
          else if nextEmptyMustConnect == "0100" then
            [
              "|"
              "7"
              "F"
            ]
          else if nextEmptyMustConnect == "0010" then
            [
              "-"
              "7"
              "J"
            ]
          else if nextEmptyMustConnect == "0001" then
            [
              "-"
              "F"
              "L"
            ]
          else
            [
              "-"
              "|"
              "F"
              "L"
              "7"
              "J"
            ];

        nextEmptyEmptyFlags = builtins.elemAt nextEmptyCellFlags 4;

        candidates = lib.intersectLists candidatesObs candidatesMustConnect;
      in
      builtins.foldl' (
        state: currCandidate:
        if state.valid then
          state
        else
          let
            newGrid =
              fillGridCell gridWithComponents nextEmptyEmptyFlags nextEmpty.row nextEmpty.col
                currCandidate;
            newFilledGrid = guessAndFill (fillGrid newGrid);
          in
          if newFilledGrid.valid then
            {
              valid = true;
              inherit (newFilledGrid) gridWithComponents;
            }
          else
            state
      ) { valid = false; } candidates;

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
# gridWithComponents
# guessAndFill (fillGrid {
#   inherit gridWithComponents;
#   pending = beginningTiles;
# })
calcTime
  (guessAndFill (fillGrid {
    inherit gridWithComponents;
    pending = beginningTiles;
  })).gridWithComponents.grid

# (fillGrid {
#   inherit gridWithComponents;
#   pending = beginningTiles;
# })

# gridWithComponents
# mergeCells gridWithComponents.components "3 1" "3 5"
