{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath));

  # true coords of node 1 and 2. 3 isn't necessary.
  true1 = {
    x = 47;
    y = 30;
  };
  true2 = {
    x = 29;
    y = 59;
  };
  target = "2026";

  adjListUnmerged = builtins.map (
    edgeDef:
    let
      splitDef = lib.splitString "-" edgeDef;
      from = builtins.head splitDef;
      tos = lib.splitString "," (builtins.elemAt splitDef 1);
    in
    lib.mergeAttrsList ([ { ${from} = tos; } ] ++ (builtins.map (to: { ${to} = [ from ]; }) tos))
  ) input;
  mergeAttrsConcatValues =
    set1: set2:
    builtins.foldl' (
      set: key: if set1 ? ${key} then set // { ${key} = set.${key} ++ set2.${key}; } else set
    ) (set2 // set1) (builtins.attrNames set2);
  adjList = builtins.foldl' mergeAttrsConcatValues { } adjListUnmerged;

  corners = builtins.tail (
    builtins.filter (key: builtins.length adjList.${key} == 2) (builtins.attrNames adjList)
  );

  ffDist =
    dists: currDist: next:
    if next == { } then
      dists
    else
      let
        newDists = builtins.foldl' (acc: node: acc // { ${node} = currDist; }) dists (
          builtins.attrNames next
        );
        newNextList = lib.mergeAttrsList (
          builtins.map (
            node1:
            builtins.foldl' (
              acc: node2: if newDists ? ${node2} then acc else acc // { ${node2} = true; }
            ) { } adjList.${node1}
          ) (builtins.attrNames next)
        );
      in
      ffDist newDists (currDist + 1) newNextList;

  distFromCorners = builtins.map (corner: ffDist { } 0 { ${corner} = true; }) corners;

  dc = builtins.elemAt distFromCorners;

  origin =
    let
      n1 = builtins.elemAt corners 1;
      n2 = builtins.elemAt corners 2;
      d0 = dc 0;
      d01 = d0.${n1};
      d02 = d0.${n2};
    in
    if d01 == d02 then
      0
    else if d02 > d01 then
      1
    else
      2;

  originDists = builtins.map (corner: (dc origin).${corner}) corners;
  sideLen = (builtins.foldl' builtins.add 0 originDists) / 2;
  adjCorners = builtins.filter (corner: corner != origin) [
    0
    1
    2
  ];
  adjCornerX = builtins.head adjCorners;
  adjCornerY = builtins.elemAt adjCorners 1;

  coordsTemp =
    n:
    let
      originDist = (dc 0).${n};
      xCornerDist = (dc adjCornerX).${n};
      yCornerDist = (dc adjCornerY).${n};
    in
    {
      c1 = ((originDist + xCornerDist - sideLen) / 2);
      c2 = ((originDist + yCornerDist - sideLen) / 2);
    };

  n1TempCoords = coordsTemp "1";
  n2TempCoords = coordsTemp "2";

  dx = true1.x - true2.x;
  dy = true1.y - true2.y;

  coordArrangement =
    if n1TempCoords.c1 - n2TempCoords.c1 == dx || n1TempCoords.c1 - n2TempCoords.c1 == -dx then
      {
        x = "c1";
        y = "c2";
      }
    else
      {
        x = "c2";
        y = "c1";
      };

  coordMap = rec {
    x = coordArrangement.x;
    y = coordArrangement.y;
    xMul = if n1TempCoords.${x} - n2TempCoords.${x} == dx then 1 else -1;
    yMul = if n1TempCoords.${y} - n2TempCoords.${y} == dy then 1 else -1;
    originX = true1.x - xMul * n1TempCoords.${x};
    originY = true1.y - yMul * n1TempCoords.${y};
  };

  coords =
    n:
    let
      unmapped = coordsTemp n;
    in
    [
      (coordMap.originX + coordMap.xMul * unmapped.${coordMap.x})
      (coordMap.originY + coordMap.yMul * unmapped.${coordMap.y})
    ];
in
lib.concatStringsSep "," (builtins.map builtins.toString (coords target))
