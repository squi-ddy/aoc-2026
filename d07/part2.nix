{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath));

  instsAndNodes =
    builtins.foldl'
      (acc: next: {
        insts = (acc.insts or [ ]) ++ next.insts;
        nodes = (acc.nodes or { }) // next.nodes;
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

  n = builtins.length (builtins.attrNames instsAndNodes.nodes);

  # assign each node an index in the matrix
  matrixIdxs = lib.mergeAttrsList (
    lib.imap0 (i: node: { ${node} = 2 * i; }) (builtins.attrNames instsAndNodes.nodes)
  );

  # generate the gaussian elim matrix
  matrix = builtins.concatMap (
    inst:
    if inst.type == "at" then
      [
        # x
        (builtins.genList (
          i:
          if i == matrixIdxs.${inst.node} then
            1.0
          else if i == n then
            inst.x
          else
            0.0
        ) (n + 1))
        # y
        (builtins.genList (
          i:
          if i == matrixIdxs.${inst.node} + 1 then
            1.0
          else if i == n then
            inst.y
          else
            0.0
        ) (n + 1))
      ]
    else if inst.type == "rel" then
      [
        # xto - xfrom = rx
        (builtins.genList (
          i:
          if i == matrixIdxs.${inst.from} then
            -1.0
          else if i == matrixIdxs.${inst.to} then
            1.0
          else if i == n then
            inst.rx
          else
            0.0
        ) (n + 1))
        # yto - yfrom = ry
        (builtins.genList (
          i:
          if i == matrixIdxs.${inst.from} + 1 then
            -1.0
          else if i == matrixIdxs.${inst.to} + 1 then
            1.0
          else if i == n then
            inst.ry
          else
            0.0
        ) (n + 1))
      ]
    else
      [
        # xa + xb - 2 xmid = 0
        (builtins.genList (
          i:
          if (i == matrixIdxs.${inst.a} || i == matrixIdxs.${inst.b}) then
            1.0
          else if i == matrixIdxs.${inst.mid} then
            -2.0
          else
            0.0
        ) (n + 1))
        # ya + yb - 2 ymid = 0
        (builtins.genList (
          i:
          if (i == matrixIdxs.${inst.a} + 1 || i == matrixIdxs.${inst.b} + 1) then
            1.0
          else if i == matrixIdxs.${inst.mid} + 1 then
            -2.0
          else
            0.0
        ) (n + 1))
      ]
  ) instsAndNodes.insts;

  rowSub =
    rowA: rowB: mul:
    builtins.genList (i: (builtins.elemAt rowA i) - (builtins.elemAt rowB i) * mul) (n + 1);

  elimCol =
    matrix: col:
    builtins.foldl' (
      state: row:
      let
        rowColVal = builtins.elemAt row col;
      in
      if rowColVal != 0 then
        if (!state ? row) then
          {
            inherit row rowColVal;
            matrix = state.matrix ++ row;
          }
        else
          {
            inherit (state) row rowColVal;
            matrix = state.matrix ++ (rowSub row state.row (rowColVal / state.rowColVal));
          }
      else
        {
          inherit row rowColVal;
          matrix = state.matrix ++ row;
        }
    ) { matrix = [ ]; } matrix;

  builtins.foldl'
in
builtins.head matrix
