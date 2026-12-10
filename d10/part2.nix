{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  cases = builtins.map (case: builtins.map lib.stringToCharacters (lib.splitString "\n" case)) (
    lib.splitString "\n\n" (lib.removeSuffix "\n" (builtins.readFile inPath))
  );

  # multi-level attrset helpers
  getKeyValue = set: keys: builtins.foldl' (state: key: state.${key} or null) set keys;

  # eager insertion into a set
  insertKeyValue =
    set: keys: value:
    if keys == [ ] then
      value
    else
      let
        key = builtins.head keys;
        child = insertKeyValue (set.${key} or { }) (builtins.tail keys) value;
      in
      builtins.seq child (set // { ${key} = child; });

  estimateRemaining =
    bfsFilled: state:
    builtins.foldl' (
      acc: state:
      let
        row = builtins.head state;
        col = builtins.elemAt state 1;
        dist = builtins.elemAt (builtins.elemAt bfsFilled row) col;
      in
      if dist > acc then dist else acc
    ) 0 state;

  getNewState = grid: bfsFilled: stateAndDist: dRow: dCol: rec {
    state = builtins.map (
      rowCol:
      let
        row = dRow + (builtins.head rowCol);
        col = dCol + (builtins.elemAt rowCol 1);
        newCell = (builtins.elemAt (builtins.elemAt grid row) col);
      in
      if newCell == "#" then
        rowCol
      else
        [
          row
          col
        ]
    ) stateAndDist.state;
    key = builtins.map builtins.toString (lib.flatten state);
    keyStr = lib.concatStringsSep " " key;
    dist = stateAndDist.dist + 1;
    est = dist + estimateRemaining bfsFilled state;
  };

  getNewStates =
    grid: bfsFilled: stateAndDist:
    builtins.map
      (
        dRowDCol:
        getNewState grid bfsFilled stateAndDist (builtins.head dRowDCol) (builtins.elemAt dRowDCol 1)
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

  solveGrid =
    grid: bfsFilled: endStateKey: initState:
    builtins.foldl' (
      fullState: _:
      if fullState.ended then
        fullState
      else
        let
          states = fullState.states;
          pending = fullState.pending;
          lowestEst = fullState.lowestEst;

          lowestEstStr = builtins.toString lowestEst;
          resolved =
            builtins.foldl'
              (
                {
                  states,
                  pending,
                  ended,
                }@acc:
                stateAndDist:
                if ended || getKeyValue states stateAndDist.key != null then
                  acc
                else
                  let
                    newStates = insertKeyValue states stateAndDist.key stateAndDist.dist;

                    newPendingStates = builtins.filter (state: getKeyValue states state.key == null) (
                      getNewStates grid bfsFilled stateAndDist
                    );

                    newPending = builtins.foldl' (
                      pending: state:
                      let
                        bucket = (pending.${toString state.est} or { }) // {
                          ${state.keyStr} = state;
                        };
                      in
                      # force the bucket
                      builtins.seq bucket (
                        pending
                        // {
                          ${toString state.est} = bucket;
                        }
                      )
                    ) pending newPendingStates;

                    output = {
                      states = newStates;
                      pending = newPending;
                      ended = if stateAndDist.key == endStateKey then true else false;
                    };
                  in
                  # force-evaluate the newStates and newPending now so they don't overflow the stack
                  builtins.seq newStates (builtins.seq newPending (builtins.seq output.ended output))
              )
              {
                inherit states;
                pending = { };
                ended = false;
              }
              (builtins.attrValues pending.${lowestEstStr});

          pendingNoLowestEst = builtins.removeAttrs pending [ "${lowestEstStr}" ];
          pendingMerged = builtins.foldl' (
            pending: key:
            let
              bucket = (pending.${key} or { }) // resolved.pending.${key};
            in
            builtins.seq bucket (pending // { ${key} = bucket; })
          ) pendingNoLowestEst (builtins.attrNames resolved.pending);

          guessLowestEst =
            guess: if pendingMerged ? ${builtins.toString guess} then guess else guessLowestEst (guess + 1);

          output = {
            inherit (resolved) states ended;
            lowestEst = guessLowestEst lowestEst;
            pending = pendingMerged;
          };
        in
        # force evaluate every carried-over output field
        builtins.seq output.states (
          builtins.seq output.ended (builtins.seq output.pending (builtins.seq output.lowestEst output))
        )
    ) initState (lib.replicate 5000 0);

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
              key = [
                "${builtins.toString row}"
                "${builtins.toString col}"
              ];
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
        }:
        if pending == [ ] then
          dists
        else
          inner (
            # operate on all pending tiles in one pass
            builtins.foldl'
              (
                {
                  dists,
                  pending,
                }@acc:
                pendingCell:
                if getKeyValue dists pendingCell.key != null then
                  acc
                else
                  let
                    newDists = insertKeyValue dists pendingCell.key pendingCell.dist;
                    newPending = pending ++ (getNewPending grid pendingCell);
                  in
                  {
                    dists = newDists;
                    pending = newPending;
                  }
              )
              {
                inherit dists;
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

      initialState = builtins.foldl' (
        acc: rowIdx:
        acc
        ++
          (builtins.foldl' (
            acc: colIdx:
            let
              elem = (builtins.elemAt (builtins.elemAt grid rowIdx) colIdx);
            in
            if elem == "@" then
              acc
              ++ [
                [
                  rowIdx
                  colIdx
                ]
              ]
            else
              acc
          ))
            [ ]
            (builtins.genList lib.id width)
      ) [ ] (builtins.genList lib.id height);
      initialStateKey = builtins.map builtins.toString (lib.flatten initialState);
      initialStateKeyStr = lib.concatStringsSep " " initialStateKey;

      endState = builtins.foldl' (
        acc: rowIdx:
        acc
        ++
          (builtins.foldl' (
            acc: colIdx:
            let
              elem = (builtins.elemAt (builtins.elemAt grid rowIdx) colIdx);
            in
            if elem == "S" then
              acc
              ++ [
                [
                  rowIdx
                  colIdx
                ]
              ]
            else
              acc
          ))
            [ ]
            (builtins.genList lib.id width)
      ) [ ] (builtins.genList lib.id height);
      endStateKey = builtins.map builtins.toString (lib.flatten endState);

      initialPending = builtins.concatMap (
        rowIdx:
        builtins.concatMap (
          colIdx:
          let
            elem = (builtins.elemAt (builtins.elemAt grid rowIdx) colIdx);
          in
          if elem == "S" then
            [
              {
                cell = elem;
                row = rowIdx;
                col = colIdx;
                dist = 0;
                key = [
                  "${builtins.toString rowIdx}"
                  "${builtins.toString colIdx}"
                ];
              }
            ]
          else
            [ ]
        ) (builtins.genList lib.id width)
      ) (builtins.genList lib.id height);

      filled = fillGrid grid {
        dists = { };
        pending = initialPending;
      };

      bfsFilled = builtins.genList (
        row:
        builtins.genList (
          col:
          getKeyValue filled [
            "${builtins.toString row}"
            "${builtins.toString col}"
          ]
        ) width
      ) height;
    in
    builtins.deepSeq bfsFilled (
      getKeyValue
        (solveGrid grid bfsFilled endStateKey {
          states = { };
          pending = {
            "0" = {
              ${initialStateKeyStr} = {
                state = initialState;
                dist = 0;
                key = initialStateKey;
                keyStr = initialStateKeyStr;
                est = estimateRemaining bfsFilled initialState;
              };
            };
          };
          ended = false;
          lowestEst = 0;
        }).states
        endStateKey
    );
in
builtins.foldl' (acc: case: acc * (solveCase case)) 1 cases
