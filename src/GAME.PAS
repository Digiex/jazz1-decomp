{ Game: Jazz Jackrabbit 1.3's start-up and exit procedure, loading a world and a level, the screenshot and the
timer (JAZZ.EXE, 1:0053-3F2F). Reconstructed from the executable's code. }
unit Game;
{$F+,G+,S-,R-,I-,V-}
interface

const
  DropStyle2 = False;                   { a switch of the makers', off here; the exe still tests it (LoadLevel) }
  Unread01B0: Boolean = False;          { cleared at start-up; written, never read }
  Cheat: String[8] = #$0C#$01#$0D#$05#$10#$0C#$01#$19;  { LAMEPLAY, each letter less $40 }
  Unread01BC: String[245] = '';         { never used; kept for the exe's layout }

var
  LevelFile: File;
  Unread2FE8: array[1..2] of Byte;      { never used; kept for the exe's layout }
  ExitIndex: Word;                      { the exit procedure's loop counter }
  SaveExit: Pointer;                    { ExitProc before ours }

procedure SplitScreen;
procedure GameExit;
function HeapFunc(Size: Word): Integer;
procedure StartGame;
procedure StartLevel;
procedure NewGame;
procedure SaveScreenshot;
procedure InstallTimer(Rate: Word);
procedure RemoveTimer;

implementation

uses Planet, Crt, SndCalls, Dos, VgaMode, JazzData, WinAPI, SndCard, JazzSfx, JazzVga, Joystick, Keyboard, Cutscene,
  JazzTile;

var
  Events: ^TEventList absolute EventData;
  KeepAsIs: array[0..255] of Byte absolute ShapeSprites; { by tile, from the level file: 0 lets LoadBlocks mark
                                        the bytes that repeat the first of their four, else the tile stays as it
                                        is; LoadBlocks sets 1 where it found none }
  Templ: array[0..$7E] of TTemplate absolute Templates;  { Templates as records }
  Masks: array[0..$124] of Pointer absolute SpriteMasks;
  Shades: array[0..255] of record R, G, B: Byte end absolute MainPalette;
  BufferWords: array[0..20] of record Lo, Hi: Word end absolute Buffers;

{ 1:0053. Copies 20,000 bytes of each of the screen's four planes from $BB08, where LoadSprites keeps sprites, to
  buffers 16 and 17. The copy wraps past $FFFF to offset 0. }
procedure SaveVideoSprites; near;
var
  S: Word;
begin
  S := BufferSelectors[16];
  asm
    push ds
    mov ds,SegA000
    mov es,word ptr S
    xor di,di
    cld
    mov dx,$3CE
    mov ax,4
    out dx,ax
    mov si,$BB08
    mov cx,$4E20
    rep movsb
    mov dx,$3CE
    mov ax,$104
    out dx,ax
    mov si,$BB08
    mov cx,$4E20
    rep movsb
    pop ds
  end;
  S := BufferSelectors[17];
  asm
    push ds
    mov ds,SegA000
    mov es,word ptr S
    xor di,di
    cld
    mov dx,$3CE
    mov ax,$204
    out dx,ax
    mov si,$BB08
    mov cx,$4E20
    rep movsb
    mov dx,$3CE
    mov ax,$304
    out dx,ax
    mov si,$BB08
    mov cx,$4E20
    rep movsb
    pop ds
  end
end;

{ 1:00B9. Copies them back into the four planes. }
procedure RestoreVideoSprites; near;
var
  S: Word;
begin
  S := BufferSelectors[16];
  asm
    push ds
    mov es,SegA000
    mov ds,word ptr S
    xor si,si
    cld
    mov dx,$3C4
    mov ax,$102
    out dx,ax
    mov di,$BB08
    mov cx,$4E20
    rep movsb
    mov dx,$3C4
    mov ax,$202
    out dx,ax
    mov di,$BB08
    mov cx,$4E20
    rep movsb
    pop ds
  end;
  S := BufferSelectors[17];
  asm
    push ds
    mov es,SegA000
    mov ds,word ptr S
    xor si,si
    cld
    mov dx,$3C4
    mov ax,$402
    out dx,ax
    mov di,$BB08
    mov cx,$4E20
    rep movsb
    mov dx,$3C4
    mov ax,$802
    out dx,ax
    mov di,$BB08
    mov cx,$4E20
    rep movsb
    pop ds
  end
end;

{ 1:011F. Sets up the game's screen: start address $0AD4, 42 columns ($54 bytes a line), and the split at scan
  line $14D (row 167), below which the panel is shown from offset 0, unpanned. }
procedure SplitScreen;
var
  W: Word;
begin
  { the start address, set outside the vertical retrace; then the pel panning to 0 }
  asm
    mov dx,$3DA
@waitNoRetrace:
    in al,dx
    test al,8
    jne @waitNoRetrace
    mov dx,$3D4
    mov bx,$AD4
    mov ah,bh
    mov al,$C
    out dx,ax
    mov ah,bl
    mov al,$D
    out dx,ax
    mov dx,$3DA
@waitRetrace:
    in al,dx
    test al,8
    je @waitRetrace
    mov dx,$3C0
    mov al,$33
    out dx,al
    mov al,0
    out dx,al
  end;
  Mem[Seg0040:$4A] := $2A;              { 42 columns: the BIOS's count, then the CRTC's offset (register $13) }
  PortW[$3D4] := $2A13;
  W := $4D18;                           { line compare (CRTC $18) $4D, with bit 8 set and bit 9 clear below: $14D }
  asm
    mov dx,$3D4
    mov al,7
    out dx,al
    inc dx
    in al,dx
    or al,$10
    out dx,al
    dec dx
    mov al,9
    out dx,al
    inc dx
    in al,dx
    and al,$3F
    out dx,al
    dec dx
    mov ax,word ptr W
    out dx,ax
    mov dx,$3DA
    in al,dx
    mov dx,$3C0                         { attribute mode $61: the panel below the split is not panned }
    mov al,$30
    out dx,al
    mov al,$61
    out dx,al
  end
end;

{ 1:01BA. Reads SPRITES.0ww's sprite list, MAINCHAR.000 (Jazz, I from 0), the world's sprites (I from 0) and
  FONTS.000 (I from $100), packing them into buffers 7 to 15 and the screen's spare memory from $BB08; then makes
  each sprite's drawing routine and the big font's letters. }
procedure LoadSprites(World: Integer); near;
var
  I: Integer;
  FontCount, Size, Last: Word;
  Id, H: Integer;
  ScreenOfs, PlaneSize, MaskSize, BufS, BufO, Unused: Word;
  F: File;
  Unused2: array[0..127] of Byte;       { a file variable's room }
  S: String[3];
  Sel, N: Word;
  ScreenLong, Total: LongInt;
  W, H2: Word;
  Unused3, P: Pointer;
begin
  ScreenOfs := $BB08;
  ScreenLong := ScreenOfs;
  SpriteVideoBytes := 0;
  UnreadC53E := 0;
  SpriteBytes := 0;
  SpriteBuf := 7;
  SpriteSeg := BufferSelectors[SpriteBuf];
  SpriteOfs := 0;
  FillBytes(@SpriteKinds, $24A, 0);
  FillBytes(@SpritePixels, $494, 0);
  FillBytes(@SpriteMasks, $494, 0);
  FillBytes(@Compiled, $494, 0);
  Str(World, S);
  if Length(S) = 1 then
    S := '00' + S
  else if Length(S) = 2 then
    S := '0' + S;
  { first only the world's sprite offsets, which say which of MAINCHAR's sprites it uses }
  OpenData('SPRITES.' + S, F);
  ReadData(F, SpriteTotal, 2);
  ReadData(F, SpriteOffsetX, SpriteTotal);
  ReadData(F, SpriteOffsetY, SpriteTotal);
  Close(F);
  Sel := BufferSelectors[1];
  OpenData('MAINCHAR.000', F);
  ReadData(F, N, 2);
  for I := 0 to N - 1 do
  begin
    ReadData(F, Id, 2);
    if Id = -1 then
      Continue;
    Widths[I] := Lo(Id);
    ReadData(F, H, 2);
    ReadData(F, Size, 2);
    ReadData(F, MaskSize, 2);
    ReadData(F, PlaneSize, 2);
    Heights[I] := Lo(H);
    { PlaneSize $FFFF: four planes of Size bytes, kept in a buffer a byte apart; else a mask, the pixels, and four
      planes put in video memory. A sprite whose offsets are both $FF is not used here and is skipped. }
    if PlaneSize = $FFFF then
    begin
      if (SpriteOffsetX[I] = $FF) and (SpriteOffsetY[I] = $FF) then
      begin
        Masks[I] := nil;
        SeekData(F, FilePos(F) + Size shl 2);
        Continue
      end;
      Masks[I] := nil;
      Total := SpriteOfs;
      Inc(Total, (Size + 1) shl 2);
      if Total >= $FA00 then
      begin
        Inc(SpriteBuf);
        if SpriteBuf > $F then
          FatalError(0, '');
        SpriteSeg := BufferSelectors[SpriteBuf];
        SpriteOfs := 0
      end;
      SpritePixels[I] := Ptr(SpriteSeg, SpriteOfs);
      Inc(SpriteBytes, (Size + 1) shl 2);
      Inc(SpriteOfs, (Size + 1) shl 2);
      BufS := Seg(SpritePixels[I]^);
      BufO := Ofs(SpritePixels[I]^);
      ReadData(F, Mem[BufS:BufO], Size);
      Inc(BufO, Size + 1);
      ReadData(F, Mem[BufS:BufO], Size);
      Inc(BufO, Size + 1);
      ReadData(F, Mem[BufS:BufO], Size);
      Inc(BufO, Size + 1);
      ReadData(F, Mem[BufS:BufO], Size);
      SpriteKinds[I] := 1
    end
    else if (SpriteOffsetX[I] = $FF) and (SpriteOffsetY[I] = $FF) then
      SeekData(F, FilePos(F) + MaskSize + Size + PlaneSize shl 2)
    else
    begin
      Total := SpriteOfs;
      Inc(Total, MaskSize);
      if Total >= $FA00 then
      begin
        Inc(SpriteBuf);
        if SpriteBuf > $F then
          FatalError(0, '');
        SpriteSeg := BufferSelectors[SpriteBuf];
        SpriteOfs := 0
      end;
      Masks[I] := Ptr(SpriteSeg, SpriteOfs);
      Inc(SpriteBytes, MaskSize);
      Inc(SpriteOfs, MaskSize);
      ReadData(F, Masks[I]^, MaskSize);
      Total := SpriteOfs;
      Inc(Total, Size);
      if Total >= $FA00 then
      begin
        Inc(SpriteBuf);
        if SpriteBuf > $F then
          FatalError(0, '');
        SpriteSeg := BufferSelectors[SpriteBuf];
        SpriteOfs := 0
      end;
      SpritePixels[I] := Ptr(SpriteSeg, SpriteOfs);
      Inc(SpriteBytes, Size);
      Inc(SpriteOfs, Size);
      ReadData(F, SpritePixels[I]^, Size);
      SelectPlane(0);
      ReadData(F, Mem[SegA000:ScreenOfs], PlaneSize);
      SelectPlane(1);
      ReadData(F, Mem[SegA000:ScreenOfs], PlaneSize);
      SelectPlane(2);
      ReadData(F, Mem[SegA000:ScreenOfs], PlaneSize);
      SelectPlane(3);
      ReadData(F, Mem[SegA000:ScreenOfs], PlaneSize);
      SpriteKinds[I] := ScreenOfs;
      Inc(SpriteVideoBytes, PlaneSize);
      Inc(ScreenOfs, PlaneSize);
      Inc(ScreenLong, PlaneSize)
    end
  end;
  Close(F);
  if IOResult <> 0 then
    FatalError(8, 'MAINCHAR.000');
  Str(World, S);
  if Length(S) = 1 then
    S := '00' + S
  else if Length(S) = 2 then
    S := '0' + S;
  OpenData('SPRITES.' + S, F);
  ReadData(F, SpriteTotal, 2);
  ReadData(F, SpriteOffsetX, SpriteTotal);
  ReadData(F, SpriteOffsetY, SpriteTotal);
  for I := 0 to SpriteTotal - 1 do
  begin
    ReadData(F, Id, 2);
    if Id = -1 then
      Continue;
    Widths[I] := Lo(Id);
    ReadData(F, H, 2);
    Heights[I] := Lo(H);
    ReadData(F, Size, 2);
    ReadData(F, MaskSize, 2);
    ReadData(F, PlaneSize, 2);
    { PlaneSize 0: the pixels alone; $FFFF and the rest as in MAINCHAR's loop above }
    if PlaneSize = 0 then
    begin
      Masks[I] := nil;
      Total := SpriteOfs;
      Inc(Total, Size);
      if Total >= $FA00 then
      begin
        Inc(SpriteBuf);
        if SpriteBuf > $F then
          FatalError(0, '');
        SpriteSeg := BufferSelectors[SpriteBuf];
        SpriteOfs := 0
      end;
      SpritePixels[I] := Ptr(SpriteSeg, SpriteOfs);
      Inc(SpriteBytes, Size);
      Inc(SpriteOfs, Size);
      ReadData(F, SpritePixels[I]^, Size);
      SpriteKinds[I] := 0
    end
    else if PlaneSize = $FFFF then
    begin
      Masks[I] := nil;
      Total := SpriteOfs;
      Inc(Total, (Size + 1) shl 2);
      if Total >= $FA00 then
      begin
        Inc(SpriteBuf);
        if SpriteBuf > $F then
          FatalError(0, '');
        SpriteSeg := BufferSelectors[SpriteBuf];
        SpriteOfs := 0
      end;
      SpritePixels[I] := Ptr(SpriteSeg, SpriteOfs);
      Inc(SpriteBytes, (Size + 1) shl 2);
      Inc(SpriteOfs, (Size + 1) shl 2);
      BufS := Seg(SpritePixels[I]^);
      BufO := Ofs(SpritePixels[I]^);
      ReadData(F, Mem[BufS:BufO], Size);
      Inc(BufO, Size + 1);
      ReadData(F, Mem[BufS:BufO], Size);
      Inc(BufO, Size + 1);
      ReadData(F, Mem[BufS:BufO], Size);
      Inc(BufO, Size + 1);
      ReadData(F, Mem[BufS:BufO], Size);
      SpriteKinds[I] := 1
    end
    else
    begin
      Total := SpriteOfs;
      Inc(Total, MaskSize);
      if Total >= $FA00 then
      begin
        Inc(SpriteBuf);
        if SpriteBuf > $F then
          FatalError(0, '');
        SpriteSeg := BufferSelectors[SpriteBuf];
        SpriteOfs := 0
      end;
      Masks[I] := Ptr(SpriteSeg, SpriteOfs);
      Inc(SpriteBytes, MaskSize);
      Inc(SpriteOfs, MaskSize);
      ReadData(F, Masks[I]^, MaskSize);
      Total := SpriteOfs;
      Inc(Total, Size);
      if Total >= $FA00 then
      begin
        Inc(SpriteBuf);
        if SpriteBuf > $F then
          FatalError(0, '');
        SpriteSeg := BufferSelectors[SpriteBuf];
        SpriteOfs := 0
      end;
      SpritePixels[I] := Ptr(SpriteSeg, SpriteOfs);
      Inc(SpriteBytes, Size);
      Inc(SpriteOfs, Size);
      ReadData(F, SpritePixels[I]^, Size);
      SelectPlane(0);
      ReadData(F, Mem[SegA000:ScreenOfs], PlaneSize);
      SelectPlane(1);
      ReadData(F, Mem[SegA000:ScreenOfs], PlaneSize);
      SelectPlane(2);
      ReadData(F, Mem[SegA000:ScreenOfs], PlaneSize);
      SelectPlane(3);
      ReadData(F, Mem[SegA000:ScreenOfs], PlaneSize);
      SpriteKinds[I] := ScreenOfs;
      Inc(SpriteVideoBytes, PlaneSize);
      Inc(ScreenOfs, PlaneSize);
      Inc(ScreenLong, PlaneSize)
    end
  end;
  {$I+}
  Close(F);
  {$I-}
  if IOResult <> 0 then
    FatalError(8, 'SPRITES.' + S);
  if ScreenLong > $FCBF then
    FatalError(7, '');
  if SpriteTotal > $FE then
    FatalError(0, '');
  { each sprite's drawing routine: from its copy in video memory, or from its planes }
  CompiledBytes := 0;
  for I := 0 to $124 do
    if SpritePixels[I] <> nil then
    begin
      if SpriteKinds[I] >= $BB08 then
      begin
        Size := CompileSprite(I, BufferSelectors[1], 0);
        Total := SpriteOfs;
        Inc(Total, Size);
        if Total >= $FA00 then
        begin
          Inc(SpriteBuf);
          if SpriteBuf > $F then
            FatalError(0, '');
          SpriteSeg := BufferSelectors[SpriteBuf];
          SpriteOfs := 0
        end;
        Compiled[I] := Ptr(CodeSelectors[SpriteBuf], SpriteOfs);
        CopyBytes(@Mem[BufferSelectors[1]:0], @Mem[SpriteSeg:SpriteOfs], Size);
        Inc(SpriteOfs, Size);
        Inc(CompiledBytes, Size)
      end
      else if Byte(SpriteKinds[I]) in [1, 3] then
      begin
        Size := CompileMasked(I, BufferSelectors[1], 0);
        Total := SpriteOfs;
        Inc(Total, Size);
        if Total >= $FA00 then
        begin
          Inc(SpriteBuf);
          if SpriteBuf > $F then
            FatalError(0, '');
          SpriteSeg := BufferSelectors[SpriteBuf];
          SpriteOfs := 0
        end;
        Compiled[I] := Ptr(CodeSelectors[SpriteBuf], SpriteOfs);
        CopyBytes(@Mem[BufferSelectors[1]:0], @Mem[SpriteSeg:SpriteOfs], Size);
        Inc(SpriteOfs, Size);
        Inc(CompiledBytes, Size)
      end
      else
        Compiled[I] := nil
    end
    else
      Compiled[I] := nil;
  OpenData('FONTS.000', F);
  ReadData(F, FontCount, 2);
  FontBase := $100;
  Sel := BufferSelectors[16];
  Last := FontCount + $100 - 1;
  if Last > $124 then
    Last := $124;
  for I := $100 to Last do
  begin
    ReadData(F, Id, 2);
    Widths[I] := Lo(Id);
    ReadData(F, H, 2);
    Heights[I] := Lo(H);
    ReadData(F, Size, 2);
    ReadData(F, MaskSize, 2);
    Masks[I] := nil;
    BufO := 0;
    ReadData(F, Mem[Sel:BufO], Size);
    Inc(BufO, Size + 1);
    ReadData(F, Mem[Sel:BufO], Size);
    Inc(BufO, Size + 1);
    ReadData(F, Mem[Sel:BufO], Size);
    Inc(BufO, Size + 1);
    ReadData(F, Mem[Sel:BufO], Size);
    SpriteKinds[I] := 3;
    SpritePixels[I] := Ptr(Sel, 0);
    Size := CompileMasked(I, BufferSelectors[1], 0);
    Total := SpriteOfs;
    Inc(Total, Size);
    if Total >= $FA00 then
    begin
      Inc(SpriteBuf);
      if SpriteBuf > $F then
        FatalError(0, '');
      SpriteSeg := BufferSelectors[SpriteBuf];
      SpriteOfs := 0
    end;
    Compiled[I] := Ptr(CodeSelectors[SpriteBuf], SpriteOfs);
    CopyBytes(@Mem[BufferSelectors[1]:0], @Mem[SpriteSeg:SpriteOfs], Size);
    Inc(SpriteOfs, Size);
    Inc(CompiledBytes, Size)
  end;
  Close(F);
  if IOResult <> 0 then
    FatalError(8, 'FONTS.000');
  PackedSelector := BufferSelectors[1];
  FontBlock := Ptr(BufferSelectors[16], $7D00);
  { the big font's shades: every colour $FF but $F0 to $F7, which become $F, $D, $B, 9, 6, 4, 2 and 0 }
  asm
    mov ax,ds
    mov es,ax
    mov di,offset ShadeTable
    mov cx,$80
    mov ax,$FFFF
    cld
    rep stosw
    mov di,offset ShadeTable
    mov byte ptr es:[di+$F0],$F
    mov byte ptr es:[di+$F1],$D
    mov byte ptr es:[di+$F2],$B
    mov byte ptr es:[di+$F3],9
    mov byte ptr es:[di+$F4],6
    mov byte ptr es:[di+$F5],4
    mov byte ptr es:[di+$F6],2
    mov byte ptr es:[di+$F7],0
  end;
  BigFontBytes := 0;
  ClearFont(0);
  LoadFont('FONTMN2', 0);
  CharWidths[0] := 8;
  Glyphs[0] := nil;
  GlyphOfs[0, 0] := $FFFF;
  for I := 1 to $3E do
  begin
    if GlyphOfs[0, I] = $FFFF then
      Continue;
    P := Ptr(FontSeg[0], GlyphOfs[0, I] + 4);
    { the letter's width and height, in the four bytes before its pixels }
    asm
      les di,P
      sub di,4
      mov ax,word ptr es:[di]
      mov word ptr W,ax
      mov ax,word ptr es:[di+2]
      mov word ptr H2,ax
    end;
    Size := W * H2;
    CharWidths[I] := W + 1;
    { its pixels through the shades }
    asm
      les di,P
      mov cx,word ptr Size
      cld
      mov bx,offset ShadeTable
@1:
      mov al,byte ptr es:[di]
      xlat
      stosb
      dec cx
      jne @1
    end;
    Size := CompileBlock(P^, W, H2, $FF, $80, BufferSelectors[1]);
    Total := SpriteOfs;
    Inc(Total, Size);
    if Total >= $FA00 then
    begin
      Inc(SpriteBuf);
      if SpriteBuf > $F then
        FatalError(0, '');
      SpriteSeg := BufferSelectors[SpriteBuf];
      SpriteOfs := 0
    end;
    Glyphs[I] := Ptr(CodeSelectors[SpriteBuf], SpriteOfs);
    Move(Mem[BufferSelectors[1]:0], Mem[SpriteSeg:SpriteOfs], Size);
    Inc(BigFontBytes, Size);
    Inc(SpriteOfs, Size);
    Inc(CompiledBytes, Size)
  end
end;

{ 1:1370. Reads LEVELl.www: the map, tiles, objects, events and the level's settings; Level's file must say it is
  that level. Objects' strength and settings follow the difficulty. }
{$I+}
procedure LoadLevel(World, Level: Integer); near;
var
  Unused1: array[1..3] of Word;
  Name, S1, S2: String;
  Unused2, Unused3, Key, Unused4: Integer;
  StarSpriteLo: Byte absolute StarSprite;
begin
  Str(World, S1);
  if Length(S1) = 1 then
    S1 := '00' + S1
  else if Length(S1) = 2 then
    S1 := '0' + S1;
  Str(Level, S2);
  S2[0] := #1;
  Name := 'LEVEL' + S2 + '.' + S1;
  OpenData(Name, LevelFile);
  SeekData(LevelFile, $13);
  ReadData(LevelFile, ReadId[1], $14);
  ReadId[0] := #$12;                    { only the first 18 of the 20 bytes are compared }
  if LevelId <> ReadId then
    FatalError(5, Name);
  ReadPacked(LevelFile, LevelMap^, $8000);
  ReadPacked(LevelFile, ShapeSprites, $100);
  ReadPacked(LevelFile, TileMasks, $800);
  FillBytes(@ClearMask, 8, 0);
  FillBytes(@SolidMask, 8, $FF);
  ReadPacked(LevelFile, PathData, $2000);
  ReadPacked(LevelFile, Templates, $FE0);
  SkipPacked(LevelFile, $7F0);
  ReadPacked(LevelFile, EventData^, $2000);
  SkipPacked(LevelFile, $800);
  SeekData(LevelFile, FilePos(LevelFile) + $24 + $6C + 9);
  ReadData(LevelFile, SampleRates, $40);
  ReadData(LevelFile, SampleNames, $120);
  ReadData(LevelFile, LevelSong, $D);
  ReadData(LevelFile, StartScene, $D);
  ReadData(LevelFile, EndScene, $D);
  SeekData(LevelFile, FilePos(LevelFile) + $27);
  ReadData(LevelFile, Mem[PackedSelector:0], $F);
  { the start (in tiles, made into PlayerX's and PlayerY's units), the next level and world, the jump, the time,
    the water's level, the idle delay and the bird's shot }
  asm
    mov ax,PackedSelector
    mov es,ax
    xor si,si
    seges
    lodsw
    shl ax,3
    mov StartX,ax
    seges
    lodsw
    shl ax,5
    mov StartY,ax
    seges
    lodsb
    mov NextLevel,al
    seges
    lodsb
    mov NextWorld,al
    seges
    lodsw
    mov JumpPower,ax
    seges
    lodsw
    mov TimeAllowed,ax
    seges
    lodsw
    mov WaterLevel,ax
    seges
    lodsw
    mov IdleDelay,ax
    seges
    lodsb
    mov BirdWeapon,al
  end;
  ReadPacked(LevelFile, PlayerSets, $160);
  ReadData(LevelFile, Mem[PackedSelector:0], 4);
  { the stars' event, the boss bar's sprite and two bytes never used }
  asm
    mov ax,PackedSelector
    mov es,ax
    xor si,si
    seges
    lodsb
    mov StarEvent,al
    seges
    lodsb
    mov BossBarSprite,al
    seges
    lodsb
    mov UnreadE411,al
    seges
    lodsb
    mov UnreadE412,al
  end;
  StarSpriteLo := Events^[StarEvent].EParts[0];
  ReadPacked(LevelFile, Weapons, $280);
  SkipPacked(LevelFile, $2A0);
  ReadData(LevelFile, Mem[PackedSelector:0], $19);
  { the level's kind and style, sprites and sounds }
  asm
    mov ax,PackedSelector
    mov es,ax
    xor si,si
    seges
    lodsb
    mov LevelKind,al
    seges
    lodsb
    mov LevelStyle,al
    seges
    lodsb
    mov CycleSprite,al
    seges
    lodsb
    mov RestartRed,al
    seges
    lodsb
    mov JumpEffect,al
    seges
    lodsb
    mov HurtEffect,al
    seges
    lodsb
    mov IdleEffect,al
    seges
    lodsb
    mov UnreadE43F,al
    seges
    lodsb
    mov PushEffect,al
    seges
    lodsb
    mov TallyEffect,al
    seges
    lodsb
    mov TallyEndEffect,al
    seges
    lodsb
    mov UnreadE443,al
    seges
    lodsb
    mov BirdLostEffect,al
    seges
    lodsb
    mov BonusEffect,al
    seges
    lodsb
    mov UnreadE446,al
    seges
    lodsb
    mov UnreadE447,al
    seges
    lodsb
    mov FourthWeaponKind,al
    seges
    lodsb
    mov GuardSprite,al
    seges
    lodsb
    mov BubbleLeft,al
    seges
    lodsb
    mov BubbleRight,al
    seges
    lodsb
    mov BirdLeft,al
    seges
    lodsb
    mov BirdRight,al
    seges
    lodsb
    mov UnreadE474,al
    seges
    lodsb
    mov Icy,al
    seges
    lodsb
    mov PowerUpSprite,al
  end;
  if DropStyle2 and (LevelStyle = 2) then
    LevelStyle := 0;
  ReadPacked(LevelFile, UnreadE47E, $20);
  ReadData(LevelFile, Mem[PackedSelector:0], $13);
  { the key (the level and world), the enemy totals by difficulty (100 for a negative one), the item total and the
    BLOCKS file's extension (Version) }
  asm
    mov ax,PackedSelector
    mov es,ax
    xor si,si
    cld
    seges
    lodsw
    mov UnreadE5EE,ax
    seges
    lodsb
    mov UnreadE5F0,al
    seges
    lodsw
    mov word ptr Key,ax
    seges
    lodsw
    and ax,ax
    jns @easyKept
    mov ax,$64
@easyKept:
    mov EnemyTotalEasy,ax
    seges
    lodsw
    and ax,ax
    jns @mediumKept
    mov ax,$64
@mediumKept:
    mov EnemyTotalMedium,ax
    seges
    lodsw
    and ax,ax
    jns @hardKept
    mov ax,$64
@hardKept:
    mov EnemyTotalHard,ax
    seges
    lodsw
    mov ItemTotal,ax
    mov ax,word ptr es:[si]
    mov word ptr Version,ax
    mov ax,word ptr es:[si+2]
    mov word ptr Version[2],ax
    mov ax,word ptr es:[si+4]
    mov word ptr Version[4],ax
  end;
  Key := Key xor $4D2;                  { low byte the level, high byte the world }
  if (Key and $FF <> Level) or (Key div $100 <> World) then
    FatalError(8, Name);
  if Version = '9.999' then             { '999': the world's own BLOCKS file }
    Version := '999';
  Close(LevelFile);
  if IOResult <> 0 then
    FatalError(8, Name);
  CopyBytes(@PlayerSets, @PlayerSet, $58);
  { the file's $20 weapon records of $14 bytes: each barrel's Style but 4 (thrown) becomes the shot's flag bits 6
    and 7 }
  asm
    mov si,offset Weapons
    add si,$C
    mov cx,$20
@weapon:
    mov al,byte ptr [si]
    cmp al,4
    je @barrel2
    and al,3
    shl al,6
    mov byte ptr [si],al
@barrel2:
    inc si
    mov al,byte ptr [si]
    cmp al,4
    je @barrel3
    and al,3
    shl al,6
    mov byte ptr [si],al
@barrel3:
    inc si
    mov al,byte ptr [si]
    cmp al,4
    je @barrel4
    and al,3
    shl al,6
    mov byte ptr [si],al
@barrel4:
    inc si
    mov al,byte ptr [si]
    cmp al,4
    je @nextWeapon
    and al,3
    shl al,6
    mov byte ptr [si],al
@nextWeapon:
    add si,$11
    dec cx
    jne @weapon
    { templates 1 to $7E: a boss (Role 8) gains 20, 30 or 40 energy at difficulty 1, 2 or 3, an enemy (Role 0)
      one at difficulty 3; Dir 0 becomes -1 but for Role $20 and kinds $25 and $26; ObjFrame, FrameTicks and the
      step count are cleared, Slot is the template's number, a colour becomes $80, and kind $15's sprites $80 }
    mov si,offset Templates
    add si,$20
    mov cx,$7E
    mov dx,1
    cld
@template:
    mov ah,Difficulty
    and ah,ah
    je @direction
    mov al,byte ptr [si+$A]
    cmp al,8
    jne @direction
    mov al,byte ptr [si+9]
    cmp ah,1
    jne @difficulty2
    add al,$14
    mov byte ptr [si+9],al
    jmp @direction
@difficulty2:
    cmp ah,2
    jne @difficulty3
    add al,$1E
    mov byte ptr [si+9],al
    jmp @direction
@difficulty3:
    cmp ah,3
    jne @direction
    add al,$28
    mov byte ptr [si+9],al
@direction:
    mov al,byte ptr [si+$A]
    cmp al,$20
    je @hardEnemy
    mov al,byte ptr [si+4]
    cmp al,$25
    je @hardEnemy
    cmp al,$26
    je @hardEnemy
    mov al,byte ptr [si+8]
    and al,al
    jne @hardEnemy
    dec al
    mov byte ptr [si+8],al
@hardEnemy:
    mov al,Difficulty
    cmp al,3
    jne @clearCounts
    mov al,byte ptr [si+$A]
    and al,al
    jne @clearCounts
    mov al,byte ptr [si+9]
    and al,al
    jle @clearCounts
    inc al
    mov byte ptr [si+9],al
@clearCounts:
    xor al,al
    mov byte ptr [si+7],al
    mov byte ptr [si+$12],al
    mov byte ptr [si+$10],al
    mov byte ptr [si+$14],dl
    mov al,byte ptr [si+2]
    and al,al
    je @kind15
    mov al,$80
    mov byte ptr [si+2],al
@kind15:
    mov al,byte ptr [si+4]
    cmp al,$15
    jne @nextTemplate
    mov ax,$8080
    mov word ptr [si+5],ax
@nextTemplate:
    add si,$20
    inc dl
    dec cx
    je @templatesDone
    jmp @template
@templatesDone:
  end
end;
{$I-}

{ 1:1955. Reads PANEL.000: the panel picture and the faces. }
procedure LoadPanel; near;
var
  Unused: array[1..14] of Byte;
  F: File;
  Unused2: LongInt;
begin
  OpenData('PANEL.000', F);
  ReadPacked(F, Mem[BufferSelectors[2]:0], $B4C0);
  FacePics := Ptr(BufferSelectors[2], $44C0);
  Close(F);
  if IOResult <> 0 then
    FatalError(8, 'PANEL.000')
end;

{ 1:19C4. Reads BLOCKS.0ww (or the one the level names): the palettes and up to four blocks of 60 tiles. }
procedure LoadBlocks(World: Integer); near;
var
  Unused: Word;
  I, J, Count, BlockSeg, BlockOfs, K: Word;
  F: File;
  S: String[3];
  Name: String[12];
begin
  if Version <> '999' then
    Name := 'BLOCKS.' + Version
  else
  begin
    Str(World, S);
    if Length(S) = 1 then
      S := '00' + S
    else if Length(S) = 2 then
      S := '0' + S;
    Name := 'BLOCKS.' + S
  end;
  OpenData(Name, F);
  ReadPacked(F, MainPalette, $300);
  ReadPacked(F, Gradient, $300);
  ReadPacked(F, Gradient2, $300);
  K := 0;
  for I := 0 to 3 do
  begin
    ReadData(F, S[1], 2);
    S[0] := #2;
    if S <> 'ok' then
      Continue;
    for J := 0 to $3B do
    begin
      BlockSeg := BufferSelectors[I + 3];
      BlockOfs := J shl 10;
      TilePtrs[K] := Ptr(BlockSeg, BlockOfs);
      ReadPacked(F, TilePtrs[K]^, $400);
      if KeepAsIs[K] = 0 then
      begin
        { in each four bytes (a byte of each plane), a byte equal to the first becomes $FF, which the tile
          drawers skip; Count: how many }
        asm
          push ds
          mov ax,word ptr BlockSeg
          mov ds,ax
          mov di,word ptr BlockOfs
          mov cx,$100
          mov dx,0
@quad:
          mov ah,byte ptr [di]
          cmp byte ptr [di+1],ah
          jne @byte2
          mov byte ptr [di+1],$FF
          inc dx
@byte2:
          cmp byte ptr [di+2],ah
          jne @byte3
          mov byte ptr [di+2],$FF
          inc dx
@byte3:
          cmp byte ptr [di+3],ah
          jne @nextQuad
          mov byte ptr [di+3],$FF
          inc dx
@nextQuad:
          add di,4
          dec cx
          jne @quad
          mov word ptr Count,dx
          pop ds
        end;
        if Count = 0 then
          KeepAsIs[K] := 1
      end;
      Inc(K)
    end
  end;
  Close(F);
  for K := $F0 to $FF do                { the block slots' tiles, until a block takes one }
    TilePtrs[K] := Ptr(BufferSelectors[3], 0);
  if IOResult <> 0 then
    FatalError(8, Name)
end;

{ 1:1C28. True on a VGA (the BIOS's display combination 7 or 8). }
function IsVga: Boolean; near;
var
  Regs: Registers;
  Found: Boolean;
begin
  Regs.AH := $1A;
  Regs.AL := 0;
  Intr($10, Regs);
  Found := False;
  if (Regs.AL = $1A) and (Regs.BL in [7..8]) then
    Found := True;
  IsVga := Found
end;

{$I+}

{ 1:1C7C. The exit procedure: puts back the keyboard, sound, text mode and memory; says why on an error. }
procedure GameExit;
begin
  NoSound;
  RemoveTimer;
  RemoveKeyboard;
  if SoundOn then
    ShutdownAudio;
  RestoreText;
  for ExitIndex := 1 to 17 do
  begin
    if ExitIndex <= 2 then              { Lo is the pointer's offset, 0, not its selector: as in the exe }
      GlobalDosFree(BufferWords[ExitIndex].Lo)
    else
      GlobalFreePtr(Buffers[ExitIndex]);
    FreeSelector(CodeSelectors[ExitIndex])
  end;
  if (ExitCode <> 0) and (ErrorAddr <> nil) then
  begin
    ExitProc := SaveExit;
    FatalError(13, '')
  end;
  if HadError then
  begin
    Writeln;
    Writeln('Press any key to exit.');
    ReadKey
  end;
  ExitProc := SaveExit
end;
{$I-}

{ 1:1D5F. HeapError: a failed allocation (Size <> 0) ends the game through FatalError, message 6. }
function HeapFunc(Size: Word): Integer;
begin
  if Size <> 0 then
    FatalError(6, '')                    { the result is never set }
end;

{ 1:1D82. Loads level Level of world World: the level, the panel, the tiles and the sprites; then makes the events
  and objects ready. }
procedure LoadWorld(World, Level: Integer); near;
var
  Unused: Word;
  I, J: Word;
  Unused2: array[0..255] of Byte;       { a string's room }
begin
  CurrentWorld := World;
  if (CurrentWorld < 0) or (CurrentWorld > $63) then
    FatalError(10, 'World');
  CurrentLevel := Level;
  LoadLevel(CurrentWorld, CurrentLevel);
  LoadPanel;
  LoadBlocks(CurrentWorld);
  FillBytes(@Widths, $125, 0);
  FillBytes(@Heights, $125, 0);
  LoadSprites(CurrentWorld);
  { sprite $FE: an empty one, 8 by 32, used by event 128 and for the missing parts below }
  Widths[$FE] := 8;
  Heights[$FE] := $20;
  with Events^[128] do
  begin
    EFrames := 1;
    EParts[0] := $FE;
    EParts[2] := $FE;
    EPartX[0] := 0;
    EPartY[0] := 0;
    ENext := 0
  end;
  for I := 0 to $7F do
    with Events^[I] do
    begin
      if EHeight = 0 then
        EHeight := $1F;
      if EFrames > $13 then
        EFrames := $13;
      if ENext > $7F then
        ENext := 0;
      for J := 0 to $12 do              { a part past the world's sprites is none; the rest take their sprite's
                                          offset }
        if EParts[J] > SpriteTotal then
          EParts[J] := $FF
        else
        begin
          Inc(EPartX[J], SpriteOffsetX[EParts[J]]);
          Inc(EPartY[J], SpriteOffsetY[EParts[J]])
        end
    end;
  for I := 1 to $7E do
    with Templ[I] do
      if (Kind = $1A) and (Role = $1D) then
      begin
        for J := 0 to $12 do
          with Events^[Templ[I].Sprite] do
            if EParts[J] = $FF then
              EParts[J] := $FE;
        for J := 0 to $12 do
          with Events^[Templ[I].SpriteRight] do
            if EParts[J] = $FF then
              EParts[J] := $FE
      end
end;

{ 1:1FA7. A new game: score, lives, health, weapons and ammunition back to their start. }
procedure NewGame;
begin
  Cheated := 0;
  FillBytes(@Ammo, $10, 0);
  RapidFire := 0;
  FireDelay := $A;
  ArmedWeapon := 0;
  GameScore := 0;
  LivesLeft := 3;
  MaxHealth := $20;
  PlayerHealth := $20;
  ShownHealth := 0;
  SpeedTime := 0;
  PowerUp := 0;
  GuardCount := 0;
  BirdState := 0;
  FlyMode := 0
end;

{$I+}
{ 1:2500. Start-up: checks the machine, Windows and the files, reads the command line, takes the memory, the
  keyboard and the timer. }
procedure StartGame;
var
  Unused: array[1..$AC] of Byte;
  P, I: Integer;
  Unused2: array[1..3] of Word;
  Year, Month, Day, Dow: Word;
  L: LongInt;
  Param: String[80];
  Unused3: array[0..19] of Byte;        { the room of Dos's Registers }
begin
  DirectVideo := True;
  TextAttr := 7;
  Writeln('Welcome to Jazz Jackrabbit. version 1.3');
  Writeln;
  Writeln('If you have any problems, please run HELPME.EXE for more information.');
  Writeln;
  Writeln('Type JAZZ /? for commandline options.');
  Writeln;
  if not IsVga or (Test8086 <= 1) then
  begin
    Writeln('To gain the highest speeds possible on the current generation of PC''s');
    Writeln('a standard, register compatible VGA graphics card and at least a 80386');
    Writeln('processor is needed. Sorry');
    Halt(1)
  end;
  Windows := False;
  for I := 1 to EnvCount do
    if Copy(EnvStr(I), 1, 6) = 'windir' then
    begin
      Windows := True;
      Break
    end;
  if not Windows then                   { no windir: the flags' bit 31 clear is taken as Windows }
    if GetWinFlags and $80000000 = 0 then
      Windows := True;
  if Windows then
  begin
    Writeln('Running under Windows.');
    Writeln('You might experience problems when running Jazz Jackrabbit under Windows');
    Writeln('including slow movement, lower sound or music quality or lockups.');
    Writeln('We strongly recommend loading the game directly from DOS!');
    Writeln;
    Writeln(#7'Press any key to continue');
    ReadKey
  end
  else if GetWinFlags and $80000000 <> 0 then
    Writeln('Running under DOS protected mode. windows not detected.');
  if GetWinFlags and 8 <> 0 then        { a 486; with a coprocessor ($400) a DX }
  begin
    Test8086 := 3;
    if GetWinFlags and $400 <> 0 then
      CpuName := '486DX'
    else
      CpuName := '486SX'
  end
  else
    CpuName := '386';
  Writeln(CpuName + ' processor found');
  if not DataExists('ORDER.0SC') or not DataExists('CONTINUE.0SC') or not DataExists('STARTUP.0SC') or
    not DataExists('INSTRUCT.0SC') or not DataExists('MENU.000') or not DataExists('ENDING.000') or
    not DataExists('MAINCHAR.000') or not DataExists('FONTS.000') or not DataExists('PANEL.000') or
    not DataExists('END.0SC') then
  begin
    Writeln;
    Writeln('Error! Essential files missing. Please re-install Jazz');
    Writeln;
    Writeln('Please press any key to exit.');
    ReadKey;
    Halt(1)
  end;
  GetDate(Year, Month, Day, Dow);
  if (Month >= 11) or (Month = 1) and (Day < 15) then  { November to the middle of January }
    Snowing := True
  else
    Snowing := False;
  Debug := False;
  DebugOption := 0;
  CurrentWorld := 0;
  CurrentLevel := 0;
  StartInBonus := 0;
  SkipConfig := 0;
  if ParamCount > 0 then
  begin
    P := 1;
    repeat
      Param := ParamStr(P);
      if Param[1] in ['-', '/', ':', '\'] then
        Delete(Param, 1, 1);
      for I := 1 to Length(Param) do
        Param[I] := UpCase(Param[I]);
      if Copy(Param, 1, 5) = 'PATH=' then
      begin
        SavePath := Copy(Param, 6, Length(Param));
        if SavePath[Length(SavePath)] <> '\' then
          SavePath := SavePath + '\';
        Writeln('Configuration loaded from : ', SavePath)
      end
      else if Param = 'VGA' then
      begin
        Writeln('Compatible VGA mode init.');
        QuickModeX := True
      end
      else if (Param = 'CONFIG') or (Param = 'SETUP') or (Param = 'C') then
        SkipConfig := 1
      else
      begin
        for I := 1 to 8 do              { as Cheat is kept }
          Param[I] := Chr(Ord(Param[I]) - $60 + $20);
        if Param = Cheat then
        begin
          DebugOption := 2;
          Debug := True;
          Writeln('Debug mode on');
          Param := ParamStr(P + 1);
          if Param[1] in ['B', 'b'] then
          begin
            Val(ParamStr(P + 2), BonusLevel, I);
            StartInBonus := 1
          end
          else
          begin
            Val(ParamStr(P + 1), CurrentWorld, I);
            Val(ParamStr(P + 2), CurrentLevel, I);
            BonusLevel := 0
          end;
          RecordSlot := -1;
          if P + 3 <= ParamCount then
            Val(ParamStr(P + 3), RecordSlot, I);
          P := ParamCount + 1
        end
        else
        begin
          Writeln('Commandline options:');
          Writeln('/VGA      use different VGA mode');
          Writeln('/PATH=    sets configuration path for CD-rom drives');
          Writeln('/CONFIG   overrides configuration files');
          Writeln('Press any key to return to dos');
          ReadKey;
          Halt
        end
      end;
      Inc(P)
    until P > ParamCount
  end;
  Writeln;
  Writeln('Memory available: ', MaxAvail);
  if MaxAvail < $2191C0 then
  begin
    Writeln('This program needs at least 2.5 Megabytes of total free memory.');
    Writeln('Please run HELPME.EXE for more information.');
    Writeln;
    Writeln('Please press any key to exit.');
    ReadKey;
    Halt(1)
  end;
  DirectVideo := True;
  Unread01B0 := False;
  HeapError := @HeapFunc;
  { buffers 1 and 2 in DOS memory, 3 to 5 of 64K, 6 to 17 of 64,000 bytes; each with a code alias }
  for I := 1 to 17 do
  begin
    if I <= 2 then
    begin
      L := GlobalDosAlloc($10000);
      Buffers[I] := Ptr(Word(L), 0);
      Inc(AllocatedBytes, $10000)
    end
    else if I <= 5 then
    begin
      Buffers[I] := GlobalAllocPtr(0, $10000);
      Inc(AllocatedBytes, $10000)
    end
    else
    begin
      Buffers[I] := GlobalAllocPtr(0, $FA00);
      Inc(AllocatedBytes, $FA00)
    end;
    BufferSelectors[I] := Seg(Buffers[I]^);
    CodeSelectors[I] := AllocDStoCSAlias(BufferSelectors[I])
  end;
  SpawnMarks := Ptr(BufferSelectors[2], $BA00);
  PackedSelector := BufferSelectors[1];
  TileSelector := BufferSelectors[3];
  Writeln(AllocatedBytes div $400, ' Kb memory alloc= OK');
  Writeln;
  InstallKeyboard;
  SaveExit := ExitProc;
  ExitProc := @GameExit;
  NewGame;
  LevelExit := 0;
  InstallTimer($46)
end;
{$I-}

{ 1:2ED3. A level's start: loads it, makes its colours (water and the levels' kinds), sound, clears the level's
  things, shows the planet when the world changes, draws the panel and the first view. }
procedure StartLevel;
var
  Unused: array[1..3] of Word;
  J, I: Integer;
begin
  LoadWorld(CurrentWorld, CurrentLevel);
  if not AnimateColors and (LevelKind = 2) then  { the gradient put into colours $9C to $FF once }
    for I := 0 to $32 do
    begin
      MainPalette[I + $9C] := Gradient[I * 2];
      MainPalette[$FF - I] := Gradient[I * 2 + 1]
    end;
  Gradient[255] := Gradient2[0];
  Gradient2[255] := Gradient[0];
  Gradient3 := Gradient;
  if WaterLevel > $7FF then             { no water: below the level's bottom }
    WaterLevel := $8A6;
  if WaterLevel > $A7 then
    WaterViewY := WaterLevel - $A7
  else
    WaterViewY := 0;
  WaterBase := WaterLevel;
  WaterStart := WaterLevel;
  UntintedPalette := MainPalette;
  FillBytes(@RowShade, $7FF, $7F);      { $7FF bytes: RowShade[$7FF] keeps its old value, as in the exe }
  if LevelKind = 0 then                 { bit 15 cleared in every map word: the tile drawers test it on colour $7F }
    asm
      les di,DrawMap
      mov cx,$4000
@1:
      mov ax,es:[di]
      and ah,$7F
      mov es:[di],ax
      add di,2
      dec cx
      jne @1
    end
  else if LevelKind = 2 then
    for I := 0 to $7FF do
      RowShade[I] := (I shr 1) mod 100 + $9C
  else if LevelKind in [3..7, $B] then  { water: colours $80 to $FF become the first 128 tinted, by kind }
  begin
    for I := 0 to WaterViewY do
      RowShade[I] := (I shr 1) mod 100 + $9C;
    for I := WaterViewY to $7FF do
      RowShade[I] := $7F;
    if WaterViewY div 3 > $1FF then
    begin
      MainPalette[127] := Gradient3[WaterViewY div 3 - $1FF];
      for I := WaterViewY div 3 - $1FF to $FF do
        Gradient3[I] := MainPalette[127]
    end
    else if WaterViewY div 3 > $FF then
    begin
      MainPalette[127] := Gradient2[WaterViewY div 3 - $FF];
      for I := WaterViewY div 3 - $FF to $FF do  { all redone by the next loop }
        Gradient2[I] := MainPalette[127];
      for I := 0 to $FF do
        Gradient2[I] := MainPalette[127]
    end
    else
    begin
      MainPalette[127] := Gradient[WaterViewY div 3 and $FF];
      for I := WaterViewY div 3 to $FF do
        Gradient[I] := MainPalette[127];
      for I := 0 to $FF do
        Gradient2[I] := MainPalette[127];
      for I := 0 to $FF do
        Gradient3[I] := MainPalette[127]
    end;
    if LevelKind = 3 then
      for I := 0 to $7F do
        with Shades[I + $80] do
        begin
          R := UntintedPalette[I][0] shr 1;
          G := UntintedPalette[I][1] shr 1 + 8;
          B := UntintedPalette[I][2] - UntintedPalette[I][2] shr 2;
          if B > $3F then
            B := $3F
        end
    else if LevelKind = $B then
    begin
      for I := 0 to $7F do
        with Shades[I + $80] do
        begin
          R := UntintedPalette[I][0] shr 1;
          G := UntintedPalette[I][1] shr 1 + 8;
          B := UntintedPalette[I][2] - UntintedPalette[I][2] shr 2;
          if B > $3F then
            B := $3F
        end;
      MainPalette[255][0] := 0;
      MainPalette[255][1] := 0;
      MainPalette[255][2] := $3F
    end
    else if LevelKind = 4 then
      for I := 0 to $7F do
      begin
        MainPalette[I + $80][0] := UntintedPalette[I][0] shr 2 + 0;
        MainPalette[I + $80][1] := UntintedPalette[I][1] * 2 shr 2 + $1E;
        MainPalette[I + $80][2] := UntintedPalette[I][2] * 2 shr 2 + $A
      end
    else if LevelKind = 5 then
      for I := 0 to $7F do
      begin
        MainPalette[I + $80][0] := $17 - UntintedPalette[I][0] shr 2;
        MainPalette[I + $80][1] := $2B - UntintedPalette[I][1] shr 1;
        MainPalette[I + $80][2] := $21 - UntintedPalette[I][2] shr 1
      end
    else if LevelKind = 6 then
      for I := 0 to $7F do
      begin
        MainPalette[I + $80][0] := UntintedPalette[I][0] * 3 shr 2 + $F;
        MainPalette[I + $80][1] := UntintedPalette[I][1] * 2 div 3;
        MainPalette[I + $80][2] := UntintedPalette[I][2] * 3 shr 2 + $F
      end
    else if LevelKind = 7 then
      for I := 0 to $7F do
        with Shades[I + $80] do
        begin
          R := UntintedPalette[I][0] + UntintedPalette[I][0] shr 2;
          if R > $3F then
            R := $3F;
          G := UntintedPalette[I][1] + UntintedPalette[I][1] shr 2;
          if G > $3F then
            G := $3F;
          B := UntintedPalette[I][2] shr 2
        end
    else if LevelKind = 8 then          { never true: 8 is outside the set above (the exe has this code too) }
      asm
        les di,DrawMap
        mov cx,$4000
@1:
        mov ax,es:[di]
        and ah,$7F
        mov es:[di],ax
        add di,2
        dec cx
        jne @1
      end
  end;
  { the eight steps of the cycling colours $70 to $7E, and under water $F0 to $FE }
  for I := 0 to 7 do
    for J := 0 to 3 do
      CycleTable[I * 16 + J] := MainPalette[(I + 4 - J) and 3 + $70];
  for I := 0 to 7 do
    for J := 0 to 7 do
      CycleTable[I * 16 + 4 + J] := MainPalette[$7B - (I + 8 - J) and 7];
  for I := 0 to 7 do
    for J := 0 to 2 do
      CycleTable[I * 16 + $C + J] := MainPalette[(I + 3 - J) mod 3 + $7C];
  if LevelKind in [3..7, $B] then
  begin
    for I := 0 to 7 do
      for J := 0 to 3 do
        CycleTable[I * 16 + $80 + J] := MainPalette[(I + 4 - J) and 3 + $F0];
    for I := 0 to 7 do
      for J := 0 to 7 do
        CycleTable[I * 16 + $80 + 4 + J] := MainPalette[$FB - (I + 8 - J) and 7];
    for I := 0 to 7 do
      for J := 0 to 2 do
        CycleTable[I * 16 + $80 + $C + J] := MainPalette[(I + 3 - J) mod 3 + $FC]
  end;
  if SoundOn then
  begin
    if PaletteActive then
    begin
      PauseSound;
      PaletteActive := False
    end;
    FreeSamples;
    StopMusic;
    if SoundOutput = 2 then
    begin
      LoadSong(LevelSong);
      LoadSamples
    end
    else
    begin
      LoadSamples;
      LoadSong(LevelSong)
    end
  end;
  FillBytes(@ObjectUsed, $30, 0);
  LastSaved0 := -1;
  LastSaved1 := -1;
  FillBytes(@Sparks, $400, 0);
  FillBytes(@PChar(SpawnMarks)^, $4000, 0);
  FillBytes(@Shots, $A0, 0);
  FillBytes(@EffectKind, $10, 0);
  FillBytes(@EffectFrame, $10, 0);
  FillBytes(@BlockSlotUsed, $10, 0);
  FillBytes(@Particles, $48, 0);
  SparkCount := 0;
  DyingTime := 0;
  PlayerHealth := $20;
  ShownHealth := 0;
  InvincibleTime := 0;
  SpeedTime := 0;
  FlyMode := 0;
  { a new world shows its planet, not in debug mode or with MacroSlot set; the sprites in video memory are kept }
  if (LoadedWorld <> CurrentWorld) and not Debug and (MacroSlot = 0) then
  begin
    Inc(PlanetNumber);
    SaveVideoSprites;
    Approach(CurrentWorld);
    TweakMode;
    FillBytes(@PaletteStorage, $300, $3F);
    RestoreVideoSprites
  end
  else
  begin
    if LoadedWorld <> CurrentWorld then
      Inc(PlanetNumber);
    WaitRetrace;
    FillBytes(@PaletteStorage, $300, 0);
    SetPalette(@PaletteStorage)
  end;
  CopyBytes(@MainPalette, @BlendPalette, $300);
  StartPaletteTransition(@BlendPalette, @PaletteStorage, $3F);
  SplitScreen;
  DrawOffset := $AD4;
  SelectDrawBuffer(2);
  EnableAllPlanes;
  I := CopyToPlanes(DrawSelector, 0, 0, $150, $1F, 0);  { the panel, at offset 0 }
  EnableAllPlanes;
  { colours for the latches: FillFace's at $50, DrawText's at Mode + $51 }
  Mem[SegA000:$50] := 2;
  Mem[SegA000:$51] := $1F;
  Mem[SegA000:$52] := $20;
  Mem[SegA000:$53] := $30;
  Mem[SegA000:$A4] := $80;
  FillBytes(@Mem[SegA000:$A80], $54, $1F1F);
  { pictures from the panel's file, 16 bytes apart: forty of 8 by 8 from $FCBF, then from $FF3F twelve of 8 by 7,
    DrawDigit's digits }
  for J := 0 to $27 do
    I := CopyToPlanes(DrawSelector, J * 8, $28, J * 8 + 8, $2F, J * 16 + $FCBF);
  for J := 0 to $B do
    I := CopyToPlanes(DrawSelector, J * 8 + 8, $30, J * 8 + $10, $36, J * 16 + $FF3F);
  Unread1486 := 0;
  PowerUp := 0;
  ViewX := StartX;
  ViewPixelX := StartX * 4;
  if StartY < $4E then
    ViewY := 0
  else
    ViewY := StartY - $4E;
  PlayerX := StartX;
  PlayerPixelX := PlayerX * 4;
  PlayerY := StartY;
  CheckpointViewX := ViewPixelX;
  CheckpointViewY := ViewY;
  CheckpointX := PlayerPixelX;
  CheckpointY := PlayerY;
  TimeLeft := TimeAllowed;
  DrawView(True);
  ShadeChanged := True;
  CyclePalette;
  StartPaletteTransition(@BlendPalette, @PaletteStorage, $1F)
end;

{ 1:3C1B. Saves the screen as SCREEN-n.LBM (the play area and the panel), n counting up from 0. }
procedure SaveScreenshot;
var
  Off, Row, X, Col: Word;
  Plane: Byte;
  F: File;
  P: Pointer;
  S: String;
  Line: array[0..$2FF] of Byte;

  { 1:3BEE. The byte at At in Plane of the screen. }
  function GetPixel(At: Word; Plane: Byte): Byte; near; assembler;
  asm
    mov ax,SegA000
    mov es,ax
    mov di,At
    mov ah,Plane
    mov al,4
    mov dx,$3CE
    out dx,ax
    mov al,es:[di]
  end;

begin
  Assign(F, ScreenName);
  ScreenName[8] := Chr(Ord(ScreenName[8]) + 1);
  Rewrite(F, 1);
  WriteData(F, LbmHeader, $28);
  S := 'CMAP'#0#0#3#0;
  WriteData(F, S[1], 8);
  P := @Line;
  { the BIOS reads the 256 colours, six bits each }
  asm
    les dx,P
    mov al,$17
    mov ah,$10
    xor bx,bx
    mov cx,$100
    int $10
  end;
  for Row := 0 to $2FF do
    Line[Row] := Line[Row] shl 2;
  WriteData(F, Line, $300);
  S := 'BODY'#0#0#$FA#0;
  WriteData(F, S[1], 8);
  { 167 lines of the view, 34 of the panel and a blank one: 202 lines, two more than the header's 200 }
  Off := PageStart;
  for Row := 0 to $A6 do
  begin
    Plane := ViewPixelX and 3;
    Col := 0;
    for X := 0 to $13F do
    begin
      Line[X] := GetPixel(Off + Col, Plane);
      Inc(Plane);
      if Plane > 3 then
      begin
        Inc(Col);
        Plane := 0
      end
    end;
    WriteData(F, Line, $140);
    Inc(Off, $54)
  end;
  Off := 0;
  for Row := 0 to $21 do
  begin
    for X := 0 to $13F do
      Line[X] := GetPixel(X shr 2 + Off, X and 3);
    WriteData(F, Line, $140);
    Inc(Off, $54)
  end;
  FillChar(Line, $140, 0);
  WriteData(F, Line, $140);
  Close(F)
end;

{ 1:3DF7. The timer's handler: counts TimerTicks, polls the sound, takes a second off TimeLeft every $45 ticks,
  and passes the BIOS its 18.2 ticks a second. }
procedure TimerHandler; interrupt;
var
  Unused: Word;
begin
  Inc(TimerTicks);
  if SoundOn and PaletteActive then
    PollSound;
  Dec(TicksLeft);
  if TicksLeft <= 0 then
  begin
    Dec(TimeLeft);
    TicksLeft := $45
  end;
  Inc(TimerAcc, 1000);
  if TimerAcc >= TimerStep then
  begin
    Inc(BiosTicks);
    Dec(TimerAcc, TimerStep);
    asm
      pushf
      call OldTimer
    end
  end
  else
    Port[$20] := $20
end;

{ 1:3E82. Runs the timer at Rate ticks a second; the BIOS's handler still runs 18.2 times a second. }
procedure InstallTimer(Rate: Word);
var
  Divisor: Word;
begin
  if not TimerOn then
  begin
    TimerTicks := 0;
    GetIntVec(8, OldTimer);
    asm
      cli
    end;
    Divisor := $1234DC div Rate;
    TimerAcc := 0;
    TimerStep := $3E80000 div Divisor;
    Port[$43] := $36;
    Port[$40] := Lo(Divisor);
    Port[$40] := Hi(Divisor);
    SetIntVec(8, @TimerHandler);
    asm
      sti
    end;
    TimerOn := True
  end
end;

{ 1:3F02. Puts the BIOS's timer back. }
procedure RemoveTimer;
begin
  if TimerOn then
  begin
    asm
      cli
    end;
    SetIntVec(8, OldTimer);
    Port[$43] := $36;
    Port[$40] := 0;
    Port[$40] := 0;
    asm
      sti
    end;
    TimerOn := False
  end
end;

end.
