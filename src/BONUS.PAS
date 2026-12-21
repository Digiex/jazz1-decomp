{ Bonus: Jazz Jackrabbit 1.3's 3D bonus stage (BONUSMAP.0nn and BONUS.000; JAZZ.EXE, 3:0002-550B).
Reconstructed from the executable's code. }
unit Bonus;
{$F+,G+,S-,R-,I-,V-}
interface

const
  QuitText: String[9] = 'QUIT Y/N';
  GemsShown: Word = 1;                  { the gem count shown, counting toward BonusGems }
  Unread0190: Integer = 1;              { set to 1 at the start, never read }
  Unread0192: Integer = 1;              { set to 1 at the start, never read }
  FloorOffset: LongInt = $800000;       { added to the scaled place for FloorOriginX and FloorOriginY }
  { the player's frames by heading, an eighth of a turn each, for the opening spin and the ending }
  TurnFrames: array[0..7] of Byte = ($13, $15, $16, $17, $18, $19, $1A, $1C);
  { by a floor pixel's colour div 16 (MovePlayer): 1 a wall; 2 slows the player on the ground and stops him high
    in a jump; 3 slows him; 4 a spring; 5 turns him }
  TileKinds: array[0..15] of Byte = (0, 0, 0, 0, 0, 0, 0, 5, 0, 0, 0, 0, 1, 2, 3, 4);

var
  SpriteCount: Word;                    { compiled frames made so far by LoadSprites }
  FloorMode: Word;                      { the floor's detail (F1): 0 coarse, 1 medium, 2 fine (DrawFloor...) }
  ObjIndex: Integer;                    { DrawObjects' loop counter }
  TurnSpeed: Integer;                   { added to Angle each frame: the player's turning speed }
  Speed: Integer;                       { the player's speed, negative going back }
  JumpRise: Integer;                    { Jazz's sprite raised by this in a jump, 0 or less }
  JazzBlockX: Word;                     { JazzX's map block }
  JazzBlockY: Word;                     { JazzY's map block }
  Tops: array[0..1] of Integer;         { by OddFrame: the highest row a spark reached }
  FloorOriginX: LongInt;                { JazzX scaled by $20 plus FloorOffset, where the floor drawing starts }
  FloorOriginY: LongInt;                { JazzY scaled by $20 plus FloorOffset, where the floor drawing starts }
  JazzX: LongInt;                       { the player's place across the map less 4 blocks, a block to $10000 }
  JazzY: LongInt;                       { the same down the map; MovePlayer and the floor add the $40000 back }
  JumpPhase: Integer;                   { FrameCount and 7 at the jump: which frames step the jump }
  JumpRiseStep: Integer;                { added to JumpRise each frame, -4 up to falling }
  FloorZoomStep: Integer;               { added to FloorZoom in a jump; 8 or more on the ground }
  StartBlockX: Word;                    { from BONUSMAP: where the player starts across }
  CurX: Word;                           { the view's left edge in map pixels, as far as UpdateMap has brought it }
  StartBlockY: Word;                    { from BONUSMAP: where the player starts down }
  CurY: Word;                           { the view's top edge, likewise }
  Angle: Integer;                       { the player's heading, 0 to $1FF }
  RunFrame: Integer;                    { Jazz's running frame, 0 to 9 (0 to 3 while boosting) }
  SavedAngle: Integer;                  { Angle kept at the start and on a turn tile, never read }
  Unread2888: Boolean;                  { only set False at the start, never read }
  Unread288A: Word;                     { only set to 0 at the start, never read }
  FloorZoom: Integer;                   { the floor's scale: $258 on the ground, down to $190 in a jump }
  BlocksSel: Word;                      { selector of the 32 by 32 blocks }
  BlockMapSel: Word;                    { selector of the block map }
  FloorViewSel: Word;                   { selector of the 256 by 256 view of the map }
  ObjectMapSel: Word;                   { selector of the objects' places on the map }
  BoostTime: Integer;                   { frames of speed boost left, $3C from the boost key or a double fire }
  IsBraking: Boolean;                   { down held on the ground: Jazz shown skidding }
  IntroTime: Word;                      { frames of the opening spin left, $40 at the start }
  Unread289C: Word;                     { set to $2F06, read only to copy it to Unread289E }
  Unread289E: Word;                     { set from Unread289C, never read }
  SpriteW: array[0..$1FF] of Byte;      { each compiled frame's width in pixels }
  SpriteH: array[0..$1FF] of Byte;      { and its height }
  Visible: array[0..63] of record       { the objects in the 8 by 8 blocks around the player }
    VKind, VX, VY, VMap: Word
  end;
  Unread2EA0: array[1..128] of Byte;    { never used }
  BonusText: String[19];                { the time, GET n GEMS or the gem count, as drawn }
  NeedText: String[2];                  { the gems needed, two digits, for the gem count }
  TileSet: String[8];                   { from BONUSMAP: the tile set's file name, without .000 }
  SavedFrame: Word;                     { FrameCount at the start, put back at the end }
  BonusIdleTime: Word;                  { frames since the last input; past $C8 Jazz plays his idle frames }
  IdlePhase: Word;                      { FrameCount mod 6 when the idle frames began }
  IdleFrame: Word;                      { the idle animation's step, 0 to $D }
  CrashTime: Word;                      { the step of Jazz's crash into a wall at speed, 0 when none }
  CrashSprite: Integer;                 { set to $26, the crash's first sprite frame, never read }
  CrashPhase: Word;                     { FrameCount and 3 at the crash: which frames step it }
  Unread2F50: Word;                     { only set to 0, never read }
  SinceFire: Word;                      { frames since fire; fire again within 2 to 5 gives a boost }
  Unread2F54: Boolean;                  { set from FrameCount each frame until the ending, never read }
  GemsNeeded: Word;                     { from BONUSMAP: the gems to collect to finish }
  PauseStep: Integer;                   { the PAUSE text's fall per frame, from -13 up to 0 }
  BonusShakeTime: Integer;              { Shake runs while it is 1 to $28; counts up every frame from -$B4 }
  PauseY: Word;                         { the row the PAUSE text is drawn at }
  PauseFrame: Word;                     { FrameCount at the pause, counted on in its loop, never read }
  PausePage: Boolean;                   { the screen page the pause loop draws next, toggled each frame }
  ProjX: Integer;                       { the last sprite's screen column from Project }
  ProjY: Integer;                       { the last sprite's screen row from Project }
  ProjZ: Integer;                       { the last sprite's depth from Project, plus $64 }

procedure PlayBonus;

implementation

uses Crt, SndCalls, VgaMode, JazzData, JazzSfx, JazzVga, Joystick, Keyboard, Cutscene, Planet;

type
  TBonusObj = record                    { an object kind, 16 bytes, read into Templates' place }
    Unread00, Unread02: Word;           { read from the file, read by nothing }
    Level: Byte;                        { shown up to this difficulty }
    Event: Byte;                        { its animation in EventData }
    Frame: Byte;
    Action: Byte;                       { 1 more time, 2 a gem, 7 the exit, 8 a bumper }
    Unread08, Unread09, Unread0A: Byte; { read from the file, read by nothing }
    Stack: Byte;                        { copies drawn stacked, less one (BStack in its spark) }
    Unread0C: Byte;                     { read from the file, read by nothing }
    Sound: Byte;
    Unread0E: Word                      { read from the file, read by nothing }
  end;

  TEventRow = record                    { EventData's 64-byte records, as the stage reads them }
    Head: array[0..6] of Byte;          { 6: its frame count }
    Pics: array[0..56] of Byte          { its frames' sprites }
  end;
  TEventRows = array[0..128] of TEventRow;

  TBonusSpark = record                  { a sprite to draw this frame, at a screen place }
    BX, BY: Integer;
    BKind, BStack: Byte;                { BKind: the sprite; BStack: copies stacked less one, or $FF (DrawSparks) }
    BZ: Integer                         { its depth: ProjZ }
  end;

var
  { each compiled frame's code: 2,048 bytes over Objects' 2,016, so the last 8 run on into HitTimers }
  Frames: array[0..$1FF] of Pointer absolute Objects;
  BonusSparks: array[0..$7F] of TBonusSpark absolute Sparks;
  { 4,096 bytes over Templates' 4,064: its last 2 kinds run on into ObjectUsed, after Templates }
  BonusObjs: array[0..255] of TBonusObj absolute Templates;

{ 3:0002. Fills PathData with the distances of the floor's 84 rows, $104B0 div 446, 441, 436 ... 31. It also
  fills two tables that nothing in the stage reads: 342 bytes from TilePtrs' byte 5, then 600 words in TileMasks
  made from TilePtrs' bytes 5 to 604, running past those 342 (as in the exe). }
procedure MakeTables; near;
var
  { never used; it keeps the exe's stack frame, as do the Unused locals below, all never read and all but
    InitMap's never written }
  Unused: Word;
begin
  asm
    mov cx,$1BE
    mov ax,ds
    mov es,ax
    mov di,offset PathData
    mov bx,$54
@1:
    mov ax,$4B0
    mov dx,1
    idiv cx
    stosw
    sub cx,5
    dec bx
    jne @1
    mov di,offset TilePtrs
    add di,5
    mov bx,$AB
    mov al,$FF
    sub al,bl
@2:
    stosb
    stosb
    inc al
    dec bx
    jne @2
    mov di,offset TileMasks             { 600 entries, from the 342 bytes above and the TilePtrs bytes after them }
    add di,$A
    mov si,5
    mov bx,$258
@3:
    xor ah,ah
    mov al,byte ptr [si+offset TilePtrs]
    shl ax,5
    shr ax,8
    mov cx,ax
    mov dx,ax
    shl ax,6
    shl cx,4
    shl dx,2
    add ax,cx
    add ax,dx
    stosw
    inc si
    dec bx
    jne @3
  end
end;

{ 3:0078. Loads BONUSMAP.0nn (nn: BonusLevel) and the tile set it names: the hills, the palette and the blocks. }
procedure LoadMap; near;
var
  F: File;
  W: Word;
  S: String;
begin
  Str(BonusLevel, S);
  if Length(S) = 1 then
    S := '0' + S;
  S := 'BONUSMAP.0' + S;
  if not DataExists(S) then
    FatalError(1, S);
  OpenData(S, F);
  SeekData(F, FilePos(F) + $5A);
  ReadData(F, TileSet, 9);
  SeekData(F, FilePos(F) + 9 + $D);
  ReadData(F, LevelSong, $D);
  ReadData(F, EventData^, $800);
  ReadData(F, Mem[BlockMapSel:0], $200);
  ReadPacked(F, Mem[BlockMapSel:$4040], $FFFF);
  ReadPacked(F, Templates, $100);
  ReadPacked(F, Mem[ObjectMapSel:$4040], $FFFF);
  ReadData(F, SampleRates, $20);
  FillBytes(@SampleNames, $120, 0);
  ReadData(F, SampleNames, $90);
  ReadData(F, W, 2);
  if W = $FFFF then
  begin
    ReadData(F, TimeLeft, 2);
    ReadData(F, GemsNeeded, 2);
    ReadData(F, StartBlockX, 2);
    ReadData(F, StartBlockY, 2);
    ReadData(F, W, 2);
    ReadData(F, W, 2);
    ReadData(F, W, 2);
    ReadData(F, W, 2);
    ReadData(F, W, 2);
    ReadData(F, W, 2)
  end;
  Close(F);
  OpenData(TileSet + '.000', F);
  ReadPacked(F, Mem[BlocksSel:0], $4100);
  { the hills: 20 rows of 832 bytes, the first 320 of each copied to its 512th on, so that DrawSky can take any
    320 from the first 512 }
  asm
    push ds
    mov ax,BlocksSel
    mov es,ax
    mov ds,ax
    mov si,0
    mov di,$200
    mov bx,$14
@1:
    mov cx,$A0
    rep movsw
    add di,$200
    add si,$200
    dec bx
    jne @1
    pop ds
  end;
  WritePlanes(BlocksSel, 0, $8880, $1040);   { two copies in video memory, the second two pixels on }
  WritePlanes(BlocksSel, 2, $98C0, $1040);
  EnableAllPlanes;
  ReadPacked(F, MainPalette, $300);
  ReadPacked(F, Mem[BlocksSel:0], $FA00);
  Close(F)
end;

{ 3:039E. The map mask of a pixel's x and 3, in both nibbles, read by DrawSparks. }
procedure BonusPlaneBits; near; assembler;
asm
  db $11, $22, $44, $88
end;

{ 3:03A4. Loads the sprites of Name (BONUS.000): a shape ($FFFF in its header) is scaled to 32 sizes, each
  compiled; a letter of the font is compiled masked; any other goes into video memory with code compiled to draw it. }
procedure LoadSprites(Name: String); near;
var
  Pitch: Word;
  I: Integer;
  Unused1: Word;
  Size, W, H, Pos: Word;
  Kind: Word;
  Unused2: Word;
  Sel, Ofs: Word;
  Unused3, Unused4: Word;
  BufIndex, BufSeg, BufOfs, Sel2, Ofs2: Word;
  Src, Scaled: Pointer;
  K, SH, SW: Word;
  F: File;
  EndOfs, EndOfs2: LongInt;
  Unused5: array[0..13] of Byte;
begin
  OpenData(Name, F);
  Pos := $A900;
  SpriteVideoBytes := 0;
  UnreadC53E := 0;
  SpriteBytes := 0;
  BufIndex := 6;
  BufSeg := BufferSelectors[BufIndex];
  BufOfs := 0;
  FillBytes(@Frames, $800, 0);
  SpriteCount := 0;
  CompiledBytes := 0;
  ReadData(F, SpriteTotal, 2);
  ReadData(F, FontBase, 2);
  for I := 0 to SpriteTotal - 1 do
  begin
    ReadData(F, Mem[BufferSelectors[2]:0], 8);
    asm                                 { four words through one es: Pascal's code loads it for each }
      mov es,word ptr BufferSelectors[2]
      mov ax,word ptr es:[0]
      mov word ptr W,ax
      mov ax,word ptr es:[2]
      mov word ptr H,ax
      mov ax,word ptr es:[4]
      mov word ptr Kind,ax
      mov ax,word ptr es:[6]
      mov word ptr Size,ax
    end;
    Widths[I] := W;
    Heights[I] := H;
    if Kind = $FFFF then
    begin
      SpriteMasks[I] := 0;
      SpritePixels[I] := Ptr(BufferSelectors[2], 0);
      ReadData(F, SpritePixels[I]^, Size);
      SpriteKinds[I] := 1;
      Sel2 := BufferSelectors[2];
      Ofs2 := 0;
      DrawSelector := PackedSelector;
      W := Widths[I];
      H := Heights[I];
      asm
        push ds
        mov ax,DrawSelector
        mov es,ax
        xor di,di
        mov si,word ptr Ofs2
        mov dx,word ptr W
        mov ax,word ptr Sel2
        mov ds,ax
        mov bx,word ptr H
        cld
@copyRow:
        mov cx,dx
        rep movsb
        mov cx,$140
        sub cx,dx
        xor ax,ax
        rep stosb
        dec bx
        jne @copyRow
        pop ds
      end;
      ShapeSprites[I] := SpriteCount;
      Src := Ptr(DrawSelector, 0);
      Scaled := Ptr(PackedSelector, $7D00);
      for K := 1 to $20 do
      begin
        SW := K * W div 10 + 1;
        SH := K * H div 10 + 1;
        Pitch := (SW - 1) shr 4 + SH * $54;
        ScaleCopy(Src^, Scaled^, W, H, SW, SH);
        Size := CompileBlock(Scaled^, $80, SH, 0, Pitch, BufferSelectors[3]);
        if Size = 0 then
          FatalError(4, '');
        EndOfs2 := BufOfs;
        Inc(EndOfs2, Size);
        if EndOfs2 >= $FA00 then
        begin
          Inc(BufIndex);
          if BufIndex > $F then
            FatalError(0, '');
          BufSeg := BufferSelectors[BufIndex];
          BufOfs := 0;
          Inc(SpriteBytes, $FA00)
        end;
        SpriteW[SpriteCount] := SW;
        SpriteH[SpriteCount] := SH;
        Frames[SpriteCount] := Ptr(CodeSelectors[BufIndex], BufOfs);
        Inc(SpriteCount);
        if SpriteCount > $1FF then
          FatalError(0, '');
        Move(Mem[BufferSelectors[3]:0], Mem[BufSeg:BufOfs], Size);
        Inc(BufOfs, Size);
        Inc(CompiledBytes, Size)
      end
    end
    else if I >= FontBase then
    begin
      K := Kind;                        { a letter's header has the size of each plane third }
      Kind := Size;
      Size := K;
      SpritePixels[I] := Ptr(BufferSelectors[2], 0);
      Sel := BufferSelectors[2];
      Ofs := 0;
      ReadData(F, Mem[Sel:Ofs], Size);
      Inc(Ofs, Size + 1);
      ReadData(F, Mem[Sel:Ofs], Size);
      Inc(Ofs, Size + 1);
      ReadData(F, Mem[Sel:Ofs], Size);
      Inc(Ofs, Size + 1);
      ReadData(F, Mem[Sel:Ofs], Size);
      SpriteKinds[I] := 3;
      K := Widths[I];                   { in bytes for CompileMasked, then back }
      Widths[I] := K shr 2;
      if K and 3 <> 0 then
        Inc(Widths[I]);
      Size := CompileMasked(I, PackedSelector, 0);
      if Size = 0 then
        FatalError(4, '');
      Widths[I] := K;
      EndOfs := BufOfs;
      Inc(EndOfs, Size);
      if EndOfs >= $FA00 then
      begin
        Inc(BufIndex);
        if BufIndex > $F then
          FatalError(0, '');
        BufSeg := BufferSelectors[BufIndex];
        BufOfs := 0;
        Inc(SpriteBytes, $FA00)
      end;
      ShapeSprites[I] := SpriteCount;
      SpriteW[SpriteCount] := Widths[I];
      SpriteH[SpriteCount] := Heights[I];
      Frames[SpriteCount] := Ptr(CodeSelectors[BufIndex], BufOfs);
      Inc(SpriteCount);
      if SpriteCount > $1FF then
        FatalError(0, '');
      CopyBytes(@Mem[PackedSelector:0], @Mem[BufSeg:BufOfs], Size);
      Inc(BufOfs, Size);
      Inc(CompiledBytes, Size)
    end
    else
    begin
      SpritePixels[I] := Ptr(BufferSelectors[2], 0);
      ReadData(F, SpritePixels[I]^, Size);
      EndOfs := Pos;
      Inc(EndOfs, Kind);
      if EndOfs > $FFFF then
        FatalError(0, '');
      SelectPlane(0);
      ReadData(F, Mem[SegA000:Pos], Kind);
      SelectPlane(1);
      ReadData(F, Mem[SegA000:Pos], Kind);
      SelectPlane(2);
      ReadData(F, Mem[SegA000:Pos], Kind);
      SelectPlane(3);
      ReadData(F, Mem[SegA000:Pos], Kind);
      SpriteKinds[I] := Pos;
      Inc(SpriteVideoBytes, Kind);
      Inc(Pos, Kind);
      Size := CompileSprite(I, PackedSelector, 0);
      if Size = 0 then
        FatalError(0, '');
      EndOfs := BufOfs;
      Inc(EndOfs, Size);
      if EndOfs >= $FA00 then
      begin
        Inc(BufIndex);
        if BufIndex > $F then
          FatalError(0, '');
        BufSeg := BufferSelectors[BufIndex];
        BufOfs := 0;
        Inc(SpriteBytes, $FA00)
      end;
      ShapeSprites[I] := SpriteCount;
      SpriteW[SpriteCount] := Widths[I] shl 2;
      SpriteH[SpriteCount] := Heights[I];
      Frames[SpriteCount] := Ptr(CodeSelectors[BufIndex], BufOfs);
      Inc(SpriteCount);
      if SpriteCount > $1FF then
        FatalError(0, '');
      Move(Mem[PackedSelector:0], Mem[BufSeg:BufOfs], Size);
      Inc(BufOfs, Size);
      Inc(CompiledBytes, Size)
    end
  end;
  Close(F);
  Inc(SpriteBytes, BufOfs)
end;

{ 3:0BC0. Runs compiled frame Sprite to draw it at byte X of row Y of the drawing page, from plane Plane. }
procedure DrawSprite(X: Integer; Y, Sprite: Word; Plane: Byte); near;
var
  Ofs: Word;
  Code: Pointer;
begin
  Ofs := PageStart + X + RowTable[Y];
  Code := Frames[Sprite];
  if Code <> nil then
    asm
      push ds
      mov ds,SegA000
      mov si,word ptr Ofs
      add si,$80
      mov di,si
      mov dx,$3C5
      mov cl,byte ptr Plane
      mov ax,$11
      rol ax,cl
      out dx,al
      call dword ptr Code
      pop ds
    end
end;

{ 3:0C29. Writes S at pixel X of row Y in the stage's own letters. }
procedure DrawText(X, Y: Word; S: String); near;
var
  Sprite: Word;
  Ch, I: Integer;
begin
  for I := 1 to Length(S) do
  begin
    if S[I] in ['0'..'9'] then
      Ch := Ord(S[I]) + $1A - $30
    else if S[I] in ['a'..'z'] then
      Ch := Ord(S[I]) - $61
    else if S[I] in ['A'..'Z'] then
      Ch := Ord(S[I]) - $41
    else
      case S[I] of                      { anything else: a gap of 12 pixels }
      ':': Ch := $24;
      '!': Ch := $25;
      '/': Ch := $26;
      '.': Ch := $27;
      else
        Inc(X, $C);
        Continue
      end;
    Sprite := ShapeSprites[FontBase + Ch];
    DrawSprite(X shr 2, Y, Sprite, X and 3);
    Inc(X, Widths[FontBase + Ch])
  end
end;

{ 3:0D73. Adds a spark (up to 128). }
procedure AddSpark(X, Y, Z: Integer; Kind, Stack: Byte); near;
begin
  if SparkCount <= $7F then
  begin
    with BonusSparks[SparkCount] do
    begin
      BX := X;
      BY := Y;
      BZ := Z;
      BKind := Kind;
      BStack := Stack
    end;
    Inc(SparkCount)
  end
end;

{ 3:0DB5. Draws the player's shadow: a fixed oval on the floor under him whose pixels' colours are ANDed with 3
  through the latches. It stays put while he jumps. }
procedure DrawShadow; near; assembler;
asm
  push ds
  push ds
  mov ds,SegA000
  pop es
  mov di,word ptr es:PageStart          { read through es: ds is on video memory here }
  add di,$35F5
  mov dx,$3CE
  mov ax,$803
  out dx,ax
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
  mov al,3
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  add di,$4C
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  add di,$49
  mov al,3
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  add di,$48
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  add di,$48
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  add di,$49
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  add di,$4C
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov ah,byte ptr [di]
  mov byte ptr [di],al
  inc di
  mov bl,3                              { the oval's ends: part bytes, through the map mask }
  mov al,$C
  inc dx
  out dx,al
  mov di,$35F4
  add di,word ptr es:PageStart
  mov ah,byte ptr [di]
  mov byte ptr [di],bl
  mov al,3
  out dx,al
  add di,7
  mov ah,byte ptr [di]
  mov byte ptr [di],bl
  mov al,8
  out dx,al
  add di,$F2
  mov ah,byte ptr [di]
  mov byte ptr [di],bl
  mov al,1
  out dx,al
  add di,$D
  mov ah,byte ptr [di]
  mov byte ptr [di],bl
  mov al,$E
  out dx,al
  add di,$F2
  mov ah,byte ptr [di]
  mov byte ptr [di],bl
  mov al,7
  out dx,al
  add di,7
  mov ah,byte ptr [di]
  mov byte ptr [di],bl
  mov dx,$3CE
  mov ax,3
  out dx,ax
  pop ds
end;

{ 3:0F8C. Projects map point X, Y onto the screen and adds it as a spark of sprite Kind, Stack its BStack;
  1 if it is on the screen, else 0. }
function Project(X, Y: Integer; Kind, Stack: Word): Integer; near;
var
  Unused1, Unused2, Unused3, Unused4, Unused5: Word;
  PY, PX, Unused6, SX, SY, Z: Integer;
  L, L2: LongInt;
  Unused7, Unused8, Unused9, Unused10: Word;
  S, C: Integer;
  Unused11: Word;
begin
  asm
    db $66; mov ax,word ptr JazzX
    db $66; shr ax,9
    mov bx,word ptr X
    add bx,$10
    shl bx,2
    sub bx,ax
    cmp bx,$1C2
    jge @1
    cmp bx,$FE3E
    jle @1
    mov word ptr PX,bx
    mov ProjY,bx                        { PX to ProjY and PY to ProjX, as in the exe; both set again when on screen }
    db $66; mov ax,word ptr JazzY
    db $66; shr ax,9
    mov bx,word ptr Y
    add bx,$10
    shl bx,2
    sub bx,ax
    cmp bx,$1C2
    jge @1
    cmp bx,$FE3E
    jle @1
    mov word ptr PY,bx
    mov ProjX,bx
    jmp @2
@1:
    mov ax,$7FFF
    mov word ptr PX,ax
    mov word ptr PY,ax
@2:
  end;
  if (PX = $7FFF) and (PY = $7FFF) then
  begin
    Project := 0;
    Exit
  end;
  asm
    mov cx,$400
    sub cx,FloorZoom
    mov bx,Angle
    shl bx,2
    mov ax,word ptr Sine[bx]
    cwd
    idiv cx
    mov word ptr S,ax
    mov bx,Angle
    add bx,$80
    and bx,$1FF
    shl bx,2
    mov ax,word ptr Sine[bx]
    cwd
    idiv cx
    mov word ptr C,ax
  end;
  L := (PX * S - PY * C) div $40;
  if (L <= -$29) or (L > $1C2) then
  begin
    Project := 0;
    Exit
  end;
  Z := L;
  SY := $7E8 div (Z + $29) + $70;
  L2 := (PY * S + PX * C) div $40;
  L2 := L2 * $32 div (Z div 4 + $14) + $A0;
  SX := L2;
  if (SY > 0) and (SY < $D2) and (SX > -8) and (SX < $140) then
  begin
    ProjY := SY;
    ProjX := SX;
    ProjZ := Z + $64;
    AddSpark(SX, SY, ProjZ, Kind, Stack);
    Project := 1
  end
  else
    Project := 0
end;

{ 3:1136. Sorts the sparks far to near and draws them, scaled by distance. }
procedure DrawSparks; near;
var
  Y, X, H: Integer;
  Unused1, Idx, Ofs, Sprite, I, Unused2, K: Word;
  Size, N: Integer;
  Code: Pointer;
  Unused3, Unused4, Unused5, Unused6: Word;
begin
  N := SparkCount - 1;
  if N > 0 then
    asm                                 { a bubble sort on BZ, the farthest first }
      mov dx,1
@1:
      mov di,word ptr N
      mov si,di
      shl si,3
@2:
      mov ax,word ptr BonusSparks[si+6]
      cmp ax,word ptr BonusSparks[si-2]
      jbe @3
      db $66; mov ax,word ptr BonusSparks[si-8]
      db $66; mov bx,word ptr BonusSparks[si]
      db $66; mov word ptr BonusSparks[si-8],bx
      db $66; mov word ptr BonusSparks[si],ax
      db $66; mov ax,word ptr BonusSparks[si-4]
      db $66; mov bx,word ptr BonusSparks[si+4]
      db $66; mov word ptr BonusSparks[si-4],bx
      db $66; mov word ptr BonusSparks[si+4],ax
@3:
      sub si,8
      dec di
      cmp di,dx
      jge @2
      inc dx
      cmp dx,word ptr N
      jle @1
    end;
  for I := 0 to N do
    with BonusSparks[I] do
    begin
      Sprite := ShapeSprites[BKind];
      { SpriteKinds is indexed by the frame number Sprite here, not by the sprite BKind, as in the exe; Sprite
        can reach $1FF, past SpriteKinds' $124 }
      if (BKind = $30) or (SpriteKinds[Sprite] <= 3) then
      begin
        if BZ < $64 then
          Size := 0
        else
        begin
          Size := (($258 - FloorZoom) div 2 + BZ) div $10;
          if Size < 0 then
            Size := 0
          else if Size > $1F then
            Size := $1F
        end;
        Idx := Sprite + $1F - Size;
        if SpriteW[Idx] + BX > $150 then
          Continue;
        Code := Frames[Idx];
        Y := BY;
        X := BX;
        H := SpriteH[Idx];
        if Code <> nil then
          for K := 0 to BStack do       { BStack + 1 copies, each above the last; none at row $3C or above }
            asm
              mov si,word ptr Y
              mov ax,si
              cmp ax,$3C
              jle @1
              mov dx,ax
              shl dx,2
              shl ax,4
              shl si,6
              add si,dx
              add si,ax
              mov ax,word ptr X
              sar ax,2
              add si,ax
              add si,PageStart
              mov dx,$3C4
              mov al,2
              out dx,al
              inc dx
              mov bx,word ptr X
              and bx,3
              mov al,byte ptr cs:BonusPlaneBits[bx]
              out dx,al
              push ds
              mov bx,SegA000
              mov ds,bx
              call dword ptr Code
              pop ds
              mov ax,word ptr H
              sub word ptr Y,ax
@1:
            end;
        if Tops[Byte(OddFrame)] > Y then
          Tops[Byte(OddFrame)] := Y
      end
      else if BStack = $FF then         { the player's sprite, in video memory: drawn by a latch copy (write mode 1) }
      begin
        Ofs := PageStart + BX + RowTable[BY];
        Code := Frames[Sprite];
        if Code <> nil then
          asm
            mov dx,$3CE
            mov ax,$4105
            out dx,ax
            mov di,word ptr Ofs
            push ds
            mov ax,SegA000
            mov es,ax
            mov ds,ax
            mov cx,$53
            mov dx,$3C5
            mov ax,1
            call dword ptr Code
            pop ds
            mov dx,$3CE
            mov ax,$4005
            out dx,ax
          end
      end
    end
end;

{ 3:13A4. Gathers the objects in the 8 by 8 blocks around the player, projects them and takes those he touches;
  picks his frame, draws his shadow and the sparks, and starts the ending once the gems are in. }
procedure DrawObjects; near;
var
  Unused1, Unused2, Unused3, Unused4, Unused5: Word;
  R: Integer;
  Unused6, Unused7, Unused8: Word;
  MX, MY: Word;
  Unused9, Unused10: Word;
  Count: Integer;
  Unused11, Unused12, Unused13: Word;
begin
  SparkCount := 0;
  MX := (JazzBlockX - 4) and $FF;
  MY := (JazzBlockY - 4) and $FF;
  asm
    mov ax,ds
    mov es,ax
    push ds
    mov si,word ptr MY
    shl si,8
    mov ax,word ptr MX
    add si,ax
    add si,$404
    xor bx,bx
    mov ax,ObjectMapSel
    mov ds,ax
    xor ch,ch
    mov di,8
@mapRow:
    mov dx,8
@mapCol:
    mov cl,byte ptr [si]
    and cl,cl
    je @nextCol
    mov word ptr es:Visible[bx],cx
    add bx,2
    mov ax,8
    sub ax,dx
    add ax,word ptr MX
    xor ah,ah
    shl ax,5
    mov word ptr es:Visible[bx],ax
    add bx,2
    mov ax,8
    sub ax,di
    add ax,word ptr MY
    xor ah,ah
    shl ax,5
    mov word ptr es:Visible[bx],ax
    add bx,2
    mov word ptr es:Visible[bx],si
    add bx,2
@nextCol:
    inc si
    dec dx
    jne @mapCol
    add si,$F8
    dec di
    jne @mapRow
    shr bx,3
    dec bx
    pop ds
    mov word ptr Count,bx
  end;
  if Count >= 0 then
    for ObjIndex := 0 to Count do
      with BonusObjs[Visible[ObjIndex].VKind] do
        if Level <= Difficulty then
        begin
          Inc(Frame, Ord(OddFrame));
          if TEvents(EventData^)[Event][6] <= Frame then
            Frame := 0;
          R := Project(Visible[ObjIndex].VX, Visible[ObjIndex].VY, TEventRows(EventData^)[Event].Pics[Frame], Stack);
          if R = 1 then
            if ProjZ < $B4 then
              if (FloorZoom > $212) or (Stack > 1) then
                if (ProjX > $60) and (ProjX < $CC) and (ProjY > $96) and (ProjY < $BE) then
                begin
                  if Action <> 8 then
                    Mem[ObjectMapSel:Visible[ObjIndex].VMap] := 0;
                  if Action > 0 then
                  begin
                    if SpeakerOnly then
                      PlayEffect(Sound + $20)
                    else
                      PlayEffect(Sound);
                    case Action of
                    1:
                      begin
                        Inc(TimeLeft, $3C);
                        if TimeLeft > $257 then
                          TimeLeft := $257
                      end;
                    2: Inc(BonusGems);
                    7:
                      begin
                        Ending := 1;
                        LevelExit := 2;
                        FillBytes(@PaletteStorage, $300, 0);
                        StartPaletteTransition(@PaletteStorage, @BlendPalette, $3F)
                      end;
                    8:
                      if Speed >= 0 then
                      begin
                        Speed := -5 - Speed;
                        if Speed < -$1E then
                          Speed := -$1E
                      end
                      else
                      begin
                        Speed := 5 - Speed;
                        if Speed > $1E then
                          Speed := $1E
                      end
                    end
                  end
                end
        end;
  if IntroTime > 0 then
    PlayerSprite := TurnFrames[(($280 - Angle) and $1FF) div $40]
  else if Ending > 0 then
    PlayerSprite := TurnFrames[(($200 - Angle) and $1FF) div $40]
  else if BoostTime > 0 then
  begin
    if FrameCount and 3 = 0 then
      Inc(RunFrame);
    if RunFrame > 3 then
      RunFrame := 0;
    PlayerSprite := RunFrame + $22
  end
  else if FloorZoom < $258 then
  begin
    if JumpRiseStep < -3 then
      PlayerSprite := $A
    else if JumpRiseStep < 0 then
      PlayerSprite := $B
    else if JumpRiseStep < 2 then
      PlayerSprite := $C
    else if JumpRiseStep < 4 then
      PlayerSprite := $D
    else
      PlayerSprite := $13
  end
  else if Speed <> 0 then
  begin
    if Speed > $40 then
      Speed := $40
    else if Speed < -$40 then
      Speed := -$40;
    if IsBraking then
      case Speed of
      $A..$41: PlayerSprite := $F;
      9, 6, 3, 0: PlayerSprite := $12;
      8, 5, 2: PlayerSprite := $10;
      else
        PlayerSprite := $11
      end
    else
    begin
      if Speed < 0 then
      begin
        if Speed <= -$C then
        begin
          if FrameCount and 1 = 0 then
            Dec(RunFrame)
        end
        else if Speed < -7 then
        begin
          if FrameCount mod 3 = 0 then
            Dec(RunFrame)
        end
        else if Speed < 0 then
          if FrameCount mod 6 = 0 then
            Dec(RunFrame);
        if RunFrame < 0 then
          RunFrame := 9
      end
      else if Speed >= $A then
      begin
        if FrameCount mod 3 = 0 then
          Inc(RunFrame)
      end
      else if Speed > 5 then
      begin
        if FrameCount mod 6 = 0 then
          Inc(RunFrame)
      end
      else if Speed > 0 then
        if FrameCount and $F = 0 then
          Inc(RunFrame);
      if RunFrame >= $A then
        RunFrame := 0;
      PlayerSprite := RunFrame
    end
  end
  else if BonusIdleTime > $C8 then
  begin
    if BonusIdleTime = $C9 then
    begin
      IdlePhase := FrameCount mod 6;
      IdleFrame := 0
    end
    else if FrameCount mod 6 = IdlePhase then
      Inc(IdleFrame);
    BonusIdleTime := $190;
    case IdleFrame of
    0: PlayerSprite := $1D;
    1, 5, 9: PlayerSprite := $1E;
    2, 6, $A: PlayerSprite := $1F;
    3, 7, $B: PlayerSprite := $20;
    4, 8, $C: PlayerSprite := $21;
    $D: PlayerSprite := $1D;
    else
      BonusIdleTime := 0
    end
  end
  else if TurnSpeed < -3 then
    PlayerSprite := $1C
  else if TurnSpeed > 3 then
    PlayerSprite := $15
  else
    PlayerSprite := $13;
  if CrashTime > 0 then
  begin
    if FrameCount and 3 = CrashPhase then
      Inc(CrashTime);
    case CrashTime of
    0..2: PlayerSprite := $26;
    3: PlayerSprite := $27;
    4: PlayerSprite := $28;
    5: PlayerSprite := $29;
    6: PlayerSprite := $2A;
    7: PlayerSprite := $2B;
    8: PlayerSprite := $2C;
    9..$14:
      begin
        Speed := 0;
        PlayerSprite := $2D
      end;
    else
      CrashTime := 0
    end
  end;
  AddSpark($1F, JumpRise + $5E, $5A, PlayerSprite, $FF);
  Tops[Byte(OddFrame)] := JumpRise + $5E;
  DrawShadow;
  DrawSparks;
  if (Ending = 0) and (BonusGems >= GemsNeeded) then
  begin
    LevelExit := 0;
    Ending := 1;
    asm                                 { a fade to white: OtherPalette is PaletteStorage }
      les di,OtherPalette
      mov cx,$180
      cld
      mov ax,$3F3F
      rep stosw
    end;
    StartPaletteTransition(@PaletteStorage, @BlendPalette, $3F)
  end
end;

{ 3:1A0D. Draws the floor at its lowest detail (FloorMode 0): rows 199 up to 116 of the drawing page, the
  map in FloorViewSel seen at the player's heading, each byte one map point written to all four planes. }
procedure DrawFloorCoarse; near;
var
  { the exe's frame, each local's place below bp given after it }
  Unused1: Word;                        { bp-2 }
  RowsLeft: Word;                       { bp-4: rows still to draw, from $54 }
  PathOfs: Word;                        { bp-6: the row's byte offset in PathData }
  SinStep, CosStep: Integer;            { bp-8, bp-$A: the heading's sine and cosine over FloorZoom }
  { bp-$C, bp-$E: times the row's distance, plus FloorOrigin, give the row's middle point; they start at
    -$1E times SinStep and $1E times CosStep and move by SinStep and -CosStep each row }
  ToMidX, ToMidY: Integer;
  MidY, MidX: Word;                     { bp-$10, bp-$12: the row's middle point (8.8), stored a byte at a time }
  Unused2: Word;                        { bp-$14 }
  StepX: Integer;                       { bp-$16: the step across the map from point to point (8.8), in bp
                                          while the row is drawn }
begin
  asm
    mov dx,$3C4
    mov ax,$F02
    out dx,ax
    mov bx,Angle
    and bx,$1FF
    shl bx,2
    mov ax,word ptr Sine[bx]
    cwd
    idiv FloorZoom
    mov word ptr SinStep,ax
    mov bx,Angle
    add bx,$80
    and bx,$1FF
    shl bx,2
    mov ax,word ptr Sine[bx]
    cwd
    idiv FloorZoom
    mov word ptr CosStep,ax
    mov bx,$FFE2
    mov ax,word ptr SinStep
    imul bx
    mov word ptr ToMidX,ax
    mov ax,word ptr CosStep
    imul bx
    neg ax
    mov word ptr ToMidY,ax
    mov di,$414C
    add di,PageStart
    mov word ptr PathOfs,0
    mov es,SegA000
    mov word ptr RowsLeft,$54
@floorRow:
    mov bx,word ptr PathOfs
    mov ax,word ptr PathData[bx]        { the row's distance, scaling its middle point and its step (8.8 fixed) }
    mov bx,ax
    imul word ptr ToMidY
    add ax,word ptr FloorOriginY
    adc dx,word ptr FloorOriginY[2]
    mov byte ptr MidY[1],dl
    mov byte ptr MidY,ah
    mov ax,bx
    imul word ptr ToMidX
    add ax,word ptr FloorOriginX
    adc dx,word ptr FloorOriginX[2]
    mov byte ptr MidX[1],dl
    mov byte ptr MidX,ah
    mov ax,bx
    imul word ptr CosStep
    mov ch,dl
    mov cl,ah
    mov word ptr StepX,cx
    mov ax,bx
    imul word ptr SinStep
    mov dh,dl
    mov dl,ah
    mov si,dx
    mov ax,dx
    mov bx,dx
    shl bx,5
    shl ax,3
    add ax,bx
    mov bx,cx
    mov cx,word ptr MidY
    sub cx,ax
    mov ax,bx
    shl bx,5
    shl ax,3
    add ax,bx
    mov dx,word ptr MidX
    sub dx,ax                           { cx, dx: the row's first point, 40 steps before its middle }
    push ds
    mov ds,FloorViewSel
    push bp
    mov bp,word ptr StepX
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    stosw
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    mov ah,byte ptr [bx]
    stosw
    pop bp
    pop ds
    mov ax,word ptr SinStep
    add word ptr ToMidX,ax
    mov ax,word ptr CosStep
    sub word ptr ToMidY,ax
    add word ptr PathOfs,2
    sub di,$A4                          { up a row }
    dec word ptr RowsLeft
    je @floorDone
    jmp @floorRow
@floorDone:
  end
end;

{ 3:1E47. The floor at middle detail (FloorMode 1): planes 0 and 1, then 2 and 3 half a step on, so a map
  point every two pixels. }
procedure DrawFloorMedium; near;
var
  { the exe's frame, each local's place below bp given after it }
  Unused1: Word;                        { bp-2 }
  RowsLeft: Word;                       { bp-4: rows still to draw, from $54 }
  PathOfs: Word;                        { bp-6: the row's byte offset in PathData }
  SinStep, CosStep: Integer;            { bp-8, bp-$A: the heading's sine and cosine over FloorZoom }
  { bp-$C, bp-$E: times the row's distance, plus FloorOrigin, give the row's middle point; they start at
    -$1E times SinStep and $1E times CosStep and move by SinStep and -CosStep each row }
  ToMidX, ToMidY: Integer;
  MidY, MidX: Word;                     { bp-$10, bp-$12: the row's middle point (8.8), stored a byte at a time }
  Unused2: Word;                        { bp-$14 }
  StepX: Integer;                       { bp-$16: the step across the map from point to point (8.8), in bp
                                          while the row is drawn }
  PassStepX: Integer;                   { bp-$18: StepX copied for bp in each pass after the first }
  FirstX, FirstY: Integer;              { bp-$1A, bp-$1C: the row's first point }
  StepY: Integer;                       { bp-$1E: the step down the map from point to point (8.8), in si }
begin
  asm
    mov bx,Angle
    and bx,$1FF
    shl bx,2
    mov ax,word ptr Sine[bx]
    cwd
    idiv FloorZoom
    mov word ptr SinStep,ax
    mov bx,Angle
    add bx,$80
    and bx,$1FF
    shl bx,2
    mov ax,word ptr Sine[bx]
    cwd
    idiv FloorZoom
    mov word ptr CosStep,ax
    mov bx,$FFE2
    mov ax,word ptr SinStep
    imul bx
    mov word ptr ToMidX,ax
    mov ax,word ptr CosStep
    imul bx
    neg ax
    mov word ptr ToMidY,ax
    mov di,$414C
    add di,PageStart
    mov word ptr PathOfs,0
    mov es,SegA000
    mov word ptr RowsLeft,$54
@floorRow:
    mov bx,word ptr PathOfs
    mov ax,word ptr PathData[bx]        { the row's distance, scaling its middle point and its step (8.8 fixed) }
    mov bx,ax
    imul word ptr ToMidY
    add ax,word ptr FloorOriginY
    adc dx,word ptr FloorOriginY[2]
    mov byte ptr MidY[1],dl
    mov byte ptr MidY,ah
    mov ax,bx
    imul word ptr ToMidX
    add ax,word ptr FloorOriginX
    adc dx,word ptr FloorOriginX[2]
    mov byte ptr MidX[1],dl
    mov byte ptr MidX,ah
    mov ax,bx
    imul word ptr CosStep
    mov ch,dl
    mov cl,ah
    mov word ptr StepX,cx
    mov ax,bx
    imul word ptr SinStep
    mov dh,dl
    mov dl,ah
    mov si,dx
    mov ax,dx
    mov bx,dx
    shl bx,5
    shl ax,3
    add ax,bx
    mov bx,cx
    mov cx,word ptr MidY
    sub cx,ax
    mov ax,bx
    shl bx,5
    shl ax,3
    add ax,bx
    mov dx,word ptr MidX
    sub dx,ax                           { cx, dx: the row's first point, 40 steps before its middle }
    mov word ptr FirstY,cx
    mov word ptr FirstX,dx
    mov word ptr StepY,si
    mov dx,$3C4
    mov ax,$302                         { planes 0 and 1 }
    out dx,ax
    mov dx,word ptr FirstX
    push ds
    mov ds,FloorViewSel
    push bp
    mov bp,word ptr StepX
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+2],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+4],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+6],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+8],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$10],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$12],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$14],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$16],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$18],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$20],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$22],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$24],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$26],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$28],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$30],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$32],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$34],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$36],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$38],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$40],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$42],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$44],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$46],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$48],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4E],ax
    pop bp
    mov dx,$3C4
    mov ax,$C02                         { planes 2 and 3, half a step on }
    out dx,ax
    mov dx,word ptr FirstX
    mov cx,word ptr FirstY
    mov si,word ptr StepX
    mov word ptr PassStepX,si
    mov si,word ptr StepY
    sar word ptr StepY,1
    sar word ptr StepX,1
    add cx,word ptr StepY
    add dx,word ptr StepX
    push bp
    mov bp,word ptr PassStepX
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+2],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+4],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+6],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+8],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$10],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$12],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$14],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$16],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$18],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$20],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$22],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$24],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$26],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$28],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$30],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$32],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$34],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$36],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$38],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$40],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$42],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$44],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$46],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$48],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4E],ax
    pop bp
    pop ds
    mov ax,word ptr SinStep
    add word ptr ToMidX,ax
    mov ax,word ptr CosStep
    sub word ptr ToMidY,ax
    add word ptr PathOfs,2
    sub di,$54                          { up a row }
    dec word ptr RowsLeft
    je @floorDone
    jmp @floorRow
