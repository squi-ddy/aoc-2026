{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath));

  target = "X";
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
                    x =
                      (if builtins.elemAt isFromMatch 1 == "+" then 1 else -1)
                      * lib.toIntBase10 (builtins.elemAt isFromMatch 2);
                    y =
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

  # make sure target is always the last one
  nodes = (builtins.filter (n: n != target) (builtins.attrNames instsAndNodes.nodes)) ++ [ target ];

  # assign each node an index in the matrix
  matrixIdxs = lib.mergeAttrsList (lib.imap0 (i: node: { ${node} = i; }) nodes);

  # generate the gaussian elim matrix
  # the coords are independent,
  # which means we can solve 2 smaller matrices
  matrix =
    coord:
    builtins.map (
      inst:
      if inst.type == "at" then
        builtins.genList (
          i:
          if i == matrixIdxs.${inst.node} then
            1
          else if i == n then
            inst.${coord}
          else
            0
        ) (n + 1)
      else if inst.type == "rel" then
        # xto - xfrom = x
        builtins.genList (
          i:
          if i == matrixIdxs.${inst.from} then
            -1
          else if i == matrixIdxs.${inst.to} then
            1
          else if i == n then
            inst.${coord}
          else
            0
        ) (n + 1)
      else
        # xa + xb - 2 xmid = 0
        builtins.genList (
          i:
          if (i == matrixIdxs.${inst.a} || i == matrixIdxs.${inst.b}) then
            1
          else if i == matrixIdxs.${inst.mid} then
            -2
          else
            0
        ) (n + 1)
    ) instsAndNodes.insts;

  gcd =
    a: b:
    if a == b then
      a
    else if a > b then
      gcd (a - b) b
    else
      gcd a (b - a);

  rowSub =
    rowA: rowB: valA: valB:
    let
      absA = if valA < 0 then -valA else valA;
      absB = if valB < 0 then -valB else valB;
      gcdV = gcd absA absB;
      smallA = valA / gcdV;
      smallB = valB / gcdV;
    in
    builtins.genList (i: (builtins.elemAt rowA i) * smallB - (builtins.elemAt rowB i) * smallA) (n + 1);

  rowMul = row: mul: builtins.map (builtins.mul mul) row;

  elimCol =
    matrix: col:
    builtins.foldl'
      (
        state: row:
        let
          rowColVal = builtins.elemAt row col;
        in
        if rowColVal != 0 then
          if state.row == null then
            {
              inherit row rowColVal;
              inherit (state) matrix;
            }
          else
            {
              inherit (state) row rowColVal;
              matrix = state.matrix ++ [ (rowSub row state.row rowColVal state.rowColVal) ];
            }
        else
          {
            inherit (state) row rowColVal;
            matrix = state.matrix ++ [ row ];
          }
      )
      {
        matrix = [ ];
        row = null;
        rowColVal = null;
      }
      matrix;

  eliminated =
    coord:
    builtins.foldl'
      (
        state: col:
        let
          nextElim = elimCol state.matrix col;
        in
        {
          matrix = nextElim.matrix;
          out = state.out ++ [ (if nextElim.row == null then lib.replicate 0 (n + 1) else nextElim.row) ];
        }
      )
      {
        matrix = matrix coord;
        out = [ ];
      }
      (builtins.genList lib.id n);

  # because of our ordering, the target is now always in reduced form :)
  targetPosXRow = builtins.elemAt (eliminated "x").out (n - 1);
  targetPosYRow = builtins.elemAt (eliminated "y").out (n - 1);

  targetPosX = (builtins.elemAt targetPosXRow n) / (builtins.elemAt targetPosXRow (n - 1));
  targetPosY = (builtins.elemAt targetPosYRow n) / (builtins.elemAt targetPosYRow (n - 1));
in
"${builtins.toString targetPosX},${builtins.toString targetPosY}"
