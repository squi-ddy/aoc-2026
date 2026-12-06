{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath));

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

  corners = builtins.filter (key: builtins.length adjList.${key} == 2) (builtins.attrNames adjList);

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

  originN = builtins.head corners;
  originDists = builtins.map (corner: (dc corner).${originN}) [
    0
    1
    2
    3
  ];
  sideLen = (builtins.foldl' builtins.add 0 originDists) / 4;
  adjCorners = builtins.filter (corner: (builtins.elemAt originDists corner) == sideLen) [
    1
    2
    3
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

  # "1" at 47,30
  # "2" at 29,59
  # "3" at 56,35

  # find the right arrangement
  n1TempCoords = coordsTemp "1";
  n2TempCoords = coordsTemp "2";
  n3TempCoords = coordsTemp "3";
  coordArrangement =
    if n1TempCoords.c1 - n2TempCoords.c1 == 47 - 29 || n1TempCoords.c1 - n2TempCoords.c1 == 29 - 47 then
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
    xMul = if n1TempCoords.${x} - n2TempCoords.${x} == 47 - 29 then 1 else -1;
    yMul = if n1TempCoords.${y} - n2TempCoords.${y} == 30 - 59 then 1 else -1;
    originX = 47 - xMul * n1TempCoords.${x};
    originY = 30 - yMul * n1TempCoords.${y};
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
lib.concatStringsSep "," (builtins.map builtins.toString (coords "2026"))
