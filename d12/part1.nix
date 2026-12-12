{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  grids = lib.mergeAttrsList (
    builtins.map (
      case:
      let
        caseSplit = lib.splitString "\n\n" case;
        letter = builtins.head (builtins.match "Room \"([A-Za-z0-9])\":" (builtins.head caseSplit));
        recurGrid = builtins.map lib.stringToCharacters (
          lib.splitString "\n" (builtins.elemAt caseSplit 1)
        );
      in
      {
        ${letter} = {
          inherit letter recurGrid;
          recurGridLeftEdge = builtins.genList (i: builtins.head (builtins.elemAt recurGrid i)) (
            builtins.length recurGrid
          );
          recurGridRightEdge = builtins.genList (
            i: builtins.elemAt (builtins.elemAt recurGrid i) ((builtins.length recurGrid) - 1)
          ) (builtins.length recurGrid);
          recurGridTopEdge = builtins.head recurGrid;
          recurGridBottomEdge = builtins.elemAt recurGrid ((builtins.length recurGrid) - 1);
          mundaneGrid = builtins.map lib.stringToCharacters (
            lib.splitString "\n" (builtins.elemAt caseSplit 2)
          );
        };
      }
    ) (lib.splitString "\n\n\n" (lib.removeSuffix "\n" (builtins.readFile inPath)))
  );

  n = builtins.length (builtins.head (builtins.attrValues grids)).mundaneGrid;
  nPowers =
    (builtins.foldl'
      (state: _: {
        out = state.out ++ [ state.curr ];
        curr = n * state.curr;
      })
      {
        out = [ ];
        curr = 1;
      }
      (lib.replicate 10 0)
    ).out;

  # priority queue (leftist heap)
  pq = rec {
    rank = h: if h == null then 0 else h.rank;

    makeT =
      x: a: b:
      if rank a >= rank b then
        {
          val = x;
          left = a;
          right = b;
          rank = rank b + 1;
        }
      else
        {
          val = x;
          left = b;
          right = a;
          rank = rank a + 1;
        };

    merge =
      h1: h2:
      if h1 == null then
        h2
      else if h2 == null then
        h1
      else if h1.val.dist <= h2.val.dist then
        makeT h1.val h1.left (merge h1.right h2)
      else
        makeT h2.val h2.left (merge h1 h2.right);

    insert =
      x: h:
      merge {
        val = x;
        left = null;
        right = null;
        rank = 1;
      } h;
    findMin = h: if h == null then null else h.val;
    deleteMin = h: if h == null then null else merge h.left h.right;
  };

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

  removeNonNullOrEmptyAttrs =
    set:
    lib.mergeAttrsList (
      builtins.map (name: { ${name} = set.${name}; }) (
        builtins.filter (name: set.${name} != null && set.${name} != { }) (builtins.attrNames set)
      )
    );
  selectNonNullOrEmptyAttrs =
    set: attrNames:
    lib.mergeAttrsList (
      builtins.map (name: { ${name} = set.${name}; }) (
        builtins.filter (name: set ? ${name} && set.${name} != null && set.${name} != { }) attrNames
      )
    );

  getNewPending =
    grid: n: cell:
    builtins.concatMap
      (
        dRowDCol:
        let
          row = cell.row + (builtins.head dRowDCol);
          col = cell.col + (builtins.elemAt dRowDCol 1);
          newCell = (builtins.elemAt (builtins.elemAt grid row) col);
        in
        if row >= 0 && row < n && col >= 0 && col < n && newCell != "#" then
          [
            {
              inherit row col;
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
    grid: n:
    let
      getNewPendingFilled = getNewPending grid n;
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
                    newPending = pending ++ (getNewPendingFilled pendingCell);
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

  getNewDijkstraPQ =
    adjList: prioQueueInit: cell:
    builtins.foldl' (
      prioQueue: newCell:
      pq.insert {
        cell = newCell;
        dist = cell.dist + adjList.${cell.cell}.${newCell};
      } prioQueue
    ) prioQueueInit (builtins.attrNames adjList.${cell.cell});

  dijkstraFill =
    adjList:
    let
      getNewDijkstraPQFilled = getNewDijkstraPQ adjList;
      inner =
        {
          dists,
          prioQueue,
        }:
        if prioQueue == null then
          dists
        else
          inner (
            let
              cell = pq.findMin prioQueue;
              prioQueueTopDel = pq.deleteMin prioQueue;
            in
            if dists ? ${cell.cell} then
              {
                inherit dists;
                prioQueue = prioQueueTopDel;
              }
            else
              let
                newDists = dists // {
                  ${cell.cell} = cell.dist;
                };
                newPrioQueue = getNewDijkstraPQFilled prioQueueTopDel cell;
              in
              {
                dists = newDists;
                prioQueue = newPrioQueue;
              }
          );
    in
    inner;

  getCornerDists =
    grid:
    let
      end = n - 1;
      mid = n / 2;

      endStr = builtins.toString end;
      midStr = builtins.toString mid;

      left = {
        row = mid;
        col = 0;
        dist = 0;
        key = [
          midStr
          "0"
        ];
      };
      right = {
        row = mid;
        col = end;
        dist = 0;
        key = [
          midStr
          endStr
        ];
      };
      top = {
        row = 0;
        col = mid;
        dist = 0;
        key = [
          "0"
          midStr
        ];
      };
      bottom = {
        row = end;
        col = mid;
        dist = 0;
        key = [
          endStr
          midStr
        ];
      };

      fromLeft = fillGrid grid n {
        dists = { };
        pending = [
          left
        ];
      };
      fromRight = fillGrid grid n {
        dists = { };
        pending = [
          right
        ];
      };
      fromTop = fillGrid grid n {
        dists = { };
        pending = [
          top
        ];
      };

      leftAttrs = removeNonNullOrEmptyAttrs {
        "1" = getKeyValue fromLeft right.key;
        "2" = getKeyValue fromLeft top.key;
        "3" = getKeyValue fromLeft bottom.key;
      };

      rightAttrs = removeNonNullOrEmptyAttrs {
        "0" = getKeyValue fromLeft right.key;
        "2" = getKeyValue fromRight top.key;
        "3" = getKeyValue fromRight bottom.key;
      };

      topAttrs = removeNonNullOrEmptyAttrs {
        "0" = getKeyValue fromLeft top.key;
        "1" = getKeyValue fromRight top.key;
        "3" = getKeyValue fromTop bottom.key;
      };

      bottomAttrs = removeNonNullOrEmptyAttrs {
        "0" = getKeyValue fromLeft bottom.key;
        "1" = getKeyValue fromRight bottom.key;
        "2" = getKeyValue fromTop bottom.key;
      };
    in
    removeNonNullOrEmptyAttrs {
      "0" = leftAttrs;
      "1" = rightAttrs;
      "2" = topAttrs;
      "3" = bottomAttrs;
    };

  baseGraphs = lib.mergeAttrsList (
    builtins.map (grid: {
      ${grid.letter} = rec {
        cornerDists = getCornerDists grid.mundaneGrid;
        edges = {
          left = if cornerDists ? "0" then { "0" = 0; } else { };
          right = if cornerDists ? "1" then { "0" = 0; } else { };
          top = if cornerDists ? "2" then { "0" = 0; } else { };
          bottom = if cornerDists ? "3" then { "0" = 0; } else { };
        };
      };
    }) (builtins.attrValues grids)
  );

  constructGraph =
    level: graphs: recurGrid:
    let
      # first, combine all the adjacency lists into 1 graph
      mergedAdjList = lib.mergeAttrsList (
        lib.flatten (
          builtins.genList (
            idx:
            let
              row = idx / n;
              col = idx - row * n;
              recurVal = builtins.elemAt (builtins.elemAt recurGrid row) col;
              idxStr = builtins.toString idx;
            in
            builtins.map (A: {
              "${idxStr} ${A}" = lib.mergeAttrsList (
                builtins.map (B: {
                  "${idxStr} ${B}" = graphs.${recurVal}.cornerDists.${A}.${B};
                }) (builtins.attrNames graphs.${recurVal}.cornerDists.${A})
              );
            }) (builtins.attrNames graphs.${recurVal}.cornerDists)
          ) (n * n)
        )
      );

      edgeMult = builtins.elemAt nPowers level;
      edgeMultNew = builtins.elemAt nPowers (level + 1);

      # now, link the edge nodes
      adjListWithEdges = builtins.foldl' (
        adjList: idx:
        let
          row = idx / n;
          col = idx - row * n;
          currVal = builtins.elemAt (builtins.elemAt recurGrid row) col;
          leftVal = if col > 0 then builtins.elemAt (builtins.elemAt recurGrid row) (col - 1) else null;
          topVal = if row > 0 then builtins.elemAt (builtins.elemAt recurGrid (row - 1)) col else null;

          adjAfterLeft =
            if leftVal != null then
              let
                openRightEdges = graphs.${leftVal}.edges.right;
                openLeftEdges = graphs.${currVal}.edges.left;
                bothOpenEdges = builtins.intersectAttrs openLeftEdges openRightEdges;
              in
              builtins.foldl' (
                adjList: edgeNum:
                insertKeyValue
                  (insertKeyValue adjList [
                    "${builtins.toString idx} ${builtins.toString edgeNum}"
                    "${builtins.toString (idx - 1)} ${builtins.toString (edgeNum + edgeMult)}"
                  ] 1)
                  [
                    "${builtins.toString (idx - 1)} ${builtins.toString (edgeNum + edgeMult)}"
                    "${builtins.toString idx} ${builtins.toString edgeNum}"
                  ]
                  1
              ) adjList (builtins.attrValues bothOpenEdges)
            else
              adjList;
        in
        if topVal != null then
          let
            openBottomEdges = graphs.${topVal}.edges.bottom;
            openTopEdges = graphs.${currVal}.edges.top;
            bothOpenEdges = builtins.intersectAttrs openTopEdges openBottomEdges;
          in
          builtins.foldl' (
            adjList: edgeNum:
            insertKeyValue
              (insertKeyValue adjList [
                "${builtins.toString idx} ${builtins.toString (edgeNum + 2 * edgeMult)}"
                "${builtins.toString (idx - n)} ${builtins.toString (edgeNum + 3 * edgeMult)}"
              ] 1)
              [
                "${builtins.toString (idx - n)} ${builtins.toString (edgeNum + 3 * edgeMult)}"
                "${builtins.toString idx} ${builtins.toString (edgeNum + 2 * edgeMult)}"
              ]
              1
          ) adjAfterLeft (builtins.attrValues bothOpenEdges)
        else
          adjAfterLeft
      ) mergedAdjList (builtins.genList lib.id (n * n));

      # open edges
      openLeftEdgeNodes = builtins.concatMap (
        row:
        let
          currVal = builtins.head (builtins.elemAt recurGrid row);
        in
        builtins.map (edge: "${builtins.toString (n * row)} ${builtins.toString edge}") (
          builtins.attrValues graphs.${currVal}.edges.left
        )
      ) (builtins.genList lib.id n);
      openRightEdgeNodes = builtins.concatMap (
        row:
        let
          currVal = builtins.elemAt (builtins.elemAt recurGrid row) (n - 1);
        in
        builtins.map (
          edge: "${builtins.toString (n * row + n - 1)} ${builtins.toString (edge + edgeMult)}"
        ) (builtins.attrValues graphs.${currVal}.edges.right)
      ) (builtins.genList lib.id n);
      openTopEdgeNodes = builtins.concatMap (
        col:
        let
          currVal = builtins.elemAt (builtins.head recurGrid) col;
        in
        builtins.map (edge: "${builtins.toString col} ${builtins.toString (edge + 2 * edgeMult)}") (
          builtins.attrValues graphs.${currVal}.edges.top
        )
      ) (builtins.genList lib.id n);
      openBottomEdgeNodes = builtins.concatMap (
        col:
        let
          currVal = builtins.elemAt (builtins.elemAt recurGrid (n - 1)) col;
        in
        builtins.map (
          edge: "${builtins.toString (n * n - n + col)} ${builtins.toString (edge + 3 * edgeMult)}"
        ) (builtins.attrValues graphs.${currVal}.edges.bottom)
      ) (builtins.genList lib.id n);
      openEdgeNodes = openLeftEdgeNodes ++ openRightEdgeNodes ++ openTopEdgeNodes ++ openBottomEdgeNodes;

      edgeOnlyAdjList = removeNonNullOrEmptyAttrs (
        lib.mergeAttrsList (
          builtins.map (edge: {
            ${edge} = selectNonNullOrEmptyAttrs (builtins.removeAttrs (dijkstraFill adjListWithEdges {
              dists = { };
              prioQueue = pq.insert {
                cell = edge;
                dist = 0;
              } null;
            }) [ edge ]) openEdgeNodes;
          }) openEdgeNodes
        )
      );

      leftEdgeNodeMapping = lib.mergeAttrsList (
        builtins.concatMap (
          row:
          let
            currVal = builtins.head (builtins.elemAt recurGrid row);
          in
          builtins.map
            (edge: {
              "${builtins.toString (n * row)} ${builtins.toString edge}" = {
                node = "${builtins.toString (row * edgeMult)}";
                num = row * edgeMult;
              };
            })
            (
              builtins.filter (
                edge: edgeOnlyAdjList ? "${builtins.toString (n * row)} ${builtins.toString edge}"
              ) (builtins.attrValues graphs.${currVal}.edges.left)
            )
        ) (builtins.genList lib.id n)
      );
      rightEdgeNodeMapping = lib.mergeAttrsList (
        builtins.concatMap (
          row:
          let
            currVal = builtins.elemAt (builtins.elemAt recurGrid row) (n - 1);
          in
          builtins.map
            (edge: {
              "${builtins.toString (n * row + n - 1)} ${builtins.toString (edge + edgeMult)}" = {
                node = "${builtins.toString (edgeMultNew + row * edgeMult)}";
                num = row * edgeMult;
              };
            })
            (
              builtins.filter (
                edge:
                edgeOnlyAdjList ? "${builtins.toString (n * row + n - 1)} ${builtins.toString (edge + edgeMult)}"
              ) (builtins.attrValues graphs.${currVal}.edges.right)
            )
        ) (builtins.genList lib.id n)
      );
      topEdgeNodeMapping = lib.mergeAttrsList (
        builtins.concatMap (
          col:
          let
            currVal = builtins.elemAt (builtins.head recurGrid) col;
          in
          builtins.map
            (edge: {
              "${builtins.toString col} ${builtins.toString (edge + 2 * edgeMult)}" = {
                node = "${builtins.toString (2 * edgeMultNew + col * edgeMult)}";
                num = col * edgeMult;
              };
            })
            (
              builtins.filter (
                edge: edgeOnlyAdjList ? "${builtins.toString col} ${builtins.toString (edge + 2 * edgeMult)}"
              ) (builtins.attrValues graphs.${currVal}.edges.top)
            )
        ) (builtins.genList lib.id n)
      );
      bottomEdgeNodeMapping = lib.mergeAttrsList (
        builtins.concatMap (
          col:
          let
            currVal = builtins.elemAt (builtins.elemAt recurGrid (n - 1)) col;
          in
          builtins.map
            (edge: {
              "${builtins.toString (n * n - n + col)} ${builtins.toString (edge + 3 * edgeMult)}" = {
                node = "${builtins.toString (3 * edgeMultNew + col * edgeMult)}";
                num = col * edgeMult;
              };
            })
            (
              builtins.filter (
                edge:
                edgeOnlyAdjList
                  ? "${builtins.toString (n * n - n + col)} ${builtins.toString (edge + 3 * edgeMult)}"
              ) (builtins.attrValues graphs.${currVal}.edges.bottom)
            )
        ) (builtins.genList lib.id n)
      );
      edgeNodeMapping = lib.mergeAttrsList [
        leftEdgeNodeMapping
        rightEdgeNodeMapping
        topEdgeNodeMapping
        bottomEdgeNodeMapping
      ];

      edgeOnlyAdjListMapped = lib.mergeAttrsList (
        builtins.map (A: {
          ${edgeNodeMapping.${A}.node} = lib.mergeAttrsList (
            builtins.map (B: { ${edgeNodeMapping.${B}.node} = edgeOnlyAdjList.${A}.${B}; }) (
              builtins.attrNames edgeOnlyAdjList.${A}
            )
          );
        }) (builtins.attrNames edgeOnlyAdjList)
      );
      edges = {
        left = lib.mergeAttrsList (
          builtins.map (edge: { ${builtins.toString edge.num} = edge.num; }) (
            builtins.attrValues leftEdgeNodeMapping
          )
        );
        right = lib.mergeAttrsList (
          builtins.map (edge: { ${builtins.toString edge.num} = edge.num; }) (
            builtins.attrValues rightEdgeNodeMapping
          )
        );
        top = lib.mergeAttrsList (
          builtins.map (edge: { ${builtins.toString edge.num} = edge.num; }) (
            builtins.attrValues topEdgeNodeMapping
          )
        );
        bottom = lib.mergeAttrsList (
          builtins.map (edge: { ${builtins.toString edge.num} = edge.num; }) (
            builtins.attrValues bottomEdgeNodeMapping
          )
        );
      };
    in
    {
      cornerDists = edgeOnlyAdjListMapped;
      inherit edges;
    };

  adjListTAfter8 =
    (builtins.foldl' (
      graphs: i:
      lib.mergeAttrsList (
        builtins.map (letter: {
          ${letter} = constructGraph i graphs grids.${letter}.recurGrid;
        }) (builtins.attrNames grids)
      )
    ) baseGraphs (builtins.genList lib.id 9))."T";
  nPowerAfter8 = builtins.elemAt nPowers 9;
in
builtins.foldl' (
  acc: AStr:
  let
    minDist = builtins.foldl' (
      acc: B:
      let
        dist = getKeyValue adjListTAfter8.cornerDists [
          AStr
          (builtins.toString (B + nPowerAfter8))
        ];
      in
      if dist == null then
        acc
      else if acc == 0 then
        dist
      else
        lib.min acc dist
    ) 0 (builtins.attrValues adjListTAfter8.edges.right);
  in
  if minDist == 0 then
    acc
  else if acc == 0 then
    minDist
  else
    lib.min acc minDist
) 0 (builtins.attrNames adjListTAfter8.edges.left)
