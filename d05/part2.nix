{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = lib.splitString " " (lib.removeSuffix "\n" (builtins.readFile inPath));

  ops = rec {
    app = a: curr: curr * 10 + a;
    mul = a: builtins.mul a;
    fdiv = a: curr: curr / a;
    rep =
      a: b: curr:
      lib.toIntBase10 (
        builtins.replaceStrings [ (builtins.toString a) ] [ (builtins.toString b) ] (builtins.toString curr)
      );
    oct =
      curr:
      lib.toIntBase10 (lib.concatStrings (builtins.map builtins.toString (lib.toBaseDigits 8 curr)));
    bksp = fdiv 10;
  };

  parseOp =
    op:
    if op == "[oct]" then
      ops.oct
    else if op == "[bksp]" then
      ops.bksp
    else
      let
        matchPart = lib.removePrefix "[" (lib.removeSuffix "]" op);
        setA = builtins.match "([0-9]+)" matchPart;
      in
      if !(builtins.isNull setA) then
        ops.app (lib.toIntBase10 (builtins.elemAt setA 0))
      else
        let
          mulA = builtins.match "\\*([0-9]+)" matchPart;
        in
        if !(builtins.isNull mulA) then
          ops.mul (lib.toIntBase10 (builtins.elemAt mulA 0))
        else
          let
            fdivA = builtins.match "/([0-9]+)" matchPart;
          in
          if !(builtins.isNull fdivA) then
            ops.fdiv (lib.toIntBase10 (builtins.elemAt fdivA 0))
          else
            let
              repAB = builtins.match "([0-9]+)->([0-9]+)" matchPart;
            in
            if !(builtins.isNull repAB) then
              let
                repA = builtins.elemAt repAB 0;
                repB = builtins.elemAt repAB 1;
              in
              ops.rep (lib.toIntBase10 repA) (lib.toIntBase10 repB)
            else
              null;

  availableOps = builtins.map parseOp input;

  recur =
    found: pending:
    if pending == { } then
      found
    else
      let
        pendingInts = builtins.map lib.toIntBase10 (builtins.attrNames pending);
        next = lib.mergeAttrsList (
          lib.flatten (
            builtins.map (
              num:
              builtins.map (
                op:
                let
                  finNum = op num;
                in
                if finNum >= 10000 then
                  { }
                else
                  {
                    "${builtins.toString (op num)}" = true;
                  }
              ) availableOps
            ) pendingInts
          )
        );
        alreadyFound = builtins.intersectAttrs found next;
        nextPending = builtins.removeAttrs next (builtins.attrNames alreadyFound);
      in
      recur (found // next) nextPending;
in
builtins.foldl' (acc: curr: acc + lib.toIntBase10 curr) 0 (
  builtins.attrNames (recur { } { "0" = true; })
)
