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

  dc1 = builtins.elemAt distFromCorners 0;
  dc2 = builtins.elemAt distFromCorners 1;
  dc3 = builtins.elemAt distFromCorners 2;
in
builtins.head (
  builtins.filter (n: dc1.${n} == dc2.${n} && dc1.${n} == dc3.${n}) (builtins.attrNames adjList)
)
