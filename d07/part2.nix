{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath));

  instsAndNodes =
    builtins.foldl'
      (acc: next: {
        insts = (acc.insts or []) ++ next.insts;
        nodes = (acc.nodes or {}) // next.nodes;
      })
      { }
      (
        builtins.map (
          inst:
          let
            isAtMatch = builtins.match "([A-Z]+) is at ([0-9]+),([0-9]+)" inst;
          in
          if isAtMatch != null then
            {
              insts = [
                {
                  type = "at";
                  node = builtins.head isAtMatch;
                  x = lib.toIntBase10 (builtins.elemAt isAtMatch 1);
                  y = lib.toIntBase10 (builtins.elemAt isAtMatch 2);
                }
              ];
              nodes = {
                ${builtins.head isAtMatch} = true;
              };
            }
          else
            let
              isFromMatch = builtins.match "([A-Z]+) is ([+-])([0-9]+),([+-])([0-9]+) from ([A-Z]+)" inst;
            in
            if isFromMatch != null then
              {
                insts = [
                  {
                    type = "rel";
                    to = builtins.head isFromMatch;
                    rx =
                      (if builtins.elemAt isFromMatch 1 == "+" then 1 else -1)
                      * lib.toIntBase10 (builtins.elemAt isFromMatch 2);
                    ry =
                      (if builtins.elemAt isFromMatch 3 == "+" then 1 else -1)
                      * lib.toIntBase10 (builtins.elemAt isFromMatch 4);
                    from = builtins.elemAt isFromMatch 5;
                  }
                ];
                nodes = {
                  ${builtins.head isFromMatch} = true;
                  ${builtins.elemAt isFromMatch 5} = true;
                };
              }
            else
              let
                isBetweenMatch = builtins.match "([A-Z]+) is between ([A-Z]+) and ([A-Z]+)" inst;
                mid = builtins.head isBetweenMatch;
                a = builtins.elemAt isBetweenMatch 1;
                b = builtins.elemAt isBetweenMatch 2;
              in
              {
                insts = [
                  {
                    inherit a b mid;
                    type = "between";
                  }
                ];
                nodes = {
                  ${a} = true;
                  ${b} = true;
                  ${mid} = true;
                };
              }
        ) input
      );
in
instsAndNodes
