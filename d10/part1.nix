{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  cases = builtins.map (case: builtins.map lib.stringToCharacters (lib.splitString "\n" case)) (
    lib.splitString "\n\n" (lib.removeSuffix "\n" (builtins.readFile inPath))
  );

  getNewPending =
    grid: cell:
    builtins.concatMap
      (
        dRowDCol:
        let
          row = cell.row + (builtins.head dRowDCol);
          col = cell.col + (builtins.elemAt dRowDCol 1);
          newCell = (builtins.elemAt (builtins.elemAt grid row) col);
        in
        if newCell != "#" then
          [
            {
              inherit row col;
              cell = newCell;
              dist = cell.dist + 1;
            }
          ]
        else
          [ ]
      )
      [
        [
          (-1)
          0
        ]
        [
          1
          0
        ]
        [
          0
          1
        ]
        [
          0
          (-1)
        ]
      ];

  fillGrid =
    grid:
    let
      inner =
        {
          dists,
          pending,
          numS,
        }:
        if numS == 0 || pending == [ ] then
          dists
        else
          inner (
            # operate on all pending tiles in one pass
            builtins.foldl'
              (
                {
                  dists,
                  pending,
                  numS,
                }@acc:
                pendingCell:
                if
                  numS == 0 || dists ? "${builtins.toString pendingCell.row} ${builtins.toString pendingCell.col}"
                then
                  acc
                else
                  let
                    newDists = dists // {
                      "${builtins.toString pendingCell.row} ${builtins.toString pendingCell.col}" = pendingCell;
                    };

                    newPending = pending ++ (getNewPending grid pendingCell);
                  in
                  {
                    dists = newDists;
                    pending = newPending;
                    numS = if pendingCell.cell == "S" then numS - 1 else numS;
                  }
              )
              {
                inherit dists numS;
                pending = [ ];
              }
              pending
          );
    in
    inner;

  solveCase =
    grid:
    let
      width = builtins.length (builtins.head grid);
      height = builtins.length grid;

      dists = lib.mergeAttrsList (
        builtins.concatMap (
          rowIdx:
          builtins.map (
            colIdx:
            let
              elem = (builtins.elemAt (builtins.elemAt grid rowIdx) colIdx);
            in
            if elem == "@" then
              {
                "${builtins.toString rowIdx} ${builtins.toString colIdx}" = {
                  cell = elem;
                  row = rowIdx;
                  col = colIdx;
                  dist = 0;
                };
              }
            else
              { }
          ) (builtins.genList lib.id width)
        ) (builtins.genList lib.id height)
      );

      numS = builtins.foldl' (
        acc: rowIdx:
        acc
        +
          (builtins.foldl' (
            acc: colIdx:
            let
              elem = (builtins.elemAt (builtins.elemAt grid rowIdx) colIdx);
            in
            if elem == "S" then acc + 1 else acc
          ))
            0
            (builtins.genList lib.id width)
      ) 0 (builtins.genList lib.id height);
      pending = builtins.concatMap (cell: getNewPending grid cell) (builtins.attrValues dists);

      filled = fillGrid grid { inherit dists pending numS; };
    in
    builtins.foldl' (
      acc: rowIdx:
      acc
      +
        (builtins.foldl' (
          acc: colIdx:
          let
            elem = (builtins.elemAt (builtins.elemAt grid rowIdx) colIdx);
            dist = filled."${builtins.toString rowIdx} ${builtins.toString colIdx}".dist;
          in
          if elem == "S" then acc + dist else acc
        ))
          0
          (builtins.genList lib.id width)
    ) 0 (builtins.genList lib.id height);
in
builtins.foldl' (acc: case: acc * (solveCase case)) 1 cases
