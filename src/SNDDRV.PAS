{ SndDrv: the Pascal side of Jazz Jackrabbit 1.3's sound (JAZZ.EXE, 9:21DB-31E8): global and DOS memory,
starting the sound card's driver and the sequencer (the music player), loading songs and samples. As in MASI.ASM,
"driver" here is always the card's module, and the sequencer is MDRV000D.MUS (SndCard's Sequencer). Reconstructed
from the executable's code. }
unit SndDrv;
{$F+,G+,S-,R-,I-}
interface

type
  { The sequencer's state (MASI's Module, SoundState); the game names only the two pointers SndDrv sets. }
  TSequencerState = record
    Header: array[0..79] of Byte;
    Scratch, Workspace: Pointer
  end;
  PSequencerState = ^TSequencerState;

  { What StartSound is given, $44 bytes (StartDriver sets Size to that); only the fields the game touches are
    named. }
  TSoundOptions = record
    Size: LongInt;
    Header: array[4..$33] of Byte;
    Buffer: Pointer;
    Spare: array[$38..$3B] of Byte;
    Need: LongInt;
    Tail: array[$40..$43] of Byte
  end;

  { 96 bytes; only the fields the game touches are named. }
  TSample = record
    Bits: Byte;
    Header: array[$01..$0C] of Byte;
    Name: String[12];                   { length $FF: nothing loaded, or shared with an earlier sample }
    Info: array[$1A..$2C] of Byte;
    Handle: LongInt;                    { -1: none }
    Spare: array[$31..$32] of Byte;
    Mark: Byte;
    Index: Word;                        { its place in the song's sample table; $FFFF: none }
    Size, Position, LoopEnd: LongInt;
    Spare2: Byte;
    Flags, Volume: Byte;
    Rate: LongInt;
    Tail: array[$49..$5F] of Byte
  end;
  PSample = ^TSample;

  { A song file (PSM) as LoadSongFile leaves it. The lists hold blocks whose first 4 bytes link to the next block;
    a block from AllocBlock holds its size there instead. }
  TSong = record
    Name: array[0..7] of Char;          { the SDFT chunk }
    SampleCount, PatternCount, PartCount: LongInt;
    Title: Pointer;
    Parts: Pointer;                     { SONG chunks: a TSongPart behind each link }
    Patterns: Pointer;                  { PBOD chunks }
    Samples: Pointer;                   { 256 pointers to TSample, by TSample.Index }
    Buffer: Pointer;                    { 512 bytes }
    Comment: Pointer
  end;

  TSongPart = record
    Name: array[0..7] of Char;
    Date: array[0..5] of Char;
    Unread0E: Word;                     { read from the file, never read here or in MASI }
    ForDriver, Spare: Byte;             { ForDriver is read from the file; PlaySong (MASI.ASM) hands the two to
                                          the driver as one word, and nothing else here uses them }
    Title, Opl, Patterns, Samples: Pointer
  end;
  PSongPart = ^TSongPart;

  TChunkID = array[1..4] of Char;

{ Which chunks of a song file LoadSongFile keeps. }
const
  WantComment: Boolean = True;
  WantSamples: Boolean = True;
  WantPatterns: Boolean = True;
  WantParts: Boolean = True;
  WantTitle: Boolean = True;
  WantPartTitle: Boolean = True;
  WantPartPatterns: Boolean = True;
  WantPartSamples: Boolean = True;
  Unread0AB6: Boolean = True;           { read by nothing }
  Unread0AB7: Boolean = False;          { read by nothing }

  PsmID: TChunkID = 'PSM ';
  FileID: TChunkID = 'FILE';
  CmntID: TChunkID = 'CMNT';
  DsmpID: TChunkID = 'DSMP';
  PbodID: TChunkID = 'PBOD';
  SdftID: TChunkID = 'SDFT';
  SongID: TChunkID = 'SONG';
  TitlID: TChunkID = 'TITL';
  DateID: TChunkID = 'DATE';
  DsamID: TChunkID = 'DSAM';
  OplhID: TChunkID = 'OPLH';
  NchnID: TChunkID = 'NCHN';            { read by nothing }
  PattID: TChunkID = 'PATT';
  PartTitlID: TChunkID = 'TITL';

var
  OutputKind: Word;                     { SoundOutput: 2 keeps samples in the driver }
  { StartDriver's DOS buffer and selectors, which ReleaseDriver frees }
  SampleBuffer: Pointer;
  DriverCode: Word;
  DriverData: Word;
  SeqCode: Word;
  SeqData: Word;
  CodeSelector: Word;
  DataAlias: Word;

function MemAlloc(Size: LongInt): Pointer;
procedure MemFree(var P: Pointer);
function HugePtr(P: Pointer; Delta: LongInt): Pointer;
function LoadModule(Name: String; var Dest: Pointer; Pos, Size: LongInt): Pointer;
function StartDriver(var Sequencer, Driver; var Options: TSoundOptions): Integer;
procedure ReleaseDriver;
procedure FreeModule(P: Pointer);
function ReadSample(var F: File; var Sample: TSample): Integer;
function LoadSongFile(Name: String; var Song: TSong; Start: LongInt): Integer;
procedure FreeSong(var Song: TSong);
procedure FreeSample(var Sample: TSample);

implementation
uses SndCalls, JazzData, WinAPI;

type
  TLong = record
    Lo, Hi: Word
  end;

{ 9:21DB. Size bytes of moveable global memory (GlobalAllocPtr). }
function MemAlloc(Size: LongInt): Pointer;
var
  P: Pointer;
begin
  P := GlobalAllocPtr(gmem_Moveable, Size);
  MemAlloc := P
end;

{ 9:2208. Frees what MemAlloc gave, unless P is nil. }
procedure MemFree(var P: Pointer);
var
  Q: Pointer;
begin
  asm
    push es
    les di,P
    mov ax,es:[di]
    mov word ptr Q,ax
    mov ax,es:[di+2]
    mov word ptr Q+2,ax
    pop es
  end;
  if Q <> nil then
    GlobalFreePtr(Q)
end;

{ 9:2235. P moved on by Delta bytes across selectors. }
function HugePtr(P: Pointer; Delta: LongInt): Pointer;
begin
  HugePtr := Ptr(TLong(Delta).Hi * SelectorInc + TLong(P).Hi, TLong(P).Lo + TLong(Delta).Lo)
end;

{ 9:225B. The five file calls of the song and sample loaders, each one line over System's. }
function OpenFile(var F: File; Name: String): Integer; near;
begin
  Assign(F, Name);
  Reset(F, 1);
  OpenFile := IOResult
end;

{ 9:22A1. Close. }
procedure CloseFile(var F: File); near;
begin
  Close(F)
end;

{ 9:22B2. FileSize. }
function FileLength(var F: File): LongInt; near;
begin
  FileLength := FileSize(F)
end;

{ 9:22D0. Seek. }
procedure SeekFile(var F: File; Pos: LongInt); near;
begin
  Seek(F, Pos)
end;

{ 9:22E7. BlockRead, its result not looked at. }
procedure ReadBlock(var F: File; var Buffer; Count: Word); near;
begin
  BlockRead(F, Buffer, Count)
end;

{ 9:2304. Size bytes of F into new memory, 32 KB at a time. }
function LoadFile(var F: File; Size: LongInt): Pointer; near;
var
  P: Pointer;
  Done, Chunk: LongInt;
begin
  P := MemAlloc(Size);
  if P <> nil then
  begin
    Done := 0;
    while Done < Size do
    begin
      Chunk := Size - Done;
      if Chunk > $8000 then
        Chunk := $8000;
      ReadBlock(F, HugePtr(P, Done)^, Chunk);
      Inc(Done, Chunk)
    end
  end;
  LoadFile := P
end;

{ 9:23AC. Size bytes (all of the file when 0) from Pos into new memory (MemAlloc); nil when the file does not open. }
function LoadModule(Name: String; var Dest: Pointer; Pos, Size: LongInt): Pointer;
var
  F: File;
  Buffer: Pointer;
  Memory: LongInt;
begin
  if OpenFile(F, Name) <> 0 then
  begin
    LoadModule := nil;
    Exit
  end;
  if Size = 0 then
    Size := FileLength(F);
  Memory := GlobalDosAlloc(Size);
  Dest := Ptr(Memory and $FFFF, 0);
  Buffer := Dest;
  SeekFile(F, Pos);
  ReadBlock(F, Buffer^, Size);
  CloseFile(F);
  Dest := Buffer;                       { Dest again, as in the exe }
  LoadModule := Buffer
end;

{ 9:248F. Selectors for the sequencer (Sequencer: SndCard's Sequencer, MDRV000D.MUS) and the card's driver (Driver:
  SndCard's Card), their memory, then StartSound; -2 when memory runs out. }
function StartDriver(var Sequencer, Driver; var Options: TSoundOptions): Integer;
var
  Memory, Need: LongInt;
  Unused: Word;
  State: PSequencerState;
begin
  CodeSelector := Seg(StartSound);
  DataAlias := AllocSelector(CodeSelector);
  DataAlias := PrestoChangoSelector(CodeSelector, DataAlias);
  SetSoundSelector(DataAlias);
  SeqData := Seg(Sequencer);
  SeqCode := AllocDStoCSAlias(Seg(Sequencer));
  DriverData := Seg(Driver);
  DriverCode := AllocDStoCSAlias(Seg(Driver));
  Need := Options.Need;
  if Need <> 0 then
  begin
    Memory := GlobalDosAlloc(Need);
    if Memory = 0 then
    begin
      StartDriver := -2;
      Exit
    end
  end
  else
    Memory := 0;
  Memory := ((Memory and $FFFF) shl 16) + (Memory shr 16);
  SampleBuffer := Pointer(Memory);
  Options.Buffer := SampleBuffer;
  Options.Size := $44;
  StartDriver := StartSound(Options, DriverCode, DriverData, SeqCode, SeqData);
  OutputKind := SoundOutput;
  State := SoundState;
  State^.Scratch := Pointer(GlobalDosAlloc(1024) shl 16);
  if State^.Scratch = nil then
  begin
    StartDriver := -2;
    Exit
  end;
  State^.Workspace := Pointer(GlobalDosAlloc($1000) shl 16);
  if State^.Workspace = nil then
  begin
    StartDriver := -2;
    Exit
  end;
  Sound15
end;

{ 9:2625. Sound01, then the memory StartDriver took freed and then the selectors. State is written, never read,
  as in the exe. }
procedure ReleaseDriver;
var
  State: Pointer;
begin
  Sound01;
  GlobalDosFree(Seg(SampleBuffer^));
  State := SoundState;
  GlobalDosFree(Seg(PSequencerState(SoundState)^.Scratch^));
  GlobalDosFree(Seg(PSequencerState(SoundState)^.Workspace^));
  FreeSelector(DataAlias);
  FreeSelector(SeqCode);
  FreeSelector(DriverCode)
end;

{ 9:2686. Frees a module's DOS memory. }
procedure FreeModule(P: Pointer);
begin
  GlobalDosFree(Seg(P^))
end;

{ 9:2696. The sample's data into memory (decoded unless Bits has $10), handed to the driver; 1 when memory runs
  out, 2 when the driver has no room. }
function ReadSample(var F: File; var Sample: TSample): Integer;
var
  Data: Pointer;
begin
  if Sample.Size <> 0 then
  begin
    Data := LoadFile(F, Sample.Size);
    if Data = nil then
    begin
      ReadSample := 1;
      Exit
    end;
    if OutputKind = 2 then
    begin
      Sample.Handle := AllocSampleMem(Sample.Size);
      if Sample.Handle = -1 then
      begin                             { Data is not freed on this way out, as in the exe }
        ReadSample := 2;
        Exit
      end
    end
    else
      Sample.Handle := LongInt(Data);
    if Sample.Bits and $10 = 0 then
      DecodeSample(Data^, Sample.Size, SelectorInc);
    if OutputKind <> 0 then
      RegisterSample(Sample, Data);
    if OutputKind = 2 then
      MemFree(Data)
  end
  else
    Sample.Handle := -1;
  ReadSample := 0
end;

{ 9:2787. Stores a LongInt at Ofs in Buf. }
procedure PutLong(var Buf; Ofs: Word; Value: LongInt); near; assembler;
asm
  push es
  les di,Buf
  add di,Ofs
  mov ax,word ptr Value
  stosw
  mov ax,word ptr Value+2
  stosw
  pop es
end;

{ 9:279E. The LongInt at Ofs in Buf. }
function GetLong(var Buf; Ofs: Word): LongInt; near; assembler;
asm
  push ds
  lds si,Buf
  add si,Ofs
  lodsw
  mov dx,ax
  lodsw
  xchg ax,dx
  pop ds
end;

{ 9:27B2. Size bytes of the file in a new block, behind their size; the result is never set. }
function AllocBlock(var F: File; var P: Pointer; Size: LongInt): Word; near;
begin
  P := MemAlloc(Size + 4);
  PutLong(P^, 0, Size);
  ReadBlock(F, HugePtr(P, 4)^, Size)
end;

{ 9:280E. The song file's chunks from Start on; 1 when memory runs out, 4 when the file will not open, 6 when it
  is no song file, or what ReadSample says. }
function LoadSongFile(Name: String; var Song: TSong; Start: LongInt): Integer;
var
  Pos: LongInt;
  F: File;
  Unused: Integer;                      { read only after the final Exit, dead code the exe has too }
  Table: Pointer;
  Sample: PSample;
  Code: Integer;
  Block, LastBlock: Pointer;
  Item, LastItem: Pointer;
  Part: PSongPart;
  Header: record
    ID: TChunkID;
    Size: LongInt;
    Kind: TChunkID
  end;
  Chunk: record
    ID: TChunkID;
    Size: LongInt
  end;
  PartEnd: LongInt;
begin
  Table := nil;
  LastBlock := nil;
  LastItem := nil;
  FillChar(Song, SizeOf(Song), 0);
  if OpenFile(F, Name) <> 0 then
  begin
    LoadSongFile := 4;
    Exit
  end;
  SeekFile(F, Start);
  ReadBlock(F, Header, SizeOf(Header));
  if (Header.ID <> PsmID) or (Header.Kind <> FileID) then
  begin
    CloseFile(F);
    LoadSongFile := 6;
    Exit
  end;
  Pos := Start + 12;
  Chunk.Size := 0;
  while True do
  begin
    Inc(Pos, Chunk.Size);
    if Start + Header.Size + 12 <= Pos then
      Break;
    ReadBlock(F, Chunk, SizeOf(Chunk));
    Inc(Pos, 8);
    if (Chunk.ID = CmntID) and WantComment then
    begin
      AllocBlock(F, Song.Comment, Chunk.Size);
      Continue
    end;
    if (Chunk.ID = DsmpID) and WantSamples then
    begin
      if Table = nil then
      begin
        Table := MemAlloc(1024);
        if Table = nil then
        begin
          CloseFile(F);
          LoadSongFile := 1;
          Exit
        end;
        Song.Samples := Table;
        FillChar(Table^, 1024, 0)
      end;
      Sample := MemAlloc(SizeOf(TSample));
      ReadBlock(F, Sample^, SizeOf(TSample));
      { A bug in the exe: Index is a Word, so it is compared with -1 as a LongInt and the test is always true. An
        Index of $FFFF ("none") would store the sample's pointer at Table + $FFFC, outside the 1,024 bytes. }
      if Sample^.Index <> -1 then
        PutLong(Table^, Sample^.Index shl 2, LongInt(Sample));
      Code := ReadSample(F, Sample^);
      if Code > 0 then
      begin
        CloseFile(F);
        LoadSongFile := Code;
        Exit
      end;
      Inc(Song.SampleCount);
      Continue
    end;
    if (Chunk.ID = PbodID) and WantPatterns then
    begin
      Block := MemAlloc(Chunk.Size + 4);
      if Song.Patterns = nil then
        Song.Patterns := Block;
      if LastBlock <> nil then
        PutLong(LastBlock^, 0, LongInt(Block));
      PutLong(Block^, 0, 0);
      ReadBlock(F, HugePtr(Block, 4)^, Chunk.Size);
      LastBlock := Block;
      Inc(Song.PatternCount);
      Continue
    end;
    if Chunk.ID = SdftID then
    begin
      ReadBlock(F, Song, Chunk.Size);
      Continue
    end;
    if (Chunk.ID = SongID) and WantParts then
    begin
      PartEnd := Pos + Chunk.Size;
      Item := MemAlloc(SizeOf(TSongPart) + 4);
      if Song.Parts = nil then
        Song.Parts := Item;
      if LastItem <> nil then
        PutLong(LastItem^, 0, LongInt(Item));
      LastItem := Item;
      Inc(Song.PartCount);
      FillChar(Item^, SizeOf(TSongPart) + 4, 0);
      PutLong(Item^, 0, 0);
      Part := HugePtr(Item, 4);
      ReadBlock(F, Part^, 8);
      ReadBlock(F, Part^.Unread0E, 2);
      ReadBlock(F, Part^.ForDriver, 1);
      Inc(Pos, 11);
      Chunk.Size := 0;
      while True do
      begin
        Inc(Pos, Chunk.Size);
        if Pos >= PartEnd then
          Break;
        ReadBlock(F, Chunk, SizeOf(Chunk));
        Inc(Pos, 8);
        if Chunk.ID = DateID then
        begin
          ReadBlock(F, Part^.Date, 6);
          Continue
        end;
        if (Chunk.ID = PartTitlID) and WantPartTitle then
        begin
          AllocBlock(F, Part^.Title, Chunk.Size);
          Continue
        end;
        if Chunk.ID = OplhID then
        begin
          AllocBlock(F, Part^.Opl, Chunk.Size);
          Continue
        end;
        if (Chunk.ID = PattID) and WantPartPatterns then
        begin
          AllocBlock(F, Part^.Patterns, Chunk.Size);
          Continue
        end;
        if (Chunk.ID = DsamID) and WantPartSamples then
        begin
          AllocBlock(F, Part^.Samples, Chunk.Size);
          Continue
        end;
        SeekFile(F, Pos + Chunk.Size)
      end;
      SeekFile(F, PartEnd);
      Pos := PartEnd;
      Chunk.Size := 0;
      Continue
    end;
    if (Chunk.ID = TitlID) and WantTitle then
    begin
      AllocBlock(F, Song.Title, Chunk.Size);
      Continue
    end;
    SeekFile(F, Pos + Chunk.Size)
  end;
  CloseFile(F);
  Song.Buffer := MemAlloc(512);
  LoadSongFile := 0;
  Exit;
  LoadSongFile := Unused
end;

{ 9:2FF1. Frees all of a song: its texts, its chains of patterns and parts, and its samples. }
procedure FreeSong(var Song: TSong);
var
  I: Integer;
  Table: Pointer;
  Unused: Pointer;
  Sample: PSample;
  Block, Next: Pointer;
  Item, NextItem: Pointer;
  Part: PSongPart;
  Ofs: LongInt;
begin
  MemFree(Song.Title);
  MemFree(Song.Buffer);
  MemFree(Song.Comment);
  Block := Song.Patterns;
  while Block <> nil do
  begin
    Next := Pointer(GetLong(Block^, 0));
    MemFree(Block);
    Block := Next
  end;
  Item := Song.Parts;
  while Item <> nil do
  begin
    NextItem := Pointer(GetLong(Item^, 0));
    Part := HugePtr(Item, 4);
    MemFree(Part^.Title);
    MemFree(Part^.Opl);
    MemFree(Part^.Patterns);
    MemFree(Part^.Samples);
    MemFree(Item);
    Item := NextItem
  end;
  Ofs := 0;
  if Song.Samples <> nil then
  begin
    Table := Song.Samples;
    Ofs := 0;                           { again, as in the exe }
    for I := 0 to $FF do
    begin
      Sample := Pointer(GetLong(Table^, Ofs));
      if Sample <> nil then
      begin
        FreeSample(Sample^);
        MemFree(Pointer(Sample))
      end;
      Inc(Ofs, 4)
    end;
    MemFree(Song.Samples)
  end
end;

{ 9:3171. Frees a sample's data: in the driver's memory with OutputKind 2, else the game's. }
procedure FreeSample(var Sample: TSample);
var
  Data: Pointer;
begin
  if OutputKind = 2 then
  begin
    if Sample.Handle <> -1 then
      FreeSampleMem(Sample.Handle, Sample.Size)
  end
  else if Sample.Handle <> -1 then
  begin
    Data := Pointer(Sample.Handle);
    MemFree(Data)
  end
end;

{ 9:31D7. The unit's initialization. }
begin
  SampleBuffer := nil;
  OutputKind := 0
end.
