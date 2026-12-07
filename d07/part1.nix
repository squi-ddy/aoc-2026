{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath));

  insts = lib.mergeAttrsList (
    builtins.map (
      inst:
      let
        isAtMatch = builtins.match "([A-Z]+) is at ([0-9]+),([0-9]+)" inst;
      in
      if isAtMatch != null then
        {
          ${builtins.head isAtMatch} = {
            type = "at";
            x = lib.toIntBase10 (builtins.elemAt isAtMatch 1);
            y = lib.toIntBase10 (builtins.elemAt isAtMatch 2);
          };
        }
      else
        let
          isFromMatch = builtins.match "([A-Z]+) is ([+-])([0-9]+),([+-])([0-9]+) from ([A-Z]+)" inst;
        in
        if isFromMatch != null then
          {
            ${builtins.head isFromMatch} = {
              type = "rel";
              rx =
                (if builtins.elemAt isFromMatch 1 == "+" then 1 else -1)
                * lib.toIntBase10 (builtins.elemAt isFromMatch 2);
              ry =
                (if builtins.elemAt isFromMatch 3 == "+" then 1 else -1)
                * lib.toIntBase10 (builtins.elemAt isFromMatch 4);
              from = builtins.elemAt isFromMatch 5;
            };
          }
        else
          let
            isBetweenMatch = builtins.match "([A-Z]+) is between ([A-Z]+) and ([A-Z]+)" inst;
          in
          {
            ${builtins.head isBetweenMatch} = {
              type = "between";
              a = builtins.elemAt isBetweenMatch 1;
              b = builtins.elemAt isBetweenMatch 2;
            };
          }

    ) input
  );

  positions =
    found: query:
    if found ? ${query} then
      found
    else if insts.${query}.type == "at" then
      found
      // {
        ${query} = {
          inherit (insts.${query}) x y;
        };
      }
    else if insts.${query}.type == "rel" then
      let
        foundWithDep = positions found insts.${query}.from;
        depPos = foundWithDep.${insts.${query}.from};
      in
      foundWithDep
      // {
        ${query} = {
          x = depPos.x + insts.${query}.rx;
          y = depPos.y + insts.${query}.ry;
        };
      }
    else
      let
        foundWithDepA = positions found insts.${query}.a;
        foundWithDepAB = positions foundWithDepA insts.${query}.b;
        depAPos = foundWithDepAB.${insts.${query}.a};
        depBPos = foundWithDepAB.${insts.${query}.b};
      in
      foundWithDepAB
      // {
        ${query} = {
          x = (depAPos.x + depBPos.x) / 2;
          y = (depAPos.y + depBPos.y) / 2;
        };
      };

  shovelPos = (positions { } "SHOVEL").SHOVEL;
in
"${builtins.toString shovelPos.x},${builtins.toString shovelPos.y}"
