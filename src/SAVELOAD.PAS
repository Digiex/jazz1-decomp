{ SaveLoad: saving and loading Jazz Jackrabbit 1.3's games (JAZZ.EXE, 4:12CE-1A1C). Reconstructed from the
executable's code. }
unit SaveLoad;
{$F+,G+,S-,R-,I-}
interface

const
  Greetz: String[35] = 'try figure diz out! greetz, arjan';   { ends a save file, with the byte after it }

var
  LastJoyX: Integer;                    { the menus' last joystick across, so one push moves once }
  LastJoyY: Integer;                    { the menus' last joystick down, so one push moves once }
  TextEndX: Integer;                    { where the last text drawn ended across (the name cursor) }

function SaveGame(Slot: Byte; Name: String): Integer;
function LoadGame(Slot: Byte): Integer;

implementation
uses Level, JazzData, SndCard, JazzVga;

{ 4:12D6. Writes SAVE.n: the name (16 bytes) and $1A, a seed, up to 1,999 random bytes, a second seed, eight
  words of the game's state with their low bytes XORed with the random numbers that follow it, Cheated as it is,
  up to 999 random bytes and Greetz. 0, or -1 on a disk error. }
function SaveGame(Slot: Byte; Name: String): Integer;
var
  S1: String[1];
  F: File;
  Unused: LongInt;
  I, N: Integer;
  B: Byte;
begin
  Str(Slot:1, S1);
  Assign(F, SavePath + 'SAVE.' + S1);
  Rewrite(F, 1);
  for I := Length(Name) + 1 to 16 do
    Name[I] := ' ';
  BlockWrite(F, Name[1], 16);
  S1 := #26;
  BlockWrite(F, S1[1], 1);
  Randomize;
  BlockWrite(F, RandSeed, 4);
  N := Random($7D0);
  for I := 1 to N do
  begin
    B := Random(256);
    BlockWrite(F, B, 1)
  end;
  BlockWrite(F, RandSeed, 4);
  I := CurrentLevel xor Random(256);
  BlockWrite(F, I, 2);
  I := CurrentWorld xor Random(256);
  BlockWrite(F, I, 2);
  I := Difficulty xor Random(256);
  BlockWrite(F, I, 2);
  I := StartX xor Random(256);
  BlockWrite(F, I, 2);
  I := StartY xor Random(256);
  BlockWrite(F, I, 2);
  I := Episode xor Random(256);
  BlockWrite(F, I, 2);
  I := PlanetNumber xor Random(256);
  BlockWrite(F, I, 2);
  I := BonusLevel xor Random(256);
  BlockWrite(F, I, 2);
  I := Cheated;
  BlockWrite(F, I, 2);
  N := Random($3E8);
  for I := 1 to N do
  begin
    B := Random(256);
    BlockWrite(F, B, 1)
  end;
  BlockWrite(F, Greetz[1], $22);
  Close(F);
  if IOResult <> 0 then
    SaveGame := -1
  else
    SaveGame := 0
end;

{ 4:1663. Reads SAVE.n back and sets the game up to start at its level, with three lives, full health, no score
  and no ammunition; 0, or -1 when the file or the world's files are missing. }
function LoadGame(Slot: Byte): Integer;
var
  S1: String[1];
  Num: String[3];
  F: File;
  SavedLevel, SavedWorld: Integer;
  Unused1: array[0..7] of Byte;
  W1, W2, W3, W4, W5, W6, W7, W8, W9: Integer;
  Unused2: Integer;
begin
  LoadGame := 0;
  Str(Slot:1, S1);
  Assign(F, SavePath + 'SAVE.' + S1);
  Reset(F, 1);
  Seek(F, $11);
  BlockRead(F, RandSeed, 4);
  Seek(F, FilePos(F) + Random($7D0));  { the first seed gives the count of random bytes again }
  BlockRead(F, RandSeed, 4);
  BlockRead(F, W1, 2);
  BlockRead(F, W2, 2);
  BlockRead(F, W3, 2);
  BlockRead(F, W4, 2);
  BlockRead(F, W5, 2);
  BlockRead(F, W6, 2);
  BlockRead(F, W7, 2);
  BlockRead(F, W8, 2);
  BlockRead(F, W9, 2);
  Close(F);
  SavedLevel := W1 xor Random(256);
  SavedWorld := W2 xor Random(256);
  Str(SavedWorld, Num);
  if Num[0] = #1 then
    Num := '00' + Num
  else if Num[0] = #2 then
    Num := '0' + Num;
  if (IOResult <> 0) or not DataExists('LEVEL0.' + Num) or not DataExists('SPRITES.' + Num) then
  begin
    LoadGame := -1;
    Exit
  end;
  Difficulty := W3 xor Random(256);
  StartX := W4 xor Random(256);
  StartY := W5 xor Random(256);
  Episode := W6 xor Random(256);
  PlanetNumber := W7 xor Random(256);
  BonusLevel := W8 xor Random(256);
  Cheated := W9;
  CurrentWorld := SavedWorld;
  CurrentLevel := SavedLevel;
  LivesLeft := 3;
  BirdState := 0;
  PowerUp := 0;
  FlyMode := 0;
  SpeedTime := 0;
  PlayerHealth := MaxHealth;
  GameScore := 0;
  GuardSprite := 0;
  GuardCount := 0;
  InvincibleTime := 0;
  Kills := 0;
  BonusFound := False;
  FacingRight := True;
  FillChar(Ammo, $10, 0);
  FillBytes(@SpawnMarks^, $4000, 0);
  LoadGame := 0
end;

end.