@floorDone:
    mov dx,$3C4
    mov ax,$F02
    out dx,ax
  end
end;

{ 3:26EC. The floor at full detail (FloorMode 2): each plane on its own, a quarter step apart, so a map point
  every pixel. }
procedure DrawFloorFine; near;
var
  { the exe's frame, each local's place below bp given after it }
  Unused1: Word;                        { bp-2 }
  RowsLeft: Word;                       { bp-4: rows still to draw, from $54 }
  PathOfs: Word;                        { bp-6: the row's byte offset in PathData }
  SinStep, CosStep: Integer;            { bp-8, bp-$A: the heading's sine and cosine over FloorZoom }
  { bp-$C, bp-$E: times the row's distance, plus FloorOrigin, give the row's middle point; they start at
    -$1E times SinStep and $1E times CosStep and move by SinStep and -CosStep each row }
  ToMidX, ToMidY: Integer;
  MidY, MidX: Word;                     { bp-$10, bp-$12: the row's middle point (8.8), stored a byte at a time }
  Unused2: Word;                        { bp-$14 }
  StepX: Integer;                       { bp-$16: the step across the map from point to point (8.8), in bp
                                          while the row is drawn }
  PassStepX: Integer;                   { bp-$18: StepX copied for bp in each pass after the first }
  FirstX, FirstY: Integer;              { bp-$1A, bp-$1C: the row's first point }
  StepY: Integer;                       { bp-$1E: the step down the map from point to point (8.8), in si }
begin
  asm
    mov bx,Angle
    and bx,$1FF
    shl bx,2
    mov ax,word ptr Sine[bx]
    cwd
    idiv FloorZoom
    mov word ptr SinStep,ax
    mov bx,Angle
    add bx,$80
    and bx,$1FF
    shl bx,2
    mov ax,word ptr Sine[bx]
    cwd
    idiv FloorZoom
    mov word ptr CosStep,ax
    mov bx,$FFE2
    mov ax,word ptr SinStep
    imul bx
    mov word ptr ToMidX,ax
    mov ax,word ptr CosStep
    imul bx
    neg ax
    mov word ptr ToMidY,ax
    mov di,$414C
    add di,PageStart
    mov word ptr PathOfs,0
    mov es,SegA000
    mov word ptr RowsLeft,$54
@floorRow:
    mov bx,word ptr PathOfs
    mov ax,word ptr PathData[bx]        { the row's distance, scaling its middle point and its step (8.8 fixed) }
    mov bx,ax
    imul word ptr ToMidY
    add ax,word ptr FloorOriginY
    adc dx,word ptr FloorOriginY[2]
    mov byte ptr MidY[1],dl
    mov byte ptr MidY,ah
    mov ax,bx
    imul word ptr ToMidX
    add ax,word ptr FloorOriginX
    adc dx,word ptr FloorOriginX[2]
    mov byte ptr MidX[1],dl
    mov byte ptr MidX,ah
    mov ax,bx
    imul word ptr CosStep
    mov ch,dl
    mov cl,ah
    mov word ptr StepX,cx
    mov ax,bx
    imul word ptr SinStep
    mov dh,dl
    mov dl,ah
    mov si,dx
    mov ax,dx
    mov bx,dx
    shl bx,5
    shl ax,3
    add ax,bx
    mov bx,cx
    mov cx,word ptr MidY
    sub cx,ax
    mov ax,bx
    shl bx,5
    shl ax,3
    add ax,bx
    mov dx,word ptr MidX
    sub dx,ax                           { cx, dx: the row's first point, 40 steps before its middle }
    mov word ptr FirstY,cx
    mov word ptr FirstX,dx
    mov word ptr StepY,si
    mov dx,$3C4
    mov ax,$102                         { plane 0 }
    out dx,ax
    mov dx,word ptr FirstX
    push ds
    mov ds,FloorViewSel
    push bp
    mov bp,word ptr StepX
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+2],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+4],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+6],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+8],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$10],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$12],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$14],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$16],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$18],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$20],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$22],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$24],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$26],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$28],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$30],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$32],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$34],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$36],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$38],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$40],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$42],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$44],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$46],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$48],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4E],ax
    pop bp
    mov dx,$3C4
    mov ax,$202                         { plane 1, a quarter step on }
    out dx,ax
    mov dx,word ptr FirstX
    mov cx,word ptr FirstY
    mov si,word ptr StepX
    mov word ptr PassStepX,si
    mov si,word ptr StepY
    mov ax,word ptr StepY
    sar ax,2
    add cx,ax
    mov ax,word ptr StepX
    sar ax,2
    add dx,ax
    push bp
    mov bp,word ptr PassStepX
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+2],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+4],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+6],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+8],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$10],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$12],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$14],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$16],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$18],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$20],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$22],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$24],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$26],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$28],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$30],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$32],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$34],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$36],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$38],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$40],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$42],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$44],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$46],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$48],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4E],ax
    pop bp
    mov dx,$3C4
    mov ax,$402                         { plane 2, two quarters on }
    out dx,ax
    mov dx,word ptr FirstX
    mov cx,word ptr FirstY
    mov si,word ptr StepX
    mov word ptr PassStepX,si
    mov si,word ptr StepY
    mov ax,word ptr StepY
    sar ax,2
    add cx,ax
    add cx,ax
    mov ax,word ptr StepX
    sar ax,2
    add dx,ax
    add dx,ax
    push bp
    mov bp,word ptr PassStepX
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+2],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+4],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+6],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+8],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$10],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$12],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$14],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$16],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$18],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$20],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$22],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$24],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$26],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$28],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$30],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$32],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$34],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$36],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$38],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$40],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$42],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$44],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$46],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$48],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4E],ax
    pop bp
    mov dx,$3C4
    mov ax,$802                         { plane 3, three quarters on }
    out dx,ax
    mov dx,word ptr FirstX
    mov cx,word ptr FirstY
    mov si,word ptr StepX
    mov word ptr PassStepX,si
    mov si,word ptr StepY
    mov ax,word ptr StepY
    sar ax,2
    add cx,ax
    add cx,ax
    add cx,ax
    mov ax,word ptr StepX
    sar ax,2
    add dx,ax
    add dx,ax
    add dx,ax
    push bp
    mov bp,word ptr PassStepX
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+2],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+4],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+6],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+8],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$10],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$12],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$14],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$16],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$18],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$1E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$20],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$22],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$24],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$26],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$28],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$2E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$30],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$32],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$34],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$36],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$38],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$3E],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$40],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$42],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$44],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$46],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$48],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4A],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4C],ax
    mov bh,ch
    mov bl,dh
    add cx,si
    add dx,bp
    mov al,byte ptr [bx]
    mov bh,ch
    mov bl,dh
    mov ah,byte ptr [bx]
    mov word ptr es:[di+$4E],ax
    pop bp
    pop ds
    mov ax,word ptr SinStep
    add word ptr ToMidX,ax
    mov ax,word ptr CosStep
    sub word ptr ToMidY,ax
    add word ptr PathOfs,2
    sub di,$54                          { up a row }
    dec word ptr RowsLeft
    je @floorDone
    jmp @floorRow
