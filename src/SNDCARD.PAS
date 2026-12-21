{ SndCard: Jazz Jackrabbit 1.3's sound card file, card driver and sequencer modules (JAZZ.EXE, 4:3D24-3F81).
Reconstructed from the executable's code. }
unit SndCard;
{$F+,G+,S-,R-,I+}
interface

const
  SavePath: String[80] = '.\';  { the folder of CONFIG.000, HISCORES., SOUNDCRD.INF and the modules; /PATH= sets it }

var
  CardName: String[8];                  { the card's name, from SOUNDCRD.INF's header }
  Card: Pointer;                        { the card's driver that SOUNDCRD.INF names (StartDriver's Driver) }
  CardBlock: Pointer;                   { Card again (LoadModule's Dest), freed by ReleaseModules }
  Sequencer: Pointer;                   { MDRV000D.MUS, the music player (StartDriver's Sequencer) }
  SeqBlock: Pointer;                    { Sequencer again (LoadModule's Dest), freed by ReleaseModules }

function LoadCardInfo(var Info): Integer;
function LoadSequencer: Integer;
procedure ReleaseModules;

implementation
uses SndDrv;

type
  TCardHeader = record
    Fill: array[0..$2F] of Byte;
    Offset: LongInt
  end;
  PCardHeader = ^TCardHeader;

{ 4:3D31. Reads SOUNDCRD.INF, loads the card module it names and checks it; the $44 bytes of the card's settings
  go to Info. 0, or -1 (no file), -2 (no module), -3 (a different module), -4 (no settings). }
function LoadCardInfo(var Info): Integer;
var
  OK: Boolean;
  Header: array[0..23] of Byte;
  Name: String[80];
  I: Integer;
  Unused: Pointer;
  P: Pointer;
  F: File;
  Hdr: PCardHeader;
begin
  Assign(F, SavePath + 'SOUNDCRD.INF');
  {$I-}
  Reset(F, 1);
  {$I+}
  if IOResult <> 0 then
  begin
    LoadCardInfo := -1;
    Exit
  end;
  BlockRead(F, Header, 24);
  CardName[0] := #8;
  Move(Header[12], CardName[1], 8);
  BlockRead(F, Name, 1);
  BlockRead(F, Name[1], Length(Name));
  Close(F);
  Card := LoadModule(SavePath + Name, CardBlock, 0, 0);
  if Card = nil then
  begin
    LoadCardInfo := -2;
    Exit
  end;
  P := Card;
  Hdr := Card;
  OK := True;
  for I := 0 to $17 do
  begin
    P := Ptr(Seg(Card^), Ofs(Card^) + I);
    if Byte(P^) <> Header[I] then
      OK := False
  end;
  if not OK then
  begin
    LoadCardInfo := -3;
    Exit
  end;
  P := Ptr(Seg(Card^), Ofs(Card^) + Hdr^.Offset);
  if Byte(P^) = 0 then
  begin
    LoadCardInfo := -4;
    Exit
  end;
  P := Ptr(Seg(P^), Ofs(P^) + 1);
  Move(P^, Info, $44);
  LoadCardInfo := 0
end;

{ 4:3F12. Loads the sequencer, MDRV000D.MUS; 0, or -1. }
function LoadSequencer: Integer;
begin
  Sequencer := LoadModule(SavePath + 'MDRV000D.MUS', SeqBlock, 0, 0);
  if Sequencer = nil then
    LoadSequencer := -1
  else
    LoadSequencer := 0
end;

{ 4:3F63. Frees the sequencer's and the card driver's DOS memory. }
procedure ReleaseModules;
begin
  FreeModule(SeqBlock);
  FreeModule(CardBlock)
end;

end.
