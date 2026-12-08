{ pkgs, inPath, ... }:
let
  lib = pkgs.lib;
  input = lib.splitString "\n" (lib.removeSuffix "\n" (builtins.readFile inPath));

  seed = lib.stringToCharacters (builtins.elemAt (lib.splitString ": " (builtins.elemAt input 0)) 1);
  passStart = lib.toIntBase10 (builtins.elemAt (lib.splitString ": " (builtins.elemAt input 1)) 1);
  passLen = lib.toIntBase10 (builtins.elemAt (lib.splitString ": " (builtins.elemAt input 2)) 1);
  passEnd = passStart + passLen;

  # just do the first append, it's a bit annoying
  seedFirst = seed ++ [ (builtins.head seed) ];
  bigStr = {
    string = [ seedFirst ];
    currLen = builtins.length seedFirst;
    currStrPtr = 0;
    currPtrInStr = 1;
    currExt = [ (builtins.head seed) ];
  };

  nextChar =
    bStr:
    let
      currStr = builtins.elemAt bStr.string bStr.currStrPtr;
    in
    if bStr.currPtrInStr < builtins.length currStr then
      {
        bigStr = bStr // {
          currPtrInStr = bStr.currPtrInStr + 1;
        };
        char = builtins.elemAt currStr bStr.currPtrInStr;
      }
    else
      {
        # take the head elem of the next string
        bigStr = bStr // {
          currStrPtr = bStr.currStrPtr + 1;
          currPtrInStr = 1;
        };
        char = builtins.head (builtins.elemAt bStr.string (bStr.currStrPtr + 1));
      };

  extendStr =
    bStr:
    let
      newChar1Out = nextChar bStr;
      newChar2Out = nextChar newChar1Out.bigStr;
      newBigStr = newChar2Out.bigStr;
      newExt = [
        newChar2Out.char
        newChar1Out.char
      ]
      ++ (builtins.genList (builtins.elemAt newBigStr.currExt) ((builtins.length newBigStr.currExt) - 1));
    in
    newBigStr
    // {
      string = newBigStr.string ++ [ newExt ];
      currLen = newBigStr.currLen + (builtins.length newExt);
      currExt = newExt;
    };

  extendToTarget =
    target:
    let
      inner = bStr: if bStr.currLen < passEnd then inner (extendStr bStr) else bStr;
    in
    inner;

  goToIdx =
    bStr: idx:
    bStr
    //
      builtins.foldl'
        (
          state: nextStr:
          if state ? currStrPtr then
            state
          else if state.len < (builtins.length nextStr) then
            {
              currStrPtr = state.idx;
              currPtrInStr = state.len;
            }
          else
            {
              len = state.len - (builtins.length nextStr);
              idx = state.idx + 1;
            }
        )
        {
          idx = 0;
          len = idx;
        }
        bStr.string;

  readyStr = goToIdx (extendToTarget passEnd bigStr) (passStart - 1);
in
(builtins.foldl'
  (
    state: _:
    let
      nextStr = nextChar state.bigStr;
    in
    {
      bigStr = nextStr.bigStr;
      out = state.out + nextStr.char;
    }
  )
  {
    bigStr = readyStr;
    out = "";
  }
  (lib.replicate passLen 0)
).out