@floorDone:
    mov dx,$3C4
    mov ax,$F02
    out dx,ax
  end
end;

{ 3:376D. The sky's colour for each row, four times over, read by DrawSky. }
procedure SkyRows; near; assembler;
asm
  db $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
  db $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
  db $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
  db $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
  db $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
  db $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
  db $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
  db $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
  db $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
  db $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
  db $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
  db $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
  db $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
  db $00, $00, $00, $00, $80, $80, $80, $80, $81, $81, $81, $81, $82, $82, $82, $82
  db $83, $83, $83, $83, $84, $84, $84, $84, $85, $85, $85, $85, $86, $86, $86, $86
  db $87, $87, $87, $87, $88, $88, $88, $88, $89, $89, $89, $89, $8A, $8A, $8A, $8A
  db $8B, $8B, $8B, $8B, $8C, $8C, $8C, $8C, $8D, $8D, $8D, $8D, $8E, $8E, $8E, $8E
  db $8F, $8F, $8F, $8F, $90, $90, $90, $90, $91, $91, $91, $91, $92, $92, $92, $92
  db $93, $93, $93, $93, $94, $94, $94, $94, $95, $95, $95, $95, $96, $96, $96, $96
  db $97, $97, $97, $97, $98, $98, $98, $98, $99, $99, $99, $99, $9A, $9A, $9A, $9A
  db $9B, $9B, $9B, $9B, $9C, $9C, $9C, $9C, $9D, $9D, $9D, $9D, $9E, $9E, $9E, $9E
  db $9F, $9F, $9F, $9F, $A0, $A0, $A0, $A0, $A1, $A1, $A1, $A1, $A2, $A2, $A2, $A2
  db $A3, $A3, $A3, $A3, $A4, $A4, $A4, $A4, $A5, $A5, $A5, $A5, $A6, $A6, $A6, $A6
  db $A7, $A7, $A7, $A7, $A8, $A8, $A8, $A8, $A9, $A9, $A9, $A9, $AA, $AA, $AA, $AA
  db $AB, $AB, $AB, $AB, $AC, $AC, $AC, $AC, $AD, $AD, $AD, $AD, $AE, $AE, $AE, $AE
  db $AF, $AF, $AF, $AF, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
  db $00, $00, $00, $00, $00, $00, $00, $00
end;

{ 3:3916. Draws the sky from row Horizon (at most $50) to row $5F, a colour a row from SkyRows, then the 20 rows
  of hills under it from video memory, by the player's heading. Rows above Horizon keep what they hold. }
procedure DrawSky(Horizon: Integer); near;
begin
  asm
    push ds
    mov ax,$F02
    mov dx,$3C4
    out dx,ax
    mov si,$8880
    mov ax,Angle
    shr ax,1                            { an odd heading takes the hills' copy two pixels on }
    jae @evenAngle
    add si,$1040
@evenAngle:
    and ax,$7F
    add si,ax
    cmp word ptr Horizon,$50
    jle @horizonOk
    mov word ptr Horizon,$50
@horizonOk:
    mov di,PageStart
    mov ax,word ptr Horizon
    mov bx,$54
    mul bx
    add di,ax
    mov bx,word ptr Horizon
    shl bx,2
    mov dx,$60
    sub dx,word ptr Horizon
    mov ax,SegA000
    mov es,ax
    mov ds,ax
    cld
@skyRow:
    db $66; mov ax,word ptr cs:SkyRows[bx]
    add bx,4
    mov cx,$15
    db $66; rep stosw
    dec dx
    jne @skyRow
    mov dx,$3CE
    mov ax,$4105
    out dx,ax
    mov dx,4
    mov ax,$50
    mov bx,$80
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    add di,dx
    add si,bx
    mov cx,ax
    rep movsb
    mov dx,$3CE
    mov ax,$4005
    out dx,ax
    pop ds
  end
end;

{ 3:3A2B. Brings the 256 by 256 view of the map (FloorViewSel) up to the player's block, a row or column at a time,
  from the block map (BlockMapSel) and the 32 by 32 blocks (BlocksSel). }
procedure UpdateMap; near;
var
  X, Y, OX, OY, J, Unused1, Unused2, T: Word;
  C: Byte;
begin
  X := (JazzX shr $B) and $1FFF;
  Y := (JazzY shr $B) and $1FFF;
  OX := X;
  OY := Y;
  if OX < CurX then
    repeat
      for J := OY to OY + $FF do
      begin
        T := Mem[BlockMapSel:CurX shr 5 + (J and $1FFF) shr 5 shl 8] shl $A;
        C := Mem[BlocksSel:(CurX and $1F) + T + (J and $1F) shl 5];
        Mem[FloorViewSel:(CurX and $FF) + (J and $1FFF) shl 8] := C
      end;
      Dec(CurX);
      asm
        and CurX,$1FFF                  { an AND in place, as in the exe }
      end
    until OX = CurX
  else if OX > CurX then
    repeat
      for J := OY to OY + $FF do
      begin
        T := Mem[BlockMapSel:(CurX + $FF) shr 5 + (J and $1FFF) shr 5 shl 8] shl $A;
        C := Mem[BlocksSel:((CurX + $FF) and $1F) + T + (J and $1F) shl 5];
        Mem[FloorViewSel:((CurX + $FF) and $FF) + J shl 8] := C
      end;
      Inc(CurX);
      asm
        and CurX,$1FFF                  { an AND in place, as in the exe }
      end
    until OX = CurX;
  OX := X;
  OY := Y;
  if OY < CurY then
    repeat
      for J := OX to OX + $FF do
      begin
        T := Mem[BlockMapSel:(J and $1FFF) shr 5 + CurY shr 5 shl 8] shl $A;
        C := Mem[BlocksSel:(J and $1F) + T + (CurY and $1F) shl 5];
        Mem[FloorViewSel:(J and $FF) + CurY shl 8] := C
      end;
      Dec(CurY);
      asm
        and CurY,$1FFF                  { an AND in place, as in the exe }
      end
    until OY = CurY
  else if OY > CurY then
    repeat
      for J := OX to OX + $FF do
      begin
        T := Mem[BlockMapSel:(J and $1FFF) shr 5 + (CurY + $FF) shr 5 shl 8] shl $A;
        C := Mem[BlocksSel:(J and $1F) + T + ((CurY + $FF) and $1F) shl 5];
        Mem[FloorViewSel:(J and $FF) + (CurY + $FF) shl 8] := C
      end;
      Inc(CurY);
      asm
        and CurY,$1FFF                  { an AND in place, as in the exe }
      end
    until OY = CurY
end;

{ 3:3D4C. Starts the view of the map at the player, then moves him 8 blocks across so that UpdateMap copies the
  whole view. }
procedure InitMap; near;
var
  Unused: Integer;                      { written, never read }
begin
  Unused := 0;
  CurX := (JazzX shr $B) and $1FFF;
  CurY := (JazzY shr $B) and $1FFF;
  Inc(JazzX, $80000);
  UpdateMap
end;

{ 3:3DD3. Turns the palette's cycling ranges a step and, unless a fade runs, sets the changed colours. }
procedure CycleColors; near;
var
  P: Word;
  Unused1, Unused2, Unused3, Unused4: Word;

  { 3:3D9A. Turns the 16 colours from Start of BlendPalette by one. }
  procedure Rotate(Start: Word); near;
  begin
    asm
      mov bx,word ptr Start
      xor si,si
      mov di,3
      cld
      mov cx,$10
@nextColour:
      cmp di,$2D
      jle @srcOk
      sub di,di
@srcOk:
      cmp si,$2D
      jle @dstOk
      sub si,si
@dstOk:
      mov ax,word ptr BlendPalette[bx+di]
      mov word ptr BlendPalette[bx+si],ax
      mov al,byte ptr BlendPalette[bx+di+2]
      mov byte ptr BlendPalette[bx+si+2],al
      add di,3
      add si,3
      loop @nextColour
    end
  end;

begin
  if not AnimateColors then
    Exit;
  P := Ofs(BlendPalette[0][$240]);
  Rotate($150);
  Rotate($240);
  Rotate($270);
  Rotate($2A0);
  Rotate($2D0);
  if not Fading then
    asm
      mov si,word ptr P
      mov cx,$C0
      mov dx,$3C8
      mov al,$C0
      out dx,al
      inc dl
      cld
      cmp SlowColors,1
      jne @fastOut1
@slowOut1:
      lodsb
      out dx,al
      loop @slowOut1
      jmp @secondRange
@fastOut1:
      outsb
      loop @fastOut1
@secondRange:
      mov si,word ptr P
      sub si,$F0
      dec dl
      mov al,$70
      out dx,al
      inc dl
      mov cx,$30
      cmp SlowColors,1
      jne @fastOut2
@slowOut2:
      lodsb
      out dx,al
      loop @slowOut2
      jmp @colorsSet
@fastOut2:
      outsb
      loop @fastOut2
@colorsSet:
    end
end;

{ 3:3E52. Sets the screen's split line to row $18F (below the screen). }
procedure SetSplit; near; assembler;
asm
  mov bx,$18F
  mov dx,$3DA
@endRetrace:
  in al,dx
  test al,8
  jne @endRetrace
@startRetrace:
  in al,dx
  test al,8
  je @startRetrace
  cli
  mov dx,$3D4
  mov ah,bl
  mov al,$18
  out dx,ax
  mov ah,bh
  and ah,1
  shl ah,4
  mov al,7
  out dx,al
  inc dx
  in al,dx
  and al,$EF
  or al,ah
  out dx,al
  dec dx
  mov ah,bh
  and ah,2
  ror ah,3
  mov al,9
  out dx,al
  inc dx
  in al,dx
  and al,$BF
  or al,ah
  out dx,al
  sti
end;

{ 3:3E92. Sets the stage's screen: QuickUnchain or TweakMode as set up, rows of 84 bytes (also in the BIOS's
  column count), the split line off and a black border. }
procedure StageMode; near;
var
  Unused: Word;
begin
  if QuickModeX then
    QuickUnchain
  else if FullUnchain then
    TweakMode;
  Mem[Seg0040:$4A] := $2A;
  PortW[$3D4] := $2A13;
  SetSplit;
  SetBorder(0)
end;

{ 3:3ECF. While BonusShakeTime is 1 to $28, pulls apart rows 19 to 34, where GET n GEMS and QUIT Y/N are written:
  by turns a row left and the next right, the first pair by BonusShakeTime bytes, each next pair by one less. }
procedure Shake; near;
var
  Unused, Count: Word;
begin
  asm
    mov bx,BonusShakeTime
    cmp bx,0
    js @noShake
    je @noShake
    cmp bx,$28
    ja @noShake
    mov dx,$3CE
    mov ax,$5905
    out dx,ax
    mov dx,$3C4
    mov ax,$F02
    out dx,ax
    mov dx,$63C
    add dx,PageStart
    push ds
    mov ax,SegA000
    mov es,ax
    mov ds,ax
    mov word ptr Count,8
@rowPair:
    mov cx,$54
    sub cx,bx
    mov si,dx
    mov di,dx
    add si,bx
    rep movsb
    add dx,$54
    mov cx,$54
    sub cx,bx
    add dx,$54
    mov si,dx
    mov di,dx
    add di,bx
    std
    rep movsb
    cld
    sub dx,$54
    dec bx
    je @shakeDone
    add dx,$54
    dec word ptr Count
    jne @rowPair
@shakeDone:
    mov dx,$3CE
    mov ax,$4005
    out dx,ax
    pop ds
@noShake:
  end;
  Inc(BonusShakeTime)
end;

{ 3:3F43. Turns and moves the player a step at a time, stopped by walls; then acts on what it hit. }
procedure MovePlayer; near;
var
  StepX, StepY, I, Steps: Integer;
  MovedX, MovedY, PX, PY: LongInt;
  BlkX: Word;
  SubX: Integer;
  BlkY: Word;
  SubY: Integer;
  Block: Word;
  Tile, Kind, Hit: Byte;
  Unused: Word;
begin
  Inc(Angle, TurnSpeed);
  asm
    and Angle,$1FF                      { an AND in place, as in the exe }
  end;
  StepX := Sine[Angle * 2] div $80;
  StepY := -Sine[((Angle + $80) and $1FF) * 2] div $80;
  Steps := Speed - JumpRise div $10;
  if Steps < 0 then
  begin
    StepX := -StepX;
    StepY := -StepY;
    Steps := -Steps
  end;
  Hit := 0;
  MovedX := 0;
  MovedY := 0;
  PX := (JazzX + $40000) and $FFFFFF + StepX;
  PY := (JazzY + $40000) and $FFFFFF + StepY;
  BlkX := PX shr $10;
  SubX := (PX shr $B) and $1F;
  BlkY := PY shr $10;
  SubY := (PY shr $B) and $1F;
  if Steps > 0 then
    for I := 0 to Steps - 1 do
    begin
      if StepX <> 0 then
      begin
        Inc(PX, StepX);
        BlkX := PX shr $10;
        SubX := (PX shr $B) and $1F;
        Block := Mem[BlockMapSel:BlkY shl 8 + BlkX];
        Tile := Mem[BlocksSel:Block shl $A + SubX + SubY shl 5];
        Kind := TileKinds[Tile shr 4];
        if (Kind = 1) or (FloorZoom < $212) and (Kind = 2) then
        begin
          Dec(PX, StepX);
          BlkX := PX shr $10;
          SubX := (PX shr $B) and $1F;
          StepX := 0;
          if Hit = 0 then
            Hit := Kind
        end
        else
        begin
          Inc(MovedX, StepX);
          if Hit = 0 then
            Hit := Kind
        end
      end
      else
      begin
        BlkX := PX shr $10;
        SubX := (PX shr $B) and $1F
      end;
      if StepY <> 0 then
      begin
        Inc(PY, StepY);
        BlkY := PY shr $10;
        SubY := (PY shr $B) and $1F;
        Block := Mem[BlockMapSel:BlkY shl 8 + BlkX];
        Tile := Mem[BlocksSel:Block shl $A + SubX + SubY shl 5];
        Kind := TileKinds[Tile shr 4];
        if (Kind = 1) or (FloorZoom < $212) and (Kind = 2) then
        begin
          Dec(PY, StepY);
          BlkY := PY shr $10;
          SubY := (PY shr $B) and $1F;
          StepY := 0;
          if Hit = 0 then
            Hit := Kind
        end
        else
        begin
          Inc(MovedY, StepY);
          if Hit = 0 then
            Hit := Kind
        end
      end
      else
      begin
        BlkY := PY shr $10;
        SubY := (PY shr $B) and $1F
      end
    end
  else
  begin
    Block := Mem[BlockMapSel:BlkY shl 8 + BlkX];
    Tile := Mem[BlocksSel:Block shl $A + SubX + SubY shl 5];
    Hit := TileKinds[Tile shr 4]
  end;
  if Hit <> 0 then
    case Hit of
    1:
      if (Speed > $C) and (CrashTime = 0) then
      begin
        CrashTime := 1;
        CrashSprite := $26;
        CrashPhase := FrameCount and 3;
        Speed := -Speed;
        BoostTime := 0;
        Keys[KeyMap[4]] := False
      end;
    2, 3:
      if FloorZoom > $212 then
        if BoostTime > 0 then
        begin
          if Speed > $A then
            Speed := $A
        end
        else if Speed > 5 then
          Speed := 5;
    4:
      if FloorZoom > $212 then
      begin
        BonusIdleTime := 0;
        if FloorZoomStep >= 8 then
        begin
          FloorZoom := $258;
          JumpRise := 0;
          FloorZoomStep := -8;
          JumpRiseStep := -4;
          JumpPhase := FrameCount and 7;
          if SpeakerOnly then
            PlayEffect($21)
          else
            PlayEffect(1)
        end
      end;
    5:
      if FloorZoom > $212 then
      begin
        Inc(Angle);
        SavedAngle := Angle;
        if TurnSpeed < 8 then
          Inc(TurnSpeed)
      end
    end;
  JazzX := (JazzX + MovedX) and $FFFFFF;
  JazzY := (JazzY + MovedY) and $FFFFFF;
  JazzBlockX := JazzX shr $10;
  JazzBlockY := JazzY shr $10
end;

{ 3:44F7. The bonus stage, from loading BONUSMAP to the end of its fade. }
procedure PlayBonus;
var
  Unused1, Unused2, Unused3, Unused4: Word;
  I: Integer;
  Unused5: array[0..1] of Byte;
  Code, Dir: Byte;
  Unused6: array[0..7] of Byte;
begin
  SavedFrame := FrameCount;
  PackedSelector := BufferSelectors[1];
  FloorViewSel := BufferSelectors[3];
  BlocksSel := BufferSelectors[5];
  BlockMapSel := BufferSelectors[2];
  ObjectMapSel := BufferSelectors[4];
  if SoundOn then
  begin
    FreeSamples;
    StopMusic;
    Sound1C
  end;
  StageMode;
  FillBytes(@Samples[1], $C00, 0);
  asm                                   { the top 66 rows of both pages cleared }
    mov es,SegA000
    xor di,di
    mov cx,$AD4
    mov dx,$3C4
    mov ax,$F02
    out dx,ax
    cld
    xor ax,ax
    rep stosw
    mov di,$4440
    mov cx,$AD4
    rep stosw
  end;
  LoadSprites('BONUS.000');
  LoadMap;
  if SoundOn then
  begin
    LoadSong(LevelSong);
    LoadSamples;
    MusicLevel := MusicVolume;
    EffectLevel := EffectVolume;
    StartMusic
  end
  else
    SongLoaded := False;
  MakeTables;
  Angle := 0;
  SlowMotion := False;
  Speed := 0;
  TurnSpeed := 0;
  Unread2888 := False;
  FloorZoom := $258;
  Unread289C := $2F06;
  Unread289E := Unread289C;
  JazzBlockX := StartBlockX + $40 - $B;
  JazzBlockY := StartBlockY + $40 - 3;
  JazzX := LongInt(Integer(JazzBlockX)) shl $10 - $8000;
  JazzY := LongInt(Integer(JazzBlockY)) shl $10 - $8000;
  InitMap;
  FloorZoomStep := $14;
  FrameCount := 0;
  JumpRise := 0;
  JumpRiseStep := 5;
  BoostTime := 0;
  CrashTime := 0;
  TicksLeft := $45;
  SavedTime := $C9;
  LevelExit := 0;
  Ending := 0;
  BonusGems := 0;
  GemsShown := 1;
  Unread0190 := 1;
  Unread0192 := 1;
  FillBytes(@Sparks, $400, 0);
  Unread288A := 0;
  BonusIdleTime := 0;
  Angle := $180;
  IntroTime := $40;
  asm                                   { the first page cleared, and the palette black }
    cld
    mov es,SegA000
    xor di,di
    xor ax,ax
    mov cx,$2220
    rep stosw
    les di,CurrentPalette
    mov cx,$180
    xor ax,ax
    rep stosw
  end;
  Move(MainPalette, PaletteStorage, $300);
  StartPaletteTransition(@PaletteStorage, @BlendPalette, $1F);
  Tops[0] := $2B;
  Tops[1] := $2B;
  FrameCount := 1;
  OddFrame := True;
  BonusText := Chr(TimeLeft div 60 + $30) + ':' + Chr(TimeLeft mod 60 div 10 + $30) +
    Chr(TimeLeft mod 10 + $30);
  PageStart := $4440;
  DrawText($E6, 0, BonusText);
  DrawSky($2B);
  PageStart := 0;
  DrawText($E6, 0, BonusText);
  DrawSky($2B);
  if MacroSlot > 0 then
    DrawText($82, $B4, 'demo');
  FloorOriginX := JazzX * $20 + FloorOffset;
  FloorOriginY := JazzY * $20 + FloorOffset;
  DrawFloorMedium;
  DrawObjects;
  Inc(FrameCount);
  OddFrame := Boolean(FrameCount and 1);
  Str(GemsNeeded, BonusText);
  BonusText := 'GET ' + BonusText + ' GEMS';
  PageStart := $4440;
  DrawText($50, $14, BonusText);
  PageStart := 0;
  DrawText($50, $14, BonusText);
  BonusShakeTime := -$B4;
  if SoundOn then
    for I := 0 to Channels - 1 do
      StopVoice(Voices[I]);
  SavedAngle := Angle;
  FillBytes(@Keys, $60, 0);
  Unread2F50 := 0;
  SinceFire := 0;
  if Test8086 = 2 then
    FloorMode := 0
  else
    FloorMode := 1;
  repeat
    if IntroTime > 0 then
    begin
      Dec(IntroTime);
      Dec(Angle, 4)
    end
    else
    begin
      if FrameCount and 3 = 0 then
        if MacroSlot > 0 then
        begin
          Code := Macro[MacroPos];
          Inc(MacroPos);
          JoyX := Code and 3 - 1;
          JoyY := Code shr 2 and 3 - 1;
          FirePressed := Code and $10 = $10;
          JumpPressed := Code and $40 = $40;
          if Code and $80 = $80 then
          begin
            LevelExit := 1;
            Ending := 1;
            MacroSlot := 0;
            FillBytes(@PaletteStorage, $300, 0);
            StartPaletteTransition(@PaletteStorage, @BlendPalette, $3F);
            LivesLeft := 0
          end
        end
        else if JoystickOn = 1 then
        begin
          ReadJoystick;
          if JoyBit($10) then
          begin
            if not Buttons[0] then
              FirePressed := True;
            Buttons[0] := True
          end
          else
          begin
            FirePressed := False;
            Buttons[0] := False
          end;
          if JoyBit($20) then
          begin
            if not Buttons[1] then
              JumpPressed := True;
            Buttons[1] := True
          end
          else
          begin
            Buttons[1] := False;
            JumpPressed := False
          end;
          if JoyBit($80) then
          begin
            if not Buttons[3] then
            begin
              FirePressed := True;
              SinceFire := 2
            end;
            Buttons[3] := True
          end
          else
            Buttons[3] := False;
          if MacroSlot < 0 then
          begin
            Dir := JoyX + 1;
            Code := Dir;
            Dir := JoyY + 1;
            Code := Code + Dir shl 2;
            if FirePressed then
              Code := Code + $10;
            if JumpPressed then
              Code := Code + $40;
            if (Ending > 0) or (Word(MacroPos) >= $3FF) then
            begin
              Code := Code + $80;
              Macro[MacroPos] := Code;
              Inc(MacroPos);
              SaveMacro(-MacroSlot);
              MacroSlot := 0
            end
            else
            begin
              Macro[MacroPos] := Code;
              Inc(MacroPos)
            end
          end
        end
        else
          asm                           { one zeroed ax for five stores: Pascal's code zeroes it for each }
            xor ax,ax
            mov JoyX,ax
            mov JoyY,ax
            mov FirePressed,al
            mov JumpPressed,al
            mov SwitchPressed,al
          end;
      if Ending > 0 then
        asm                             { one zeroed ax for six stores, as above }
          xor ax,ax
          mov JoyX,ax
          mov BoostTime,ax
          mov JoyY,ax
          mov FirePressed,al
          mov JumpPressed,al
          mov SwitchPressed,al
        end
      else
      begin
        Unread2F54 := Boolean(FrameCount shr 1 and 1);
        if (JoystickOn = 1) and (JoyX = 0) then
          Unread2F50 := 0;
        IsBraking := False;
        if (Keys[KeyMap[2]] or (JoyX = -1)) and (CrashTime = 0) then
        begin
          BonusIdleTime := 0;
          if JoyX = -1 then
          begin
            if (TurnSpeed > -4) and (FrameCount and 3 = 0) then
              Dec(TurnSpeed)
          end
          else if TurnSpeed > -5 then
            Dec(TurnSpeed, Byte(OddFrame))
        end
        else if not Keys[KeyMap[3]] and (JoyX <> 1) and (TurnSpeed < 0) then
          Inc(TurnSpeed);
        if (Keys[KeyMap[3]] or (JoyX = 1)) and (CrashTime = 0) then
        begin
          BonusIdleTime := 0;
          if JoyX = 1 then
          begin
            if (TurnSpeed < 4) and (FrameCount and 3 = 0) then
              Inc(TurnSpeed)
          end
          else if TurnSpeed < 5 then
            Inc(TurnSpeed, Byte(OddFrame))
        end
        else if not Keys[KeyMap[2]] and (JoyX <> -1) and (TurnSpeed > 0) then
          Dec(TurnSpeed, Byte(OddFrame));
        if Keys[KeyMap[4]] and (CrashTime = 0) then
        begin
          BonusIdleTime := 0;
          BoostTime := $3C;
          Keys[KeyMap[4]] := False
        end;
        Inc(SinceFire);
        if SinceFire > $2710 then
          SinceFire := $3E8;
        if (Keys[KeyMap[0]] or FirePressed) and (CrashTime = 0) then
        begin
          if Byte(SinceFire) in [2..5] then
          begin
            BoostTime := $3C;
            FirePressed := False;
            Keys[KeyMap[0]] := False
          end;
          SinceFire := 0;
          BonusIdleTime := 0;
          if Speed < $A then
            Inc(Speed, Byte(OddFrame))
        end
        else if not Keys[KeyMap[1]] and (JoyY <> 1) and (BoostTime = 0) and (Speed > 0) and
          (FrameCount and 3 = 1) then
          Dec(Speed);
        if Keys[KeyMap[1]] or (JoyY = 1) then
        begin
          BonusIdleTime := 0;
          if Speed > -8 then
          begin
            if FloorZoom = $258 then
            begin
              if (Speed > 7) and not IsBraking then
              begin
                if SpeakerOnly then
                  PlayEffect($22)
                else
                  PlayEffect(2);
                Speed := 7
              end;
              if Speed > -2 then
                IsBraking := True;
              if FirePressed then
                IsBraking := False
            end;
            Dec(Speed, Byte(OddFrame))
          end
        end
        else if not Keys[KeyMap[0]] and (Speed < 0) then
          Inc(Speed, Byte(OddFrame));
        if Keys[KeyMap[6]] or JumpPressed then
        begin
          BonusIdleTime := 0;
          if (CrashTime = 0) and (FloorZoomStep >= 8) then
          begin
            FloorZoom := $258;
            JumpRise := 0;
            FloorZoomStep := -8;
            JumpRiseStep := -4;
            JumpPhase := FrameCount and 7;
            if SpeakerOnly then
              PlayEffect($21)
            else
              PlayEffect(1)
          end
        end;
        if Keys[$19] and (BonusShakeTime > $26) then { P: the pause, its text falling in }
        begin
          SavedTime := TimeLeft;
          SavedTicks := TicksLeft;
          PauseFrame := FrameCount;
          PausePage := OddFrame;
          PauseStep := -13;
          PauseY := $BB;
          if SoundOn then
          begin
            if SongLoaded then
              PauseSound;
            Sound1C
          end;
          repeat
            if PausePage then
              PageStart := $4440
            else
              PageStart := 0;
            if FloorMode = 0 then
              DrawFloorCoarse
            else if FloorMode = 1 then
              DrawFloorMedium
            else
              DrawFloorFine;
            DrawSky(Tops[Byte(PausePage)]);
            DrawObjects;
            DrawText($7C, PauseY, 'PAUSE');
            if PausePage then
              Tops[0] := $21
            else
              Tops[1] := $21;
            Inc(PauseY, PauseStep);
            if PausePage = OddFrame then
              Inc(PauseStep);
            Inc(PauseFrame);
            asm
              xor PausePage,1           { an XOR in place, as in the exe }
            end;
            WaitRetrace
          until PauseStep = 0;
          WaitKey;
          if SoundOn and SongLoaded then
            StartMusic;
          BonusShakeTime := -1;
          Tops[0] := $21;
          Tops[1] := $21;
          TimeLeft := SavedTime;
          TicksLeft := SavedTicks
        end;
        if Keys[$58] then               { F12 lets all keys go }
          FillBytes(@Keys, $60, 0);
        AdjustVolume;
        if Keys[$3B] then               { F1 }
        begin
          Inc(FloorMode);
          if FloorMode > 2 then
            FloorMode := 0;
          Keys[$3B] := False
        end;
        if Keys[$14] then               { T: slow motion }
        begin
          Keys[$14] := False;
          SlowMotion := SlowMotion = False  { as in the exe: not SlowMotion compiles differently }
        end;
        if Keys[1] and (Ending = 0) and (BonusShakeTime > $26) then { Esc }
        begin
          Keys[1] := False;
          SavedTime := TimeLeft;
          SavedTicks := TicksLeft;
          PauseFrame := FrameCount;
          PausePage := OddFrame;
          if not OddFrame then
          begin
            PageStart := 0;
            DrawText($68, $14, QuitText);
            PageStart := $4440;
            DrawText($68, $14, QuitText)
          end
          else
          begin
            PageStart := $4440;
            DrawText($68, $14, QuitText);
            PageStart := 0;
            DrawText($68, $14, QuitText)
          end;
          FillBytes(@Keys, $60, 0);
          KeyHit := False;
          NoSound;
          repeat
            if SoundOn then
              PollSound
          until KeyHit;
          if Keys[$15] or Keys[$2C] then { Y or Z: both answer yes (Z is where Y is on a German keyboard) }
          begin
            LevelExit := 8;
            Ending := 1;
            FillBytes(@PaletteStorage, $300, 0);
            StartPaletteTransition(@PaletteStorage, @BlendPalette, $3F)
          end;
          if OddFrame then
            PageStart := $4440
          else
            PageStart := 0;
          BonusShakeTime := -1;
          Tops[0] := $21;
          Tops[1] := $21;
          TimeLeft := SavedTime;
          TicksLeft := SavedTicks
        end
      end
    end;
    if BoostTime > 0 then
    begin
      Dec(BoostTime);
      if (BoostTime > $14) and (Speed < $14) then
        Inc(Speed)
    end;
    if FloorZoomStep < 8 then
    begin
      if FrameCount and 7 = JumpPhase then
        Inc(JumpRiseStep);
      Inc(JumpRise, JumpRiseStep);
      if JumpRise > 0 then
        JumpRise := 0;
      if FrameCount and 3 = JumpPhase and 3 then
        Inc(FloorZoomStep);
      Inc(FloorZoom, FloorZoomStep);
      if FloorZoom > $258 then
        FloorZoom := $258
      else if FloorZoom < $190 then
        FloorZoom := $190
    end
    else
    begin
      FloorZoom := $258;
      JumpRise := 0
    end;
    if Ending > 0 then
    begin
      Inc(Ending);
      Speed := 0;
      if TurnSpeed < $1E then
        Inc(TurnSpeed)
    end;
    Inc(BonusIdleTime);
    MovePlayer;
    if (TimeLeft <> SavedTime) and (Ending = 0) then
    begin
      BonusText := Chr(TimeLeft div 60 + $30) + ':' + Chr(TimeLeft mod 60 div 10 + $30) +
        Chr(TimeLeft mod 10 + $30);
      PageStart := $4440;
      DrawText($E6, 0, BonusText);
      PageStart := 0;
      DrawText($E6, 0, BonusText);
      if (TimeLeft <= 0) and (Ending = 0) then
      begin
        Ending := 1;
        LevelExit := 3
      end;
      SavedTime := TimeLeft
    end
    else if TimeLeft <= 0 then
    begin
      if Ending = $1E then
      begin
        FillBytes(@PaletteStorage, $300, 0);
        StartPaletteTransition(@PaletteStorage, @BlendPalette, $1F);
        if SpeakerOnly then
          PlayEffect($24)
        else
          PlayEffect(4)
      end;
      DrawText($78, $28, 'TIME UP')
    end;
    if GemsShown <> BonusGems then
    begin
      if BonusGems > $3E7 then
        BonusGems := $3E7;
      if BonusGems > GemsShown then
        Inc(GemsShown)
      else if BonusGems < GemsShown then
        Dec(GemsShown);
      Str(GemsShown:2, BonusText);
      Str(GemsNeeded:2, NeedText);
      if BonusText[1] = ' ' then
        BonusText[1] := '0';
      if NeedText[1] = ' ' then
        NeedText[1] := '0';
      BonusText := '!' + BonusText + '/' + NeedText;
      PageStart := $4440;
      DrawText(0, 0, BonusText);
      PageStart := 0;
      DrawText(0, 0, BonusText)
    end;
    if OddFrame then
      PageStart := $4440
    else
      PageStart := 0;
    UpdateMap;
    FloorOriginX := JazzX * $20 + FloorOffset;
    FloorOriginY := JazzY * $20 + FloorOffset;
    if FloorMode = 0 then
      DrawFloorCoarse
    else if FloorMode = 1 then
      DrawFloorMedium
    else
      DrawFloorFine;
    DrawSky(Tops[Byte(OddFrame)]);
    if BonusShakeTime < $28 then
      Shake;
    DrawObjects;
    if MacroSlot > 0 then
      DrawText($82, $B4, 'demo');
    if SpeakerOnly and (SpeakerLength > 0) then
      Sound(SpeakerTone)
    else
      NoSound;
    if SoundOn and (Ending > 0) then
    begin
      if MusicLevel > 3 then
        Dec(MusicLevel, 4)
      else
        MusicLevel := 0;
      SetMusicVolume(MusicLevel)
    end;
    if SoundOn and not SpeakerOnly then
      PollSound;
    asm                                 { shows the page just drawn, then waits for the retrace }
      mov dx,$3DA
@endRetrace1:
      in al,dx
      test al,8
      jne @endRetrace1
      mov dx,$3D4
      mov bx,PageStart
      mov ah,bh
      mov al,$C
      out dx,ax
      mov ah,bl
      mov al,$D
      out dx,ax
      mov dx,$3DA
@startRetrace1:
      in al,dx
      test al,8
      je @startRetrace1
    end;
    CycleColors;
    AdvancePaletteDirect;
    if SlowMotion then
    begin
      asm
        mov dx,$3DA
@endRetrace2:
        in al,dx
        test al,8
        jne @endRetrace2
@startRetrace2:
        in al,dx
        test al,8
        je @startRetrace2
      end;
      AdvancePaletteDirect;
      if SoundOn then
        PollSound
    end;
    SpeakerTick;
    Inc(FrameCount);
    OddFrame := Boolean(FrameCount and 1)
  until Ending > $3C;
  NoSound;
  SavedTime := TimeLeft;
  while Fading do
  begin
    asm
      mov dx,$3DA
@endRetrace3:
      in al,dx
      test al,8
      jne @endRetrace3
@startRetrace3:
      in al,dx
      test al,8
      je @startRetrace3
    end;
    AdvancePalette;
    if SoundOn then
    begin
      if MusicLevel > 3 then
        Dec(MusicLevel, 4)
      else
        MusicLevel := 0;
      SetMusicVolume(MusicLevel);
      PollSound
    end
  end;
  if SoundOn and (MusicLevel > 1) then
    repeat
      asm
        mov dx,$3DA
@endRetrace4:
        in al,dx
        test al,8
        jne @endRetrace4
@startRetrace4:
        in al,dx
        test al,8
        je @startRetrace4
      end;
      if MusicLevel > 8 then
        Dec(MusicLevel, 8)
      else
        MusicLevel := 1;
      SetMusicVolume(MusicLevel);
      PollSound
    until MusicLevel = 1;
  if SoundOn then
  begin
    if SongLoaded then
      PauseSound;
    if SongLoaded then
      StopSong;
    StopMusic;
    FreeSamples
  end;
  FrameCount := SavedFrame;
  PackedSelector := BufferSelectors[1];
  if FullUnchain then
    Unchain
end;

end.
