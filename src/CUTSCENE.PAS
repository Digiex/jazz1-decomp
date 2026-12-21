{ Cutscene: Jazz Jackrabbit 1.3's scripted scenes (.0SC files: pictures, animations, songs, effects and text)
and its fonts (JAZZ.EXE, 7:0002-324F). Reconstructed from the executable's code. }
unit Cutscene;
{$F+,G+,S-,R-,I-,V-}
interface

type
  TAnim = record                        { an animation running in a scene }
    Pos: LongInt;                       { its next frame in the file }
    Ofs: Word;                          { where it is drawn }
    Delay: Word;                        { timer ticks between frames }
    LoopPos, FirstPos: Word;            { the frame after the first; the first's chunk (for RR) }
    Playing: Boolean;
    LastTime: Word;                     { TimerTicks at its last frame }
    Unread0F: Byte                         { never used }
  end;

const
  AllCaps: Boolean = False;             { lower-case letters are drawn with the capitals' glyphs }
  { an animation's chunk names (LoadAnim, NextFrame) and a page's command letters (ShowPage) }
  Tags: array[0..16] of String[3] = ('11', '1L', #0#0, 'PB', 'FF', 'RN', 'RB', 'RC', 'RL', 'RR', '][', 'PL',
    'AN', '_E', 'MX', 'ST', 'SL');
  Commands: array[0..30] of Char = 'PEL*(-AXFRS?G@^TWJ]'#$DB#$B1#$A6#$A7'Q> _|"H#';

var
  GlyphOfs: array[0..2, 0..127] of Word;      { each font's letters in FontSeg; $FFFF: none }
  FontHeight: array[0..2] of Byte;
  SpaceWidth: array[0..2] of Byte;
  FontSize: array[0..2] of Word;        { each font's size and offset in the fonts' block }
  FontStart: array[0..2] of Word;
  FontSeg: array[0..2] of Word;
  FontBlock: Pointer;                   { where the next font is loaded: the free part of the fonts' block }
  DrawScreen: Word;                     { the screen's segment text and pictures are drawn on }
  Shadow: Boolean;                      { text is drawn with a shadow }
var
  ShadowColor: Byte;
  ColorShift: Word;                     { added to text's colours }
  CurrentFont: Integer;                 { the font in use }
  Left: Integer;                        { the text's box }
  Top: Integer;
  Right: Integer;
  Bottom: Integer;
  CursorX: Integer;                     { where the next letter goes }
  CursorY: Integer;
  FontLoaded: array[0..2] of Boolean;
var
  SceneOK: Boolean;                     { the last scene's file opened }
var
  Answer: Boolean;                      { Y or N at a question page }
var
  Unread39EE: array[1..128] of Byte;    { never used }
  Script: File;
  PageCount: Integer;                   { the scene's pages (@NPAGE) }
  Page: Integer;                        { the page shown (@CPAGE) }
  HasCode: Word;                        { 1: the last text Encode took held an @ code; never read }
  ImageNo: Word;                        { a picture's number in the scene file }
  PageDelay: Word;                      { BIOS ticks a page stays; 0: until a key }
  AutoNext: Boolean;                    { the keys (arrows, page keys, space, Enter) turn pages }
var
  Skip: Boolean;                        { the scene ends }
  LineGap: Integer;                     { pixels added between lines }
  Align: Byte;                          { 1: to the right, 2: centred }
  Transition: Word;                     { how a page appears: 1 dissolve, 2 iris, 4 at once, else a fade in; }
                                        { how it goes: 3 slides away, 4 stays, else a fade out }
  Anims: array[0..7] of TAnim;
  LastTick: LongInt;                    { TimerTicks at the last Animate; never read }

procedure PutBlock(X, Y: Integer; var Data);
procedure PutColored(X, Y: Integer; Color: Byte; var Data);
procedure PutMasked(X, Y: Integer; var Data);
procedure PutShifted(X, Y, Base: Integer; var Data);
procedure Encode(var S: String);
function TextWidth(S: String): Integer;
procedure DrawText(X, Y: Integer; S: String);
function DrawString(X, Y: Integer; S: String): Integer;
procedure DrawLine(S: String);
procedure WriteLine(S: String);
procedure ClearFont(N: Integer);
procedure LoadFont(Name: String; N: Integer);
procedure PlayScene(Name: String; FontBuf, Screen, Work: Word);

implementation
uses Actors, Crt, SndCalls, VgaMode, JazzData, JazzSfx, JazzVga, Joystick, Keyboard;

{ 7:0002. A frame of changes at Sel:0 onto DrawScreen:Ofs, up to a zero or the screen's end: skips, then runs,
  copies and bytes from the line above. }
procedure DeltaLines(Ofs, Sel: Word); near; assembler;
asm
  cld
  push ds
  mov ax,DrawScreen
  mov es,ax
  mov ds,word ptr Sel
  mov di,word ptr Ofs
  mov si,0
@skip:
  lodsb
  cmp al,$FF
  je @longSkip
  xor ah,ah
  add di,ax
  jmp @nextOp
@longSkip:
  lodsw
  add di,$FF
  add di,ax
@nextOp:
  xor bx,bx
  xor ah,ah
  lodsb
  cmp al,0
  je @done
  jns @sortOp
  and ax,$7F
  mov bx,1
@sortOp:
  cmp al,$40
  jl @notFill
  sub ax,$40
  cmp ax,$3F
  jl @fill
  lodsw
@fill:
  mov cx,ax
  lodsb
  jcxz @done
  rep stosb
  jmp @opDone
@notFill:
  cmp al,$20
  jl @copy
  sub al,$20
  mov cx,ax
  jcxz @done
@fromAbove:
  mov al,byte ptr es:[di-$140]
  mov byte ptr es:[di],al
  inc di
  dec cx
  jne @fromAbove
  jmp @opDone
@copy:
  mov cx,ax
  jcxz @done
  rep movsb
@opDone:
  cmp di,$FA00
  jae @done
  cmp bx,1
  je @nextOp
  jmp @skip
@done:
  pop ds
end;

{ 7:007E. The same without the line above. }
procedure DeltaRuns(Ofs, Sel: Word); near; assembler;
asm
  cld
  push ds
  mov ax,DrawScreen
  mov es,ax
  mov ds,word ptr Sel
  mov di,word ptr Ofs
  mov si,0
@skip:
  lodsb
  cmp al,$FF
  je @longSkip
  xor ah,ah
  add di,ax
  jmp @nextOp
@longSkip:
  lodsw
  add di,$FF
  add di,ax
@nextOp:
  xor bx,bx
  xor ah,ah
  lodsb
  cmp al,0
  je @done
  jns @sortOp
  and ax,$7F
  mov bx,1
@sortOp:
  cmp al,$40
  jl @copy
  sub ax,$40
  cmp ax,$3F
  jl @fill
  lodsw
@fill:
  mov cx,ax
  lodsb
  jcxz @done
  rep stosb
  jmp @opDone
@copy:
  mov cx,ax
  jcxz @done
  rep movsb
@opDone:
  cmp di,$FA00
  jae @done
  cmp bx,1
  je @nextOp
  jmp @skip
@done:
  pop ds
end;

{ 7:00E2. Unpacks runs and copies at Sel:0 to DestSeg:Ofs, up to a zero. }
procedure UnpackRuns(Ofs, Sel, DestSeg: Word); near; assembler;
asm
  push ds
  mov ax,word ptr DestSeg
  mov es,ax
  mov di,word ptr Ofs
  mov ds,word ptr Sel
  mov si,0
@nextOp:
  xor ah,ah
  lodsb
  and al,al
  je @endMark
  jns @copy
  sub ax,$80
  mov cx,ax
  lodsb
  jcxz @endMark
  rep stosb
  jmp @nextOp
@copy:
  mov cx,ax
  jcxz @endMark
  rep movsb
  jmp @nextOp
@endMark:
  movsb                                 { one byte more after the end mark }
  pop ds
end;

{ 7:0117. Unpacks a whole 320 by 200 picture at Sel:0 to DestSeg:0: fills, bytes copied (a byte $FF takes the
  pixel above) and bytes from the line above. }
procedure UnpackScreen(Sel, DestSeg: Word); near; assembler;
asm
  push ds
  mov ax,word ptr DestSeg
  mov es,ax
  mov di,0
  mov ds,word ptr Sel
  mov si,0
@nextOp:
  cmp di,$FA00
  jae @done
  xor ah,ah
  lodsb
  and al,al
  js @fromAbove
  sub ax,$40
  js @copy
  inc ax
  mov cx,ax
  cmp cx,$40
  jne @shortFill
  mov cx,word ptr [si]
  add si,2
  lodsb
  mov ah,al
  shr cx,1
  rep stosw
  adc cx,cx
  rep stosb
  jmp @nextOp
@shortFill:
  lodsb
  rep stosb
  jmp @nextOp
@copy:
  add ax,$41
  mov cx,ax
@copyByte:
  mov al,byte ptr [si]
  cmp al,$FF
  jne @storeByte
  mov al,byte ptr es:[di-$140]
@storeByte:
  stosb
  inc si
  loop @copyByte
  jmp @opDone
@fromAbove:
  sub ax,$80
  inc ax
  mov cx,ax
  cmp cx,$80
  jne @countRead
  mov cx,word ptr [si]
  add si,2
@countRead:
  shr cx,1
  jae @aboveWord
  mov al,byte ptr es:[di-$140]
  stosb
  jcxz @opDone
@aboveWord:
  mov ax,word ptr es:[di-$140]
  stosw
  dec cx
  jne @aboveWord
@opDone:
  jmp @nextOp
@done:
  pop ds
end;

{ 7:019D. Starts a scene's song unless one plays. }
procedure StartSong(Name: String); near;
begin
  if not ScriptMusic then
  begin
    PaletteActive := False;
    LoadSong(Name);
    StartMusic;
    ScriptMusic := True;
    PaletteActive := True
  end
end;

{ 7:01E2. Stops the scene's song. }
procedure StopSceneSong; near;
begin
  if ScriptMusic then
  begin
    PaletteActive := False;
    PauseSound;
    ScriptMusic := False;
    StopMusic
  end
end;

{ 7:0202. Starts animation Index: reads its chunks (a song, samples, effects) up to its first frame and draws
  that. Speed is frames a second: the timer runs at $46 (70) ticks a second, and a frame waits until more than
  70 div Speed of them have passed. Pal and the Unused locals are never used. }
procedure LoadAnim(Index, Speed, Sel, Ofs: Word); near;
var
  Size: Word;
  Tag: String[7];
  Shown, Unused1: Boolean;
  Unused2: Word;
  I: Word;
  W, X: Word;
  B: Byte;
  Pal: array[0..767] of Byte;
begin
  Anims[Index].Ofs := Ofs;
  Anims[Index].Delay := 70 div Speed;
  Anims[Index].Playing := False;
  Anims[Index].LastTime := 0;
  repeat
    Shown := False;
    ReadData(Script, Tag[1], 4);
    Size := Ord(Tag[4]) shl 8 + Ord(Tag[3]);
    Tag[0] := #2;
    if Tag = Tags[12] then { AN: read into X and dropped }
      ReadData(Script, X, Size)
    else if (Tag = Tags[14]) and SoundOn and not SpeakerOnly then { MX: the scene's song }
    begin
      SongFile[0] := Char(Size);
      ReadData(Script, SongFile[1], Size);
      StartSong(SongFile)
    end
    else if (Tag = Tags[16]) and SoundOn and not SpeakerOnly then { SL: the scene's samples }
    begin
      if SamplesLoaded then
        FreeSamples;
      for I := 1 to 32 do
      begin
        Samples[I].Flags := 7;
        Samples[I].Index := $FFFF;
        Samples[I].Handle := -1;
        Samples[I].Name[0] := #$FF
      end;
      ReadData(Script, B, 1);
      for I := 1 to B do
      begin
        ReadData(Script, SongFile[0], 1);
        ReadData(Script, SongFile[1], Ord(SongFile[0]));
        LoadError := LoadSample(SongFile, Samples[I], $10, 7, $40, $55F0)
      end;
      SamplesLoaded := True;
      LastVoice := 0;
      StartMusic
    end
    else if (Tag = Tags[15]) and SoundOn then { ST: a sample at a rate }
    begin
      ReadData(Script, B, 1);
      ReadData(Script, W, 2);
      Samples[B].Rate := W;
      if not SpeakerOnly then
        PlayEffect(B)
    end
    else if Tag = Tags[0] then { 11: runs }
    begin
      Anims[Index].FirstPos := FilePos(Script) - 4;
      ReadData(Script, Mem[Sel:0], Size);
      UnpackRuns(0, Sel, DrawScreen);
      Shown := True
    end
    else if Tag = Tags[1] then { 1L: a whole picture }
    begin
      Anims[Index].FirstPos := FilePos(Script) - 4;
      ReadData(Script, Mem[Sel:0], Size);
      UnpackScreen(Sel, DrawScreen);
      Shown := True
    end
    else if Tag = Tags[4] then { FF: changes }
    begin
      Anims[Index].FirstPos := FilePos(Script) - 4;
      ReadData(Script, Mem[Sel:0], Size);
      DeltaLines(0, Sel);
      Shown := True
    end
    else
      SeekData(Script, Size + FilePos(Script))
  until Shown;
  Anims[Index].LoopPos := FilePos(Script);
  Anims[Index].Pos := FilePos(Script)
end;

{ 7:0585. Shows an animation's next frame, playing its effects on the way. Pal, Unused1 and Unused2 are never used;
  Unused3 is written, never read. }
procedure NextFrame(Index, Sel: Word); near;
var
  Size: Word;
  Tag: String[7];
  Done, Shown: Boolean;
  Unused1: Word;
  W, Ofs, Unused2: Word;
  B: Byte;
  Unused3: Boolean;
  Pal: array[0..767] of Byte;
begin
  SeekData(Script, Anims[Index].Pos);
  Ofs := Anims[Index].Ofs;
  Unused3 := False;
  Done := False;
  repeat
    Shown := False;
    ReadData(Script, Tag[1], 4);
    Size := Ord(Tag[4]) shl 8 + Ord(Tag[3]);
    Tag[0] := #2;
    if (Tag = Tags[15]) and SoundOn then { ST: a sample at a rate }
    begin
      ReadData(Script, B, 1);
      ReadData(Script, W, 2);
      Samples[B].Rate := W;
      if not SpeakerOnly then
        PlayEffect(B)
    end
    else if Tag = Tags[13] then { _E: the animation's end }
    begin
      Done := True;
      Anims[Index].Playing := False
    end
    else if Tag = Tags[6] then { RB: DeltaRuns, then back to the loop }
    begin
      ReadData(Script, Mem[Sel:0], Size);
      DeltaRuns(Ofs, Sel);
      SeekData(Script, Anims[Index].LoopPos);
      Shown := True
    end
    else if Tag = Tags[7] then { RC: DeltaLines, then back to the loop }
    begin
      ReadData(Script, Mem[Sel:0], Size);
      DeltaLines(0, Sel);
      SeekData(Script, Anims[Index].LoopPos);
      Shown := True
    end
    else if Tag = Tags[8] then { RL: a whole picture onto the screen, then back to the loop }
    begin
      ReadData(Script, Mem[Sel:0], Size);
      UnpackScreen(Sel, SegA000);
      SeekData(Script, Anims[Index].LoopPos);
      Shown := True
    end
    else if Tag = Tags[9] then { RR: back to the first frame }
      SeekData(Script, Anims[Index].FirstPos)
    else if (Tag = Tags[0]) or (Tag = Tags[5]) then { 11 or RN: runs onto the screen }
    begin
      ReadData(Script, Mem[Sel:0], Size);
      UnpackRuns(Ofs, Sel, SegA000);
      Shown := True
    end
    else if (Tag = Tags[1]) or (Tag = Tags[10]) then { 1L or ][: a whole picture }
    begin
      ReadData(Script, Mem[Sel:0], Size);
      UnpackScreen(Sel, DrawScreen);
      Shown := True
    end
    else if Tag = Tags[4] then { FF: DeltaLines }
    begin
      ReadData(Script, Mem[Sel:0], Size);
      DeltaLines(0, Sel);
      Shown := True
    end
    else if Tag = Tags[3] then { PB: DeltaRuns }
    begin
      ReadData(Script, Mem[Sel:0], Size);
      DeltaRuns(Ofs, Sel);
      Shown := True
    end
    else if Tag = Tags[2] then { two zeros: a frame with no change }
      Shown := True
    else
      SeekData(Script, Size + FilePos(Script))
  until Shown or Done;
  Anims[Index].Pos := FilePos(Script)
end;

{ 7:08EC. Moves on each playing animation whose time has come; False when none plays. }
function Animate(Sel: Word): Boolean; near;
var
  I: Integer;
  SavePos: LongInt;
  Any: Boolean;
  Elapsed: LongInt;
begin
  Any := False;
  SavePos := FilePos(Script);
  for I := 0 to 7 do
    if Anims[I].Playing then
    begin
      Any := True;
      Elapsed := TimerTicks;
      Dec(Elapsed, Anims[I].LastTime);
      if Abs(Elapsed) > Anims[I].Delay then
      begin
        Anims[I].LastTime := TimerTicks;
        NextFrame(I, Sel)
      end
    end;
  LastTick := TimerTicks;
  SeekData(Script, SavePos);
  Animate := Any
end;

{ 7:09B0. Copies a block (width and height in front of its pixels) to DrawScreen at X, Y, cut to the screen. }
procedure PutBlock(X, Y: Integer; var Data); assembler;
var
  Skip, Pitch: Word;                    { bytes passed over after each row: in the block, on the screen }
                                        { (this Skip hides the unit's Skip, the scene's end, here) }
asm
  push ds
  mov ax,DrawScreen
  mov es,ax
  lds si,Data
  mov di,word ptr Y
  mov ax,di
  shl ax,8
  shl di,6
  add di,ax
  add di,word ptr X
  mov bx,word ptr [si]
  mov word ptr Skip,bx
  mov dx,word ptr [si+2]
  add si,4
  mov cx,bx
  add cx,word ptr X
  cmp cx,$13F
  jle @clipLeft
  mov bx,$140
  sub bx,word ptr X
  and bx,bx
  jle @done
@clipLeft:
  cmp word ptr X,0
  jge @clipBottom
  add bx,word ptr X
  and bx,bx
  jle @done
  sub si,word ptr X
  sub di,word ptr X
@clipBottom:
  mov cx,dx
  add cx,word ptr Y
  cmp cx,$C7
  jle @clipTop
  mov dx,$C8
  sub dx,word ptr Y
  and dx,dx
  jle @done
@clipTop:
  { cutting at the top is wrong in the exe: it uses X where Y is meant, and Pitch before it is set }
  cmp word ptr Y,0
  jge @setSteps
  add dx,word ptr X
  and dx,dx
  jle @done
  push dx
  mov ax,word ptr X
  mul word ptr Pitch
  sub si,ax
  mov cx,$140
  mov ax,word ptr X
  mul cx
  sub di,ax
  pop dx
@setSteps:
  sub word ptr Skip,bx
  mov word ptr Pitch,$140
  sub word ptr Pitch,bx
  cld
@nextRow:
  mov cx,bx
  shr cx,1
  rep movsw
  adc cx,cx
  rep movsb
  add si,word ptr Skip
  add di,word ptr Pitch
  dec dx
  jne @nextRow
@done:
  pop ds
end;

{ 7:0A5A. A letter in one colour: its nonzero pixels; CursorX moves past it. }
procedure PutColored(X, Y: Integer; Color: Byte; var Data); assembler;
var
  Unused: Word;
asm
  push ds
  mov ax,DrawScreen
  mov es,ax
  lds si,Data
  mov di,word ptr Y
  mov ax,di
  shl ax,8
  shl di,6
  add di,ax
  add di,word ptr X
  mov bx,word ptr [si]
  mov dx,word ptr [si+2]
  add si,4
  cld
  mov ah,byte ptr Color
@nextRow:
  mov cx,bx
@pixel:
  lodsb
  and al,al
  je @skipPixel
  mov byte ptr es:[di],ah
@skipPixel:
  inc di
  dec cx
  jne @pixel
  add di,$140
  sub di,bx
  dec dx
  jne @nextRow
  pop ds
  inc bx
  add CursorX,bx
end;

{ 7:0AA4. A letter's nonzero pixels; CursorX moves past it. }
procedure PutMasked(X, Y: Integer; var Data); assembler;
var
  Unused: Word;
asm
  push ds
  mov ax,DrawScreen
  mov es,ax
  lds si,Data
  mov di,word ptr Y
  mov ax,di
  shl ax,8
  shl di,6
  add di,ax
  add di,word ptr X
  mov bx,word ptr [si]
  mov dx,word ptr [si+2]
  add si,4
  cld
@nextRow:
  mov cx,bx
@pixel:
  lodsb
  and al,al
  je @skipPixel
  mov byte ptr es:[di],al
@skipPixel:
  inc di
  dec cx
  jne @pixel
  add di,$140
  sub di,bx
  dec dx
  jne @nextRow
  pop ds
  inc bx
  add CursorX,bx
end;

{ 7:0AEB. A letter's nonzero pixels plus Base; CursorX moves past it. }
procedure PutShifted(X, Y, Base: Integer; var Data); assembler;
var
  Unused: Word;
asm
  push ds
  mov ax,DrawScreen
  mov es,ax
  lds si,Data
  mov di,word ptr Y
  mov ax,di
  shl ax,8
  shl di,6
  add di,ax
  add di,word ptr X
  mov bx,word ptr [si]
  mov dx,word ptr [si+2]
  add si,4
  cld
@nextRow:
  mov cx,bx
@pixel:
  lodsb
  and al,al
  je @skipPixel
  xor ah,ah
  add ax,word ptr Base
  mov byte ptr es:[di],al
@skipPixel:
  inc di
  dec cx
  jne @pixel
  add di,$140
  sub di,bx
  dec dx
  jne @nextRow
  pop ds
  inc bx
  add CursorX,bx
end;

{ 7:0B6F. Turns a text into the big font's letter numbers (plus one); @NPAGE, @CPAGE, @SCORE and @PICK1 to
  @PICK4 become the codes $8A to $90. }
procedure Encode(var S: String);
var
  J: Integer;
  Unused: Word;
  I: Integer;
  Code: Byte;
  Res: String;
  Name: String[5];
  Plain: Boolean;
begin
  Res := '';
  HasCode := 0;
  for I := 1 to Length(S) do
  begin
    Plain := True;
    if AllCaps then
      S[I] := UpCase(S[I]);
    if S[I] = '@' then
    begin
      Plain := False;
      Name := Copy(S, I + 1, 5);
      for J := 1 to 5 do
        Name[J] := UpCase(Name[J]);
      if Name = 'NPAGE' then
        Name := #$8A
      else if Name = 'CPAGE' then
        Name := #$8B
      else if Name = 'SCORE' then
        Name := #$8C
      else if Name = 'PICK1' then
        Name := #$8D
      else if Name = 'PICK2' then
        Name := #$8E
      else if Name = 'PICK3' then
        Name := #$8F
      else if Name = 'PICK4' then
        Name := #$90
      else
        Plain := True;
      if not Plain then
      begin
        Res := Res + Name;
        Inc(I, 5);                      { past the code's name }
        HasCode := 1
      end
    end;
    if Plain then
    begin
      case S[I] of
      'A'..'Z': Code := Ord(S[I]) - $41;
      'a'..'z': Code := Ord(S[I]) + 26 - $61;
      '0'..'9': Code := Ord(S[I]) + $34 - $30;
      '[': Code := $3E;
      ']': Code := $3F;
      '<': Code := $40;
      '>': Code := $41;
      #$81: Code := $42;
      #$80: Code := $43;
      #$82: Code := $44;
      #$83: Code := $45;
      #$84: Code := $46;
      #$85: Code := $47;
      #$86: Code := $48;
      #$87: Code := $49;
      #$88: Code := $4A;
      #$89: Code := $4B;
      #$8A: Code := $4C;
      #$8B: Code := $4D;
      #$8C: Code := $4E;
      #$8D: Code := $4F;
      #$8E: Code := $50;
      #$8F: Code := $51;
      #$90: Code := $52;
      #$91: Code := $53;
      #$92: Code := $54;
      #$93: Code := $55;
      #$94: Code := $56;
      #$95: Code := $57;
      #$96: Code := $58;
      #$9A: Code := $59;
      #$97: Code := $5A;
      #$98: Code := $5B;
      #$99: Code := $5C;
      #$9B: Code := $5D;
      #$A0: Code := $5E;
      #$A1: Code := $5F;
      #$A2: Code := $60;
      #$A3: Code := $61;
      #$A4: Code := $62;
      #$A5: Code := $63;
      ',': Code := $64;
      '.': Code := $65;
      '?': Code := $66;
      '-': Code := $67;
      '+': Code := $68;
      '=': Code := $69;
      '!': Code := $6A;
      '#': Code := $6B;
      '%': Code := $6C;
      '&': Code := $6D;
      '(': Code := $6E;
      ')': Code := $6F;
      ';': Code := $70;
      ':': Code := $71;
      '''': Code := $72;
      '"': Code := $73;
      else
        Code := $7E
      end;
      Res := Res + Chr(Code + 1)
    end
  end;
  S := Res
end;

{ 7:1089. Encode without the @ codes. It declares Encode's locals in Encode's order, and J, Name and Plain, which
  Encode uses for the @ codes, are never used here. }
procedure EncodePlain(var S: String); near;
var
  J: Integer;
  Unused: Word;
  I: Integer;
  Code: Byte;
  Res: String;
  Name: String[5];
  Plain: Boolean;
begin
  Res := '';
  for I := 1 to Length(S) do
  begin
    case S[I] of
    'A'..'Z': Code := Ord(S[I]) - $41;
    'a'..'z':
      if AllCaps then
        Code := Ord(S[I]) - $61
      else
        Code := Ord(S[I]) + 26 - $61;
    '0'..'9': Code := Ord(S[I]) + $34 - $30;
    '[': Code := $3E;
    ']': Code := $3F;
    '<': Code := $40;
    '>': Code := $41;
    #$81: Code := $42;
    #$80: Code := $43;
    #$82: Code := $44;
    #$83: Code := $45;
    #$84: Code := $46;
    #$85: Code := $47;
    #$86: Code := $48;
    #$87: Code := $49;
    #$88: Code := $4A;
    #$89: Code := $4B;
    #$8A: Code := $4C;
    #$8B: Code := $4D;
    #$8C: Code := $4E;
    #$8D: Code := $4F;
    #$8E: Code := $50;
    #$8F: Code := $51;
    #$90: Code := $52;
    #$91: Code := $53;
    #$92: Code := $54;
    #$93: Code := $55;
    #$94: Code := $56;
    #$95: Code := $57;
    #$96: Code := $58;
    #$9A: Code := $59;
    #$97: Code := $5A;
    #$98: Code := $5B;
    #$99: Code := $5C;
    #$9B: Code := $5D;
    #$A0: Code := $5E;
    #$A1: Code := $5F;
    #$A2: Code := $60;
    #$A3: Code := $61;
    #$A4: Code := $62;
    #$A5: Code := $63;
    ',': Code := $64;
    '.': Code := $65;
    '?': Code := $66;
    '-': Code := $67;
    '+': Code := $68;
    '=': Code := $69;
    '!': Code := $6A;
    '#': Code := $6B;
    '%': Code := $6C;
    '&': Code := $6D;
    '(': Code := $6E;
    ')': Code := $6F;
    ';': Code := $70;
    ':': Code := $71;
    '''': Code := $72;
    '"': Code := $73;
    else
      Code := $7E
    end;
    Res := Res + Chr(Code + 1)
  end;
  S := Res
end;

{ 7:13DB. A text's width in pixels in the font in use. }
function TextWidth(S: String): Integer;
var
  I, W: Integer;
begin
  EncodePlain(S);
  W := 0;
  for I := 1 to Length(S) do
    if GlyphOfs[CurrentFont, Ord(S[I])] <> $FFFF then
      Inc(W, MemW[FontSeg[CurrentFont]:GlyphOfs[CurrentFont, Ord(S[I])]] + 1)
    else
      Inc(W, SpaceWidth[CurrentFont]);
  TextWidth := W
end;

{ 7:1496. Puts the numbers in for the codes Encode left: pages, the score and the four pickups. }
procedure ExpandCodes(var S: String); near;
var
  Unused: Word;
  I: Integer;
  Num: String[8];
  Res: String;
  C: Char;
begin
  Res := '';
  for I := 1 to Length(S) do
  begin
    C := S[I];
    Num := '';
    if C = #$8A then
      Str(PageCount, Num)
    else if C = #$8B then
      Str(Page, Num)
    else if C = #$8C then
    begin
      Str(GameScore, Num);
      Num := Num + '00'                 { two noughts where the tally adds one: as in the exe }
    end
    else if C = #$8D then
      Str(Ammo[1], Num)
    else if C = #$8E then
      Str(Ammo[2], Num)
    else if C = #$8F then
      Str(Ammo[3], Num)
    else if C = #$90 then
      Str(Ammo[4], Num)
    else
    begin
      Res := Res + C;
      Continue
    end;
    Encode(Num);
    Res := Res + Num
  end;
  S := Res
end;

{ 7:1659. Draws a text at X, Y in the font in use: its shadow first, then shifted or plain letters. }
procedure DrawText(X, Y: Integer; S: String);
var
  SaveX, SaveY: Integer;
  Unused: Word;
  I: Integer;
  P: Pointer;
begin
  if Length(S) <> 0 then
  begin
    EncodePlain(S);
    CursorX := X;
    CursorY := Y;
    if Shadow then
    begin
      SaveX := CursorX;
      SaveY := CursorY;
      for I := 1 to Length(S) do
        if GlyphOfs[CurrentFont, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(FontSeg[CurrentFont], GlyphOfs[CurrentFont, Ord(S[I])]);
          PutColored(CursorX - 1, CursorY + 1, ShadowColor, P^)
        end
        else
          Inc(CursorX, SpaceWidth[CurrentFont]);
      CursorX := SaveX;
      CursorY := SaveY
    end;
    if ColorShift and $FF <> 0 then
      for I := 1 to Length(S) do
        if GlyphOfs[CurrentFont, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(FontSeg[CurrentFont], GlyphOfs[CurrentFont, Ord(S[I])]);
          PutShifted(CursorX, CursorY, ColorShift, P^)
        end
        else
          Inc(CursorX, SpaceWidth[CurrentFont])
    else
      for I := 1 to Length(S) do
        if GlyphOfs[CurrentFont, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(FontSeg[CurrentFont], GlyphOfs[CurrentFont, Ord(S[I])]);
          PutMasked(CursorX, CursorY, P^)
        end
        else
          Inc(CursorX, SpaceWidth[CurrentFont])
  end
end;

{ 7:1893. Draws a text at X, Y one pixel tighter than DrawText, without shadow or colours. Its result is never set. }
function DrawString(X, Y: Integer; S: String): Integer;
var
  Unused1, Unused2: Integer;            { where DrawText keeps SaveX and SaveY; never used }
  Unused3: Word;
  I: Integer;
  P: Pointer;
begin
  if Length(S) <> 0 then
  begin
    EncodePlain(S);
    CursorX := X;
    CursorY := Y;
    for I := 1 to Length(S) do
    begin
      if GlyphOfs[CurrentFont, Ord(S[I])] <> $FFFF then
      begin
        P := Ptr(FontSeg[CurrentFont], GlyphOfs[CurrentFont, Ord(S[I])]);
        PutMasked(CursorX, CursorY, P^)
      end
      else
        Inc(CursorX, SpaceWidth[CurrentFont]);
      Dec(CursorX)
    end
  end
end;

{ 7:196D. Draws an encoded text at the cursor, aligned as Align says. SaveX serves twice: first it holds the
  text's width, then it keeps the cursor's X while the shadow is drawn. }
procedure DrawLine(S: String);
var
  SaveX, SaveY: Integer;
  Unused: Word;
  I: Integer;
  P: Pointer;
begin
  if Length(S) <> 0 then
  begin
    if (CurrentFont < 0) or (CurrentFont > 2) then
      FatalError(3, '');
    case Align of
    1:
      begin
        SaveX := 0;
        for I := 1 to Length(S) do
          if GlyphOfs[CurrentFont, Ord(S[I])] <> $FFFF then
          begin
            P := Ptr(FontSeg[CurrentFont], GlyphOfs[CurrentFont, Ord(S[I])]);
            Inc(SaveX, Word(P^) + 1)
          end
          else
            Inc(SaveX, SpaceWidth[CurrentFont]);
        CursorX := Right - SaveX
      end;
    2:
      begin
        SaveX := 0;
        for I := 1 to Length(S) do
          if GlyphOfs[CurrentFont, Ord(S[I])] <> $FFFF then
          begin
            P := Ptr(FontSeg[CurrentFont], GlyphOfs[CurrentFont, Ord(S[I])]);
            Inc(SaveX, Word(P^) + 1)
          end
          else
            Inc(SaveX, SpaceWidth[CurrentFont]);
        CursorX := (Right - Left + 1) div 2 - SaveX div 2 { centred in the box's width, but from 0, not Left }
      end;
    else
      Align := 0
    end;
    if Shadow then
    begin
      SaveX := CursorX;
      SaveY := CursorY;
      for I := 1 to Length(S) do
        if GlyphOfs[CurrentFont, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(FontSeg[CurrentFont], GlyphOfs[CurrentFont, Ord(S[I])]);
          PutColored(CursorX - 1, CursorY + 2, ShadowColor, P^)
        end
        else
          Inc(CursorX, SpaceWidth[CurrentFont]);
      CursorX := SaveX;
      CursorY := SaveY
    end;
    if ColorShift and $FF <> 0 then
      for I := 1 to Length(S) do
        if GlyphOfs[CurrentFont, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(FontSeg[CurrentFont], GlyphOfs[CurrentFont, Ord(S[I])]);
          PutShifted(CursorX, CursorY, ColorShift, P^)
        end
        else
          Inc(CursorX, SpaceWidth[CurrentFont])
    else
      for I := 1 to Length(S) do
        if GlyphOfs[CurrentFont, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(FontSeg[CurrentFont], GlyphOfs[CurrentFont, Ord(S[I])]);
          PutMasked(CursorX, CursorY, P^)
        end
        else
          Inc(CursorX, SpaceWidth[CurrentFont])
  end
end;

{ 7:1D11. DrawLine, then the cursor to the next line's start. }
procedure WriteLine(S: String);
var
  Unused1, Unused2: Word;
begin
  if Length(S) > 0 then
    DrawLine(S);
  Inc(CursorY, FontHeight[CurrentFont] + LineGap);
  CursorX := Left
end;

{ 7:1D5A. Marks font N as not loaded, with no letters. }
procedure ClearFont(N: Integer);
var
  I: Integer;
begin
  FontLoaded[N] := False;
  for I := 0 to $7F do
    GlyphOfs[N, I] := $FFFF
end;

{ 7:1D8D. Takes font N out of the fonts' block, moving what follows it down and its letters with it; the later
  fonts' FontStart and FontBlock are left as they were. }
procedure FreeFont(N: Integer); near;
var
  Start, Size, Unused1, Unused2, NewOfs, Unused3, I, BufSeg, BufOfs, Unused4, Unused5, Unused6, F, C, Unused7: Word;
begin
  if FontLoaded[N] then
  begin
    FontLoaded[N] := False;
    for I := 0 to $7F do
      GlyphOfs[N, I] := $FFFF;
    Start := FontStart[N];
    Size := FontSize[N];
    BufSeg := Seg(FontBlock^);
    BufOfs := Ofs(FontBlock^);
    Move(Mem[BufSeg:Start + Size], Mem[BufSeg:Start], $FA00 - Size - Start);
    for F := 0 to 2 do
      if FontLoaded[F] then
        for C := 0 to $7F do
          if (GlyphOfs[F, C] <> $FFFF) and (GlyphOfs[F, C] > Start) then
          begin
            NewOfs := GlyphOfs[F, C] - Size;
            GlyphOfs[F, C] := NewOfs
          end
  end
end;

{ 7:1EA5. Loads font N (0 to 2) from Name.0FN at FontBlock, which then points past it. }
procedure LoadFont(Name: String; N: Integer);
var
  Unused1, Unused2, Unused3, Unused4: Word;
  Dot, Len: Integer;
  Unused5: Word;
  C: Integer;
  Total, BufSeg, BufOfs: Word;
  Header: String[19];
  F: File;
  P: Pointer;
begin
  if N > 2 then
    FatalError(2, Name);
  if not FontLoaded[N] then
  begin
    Dot := Pos('.', Name);
    if Dot > 0 then
      Delete(Name, Dot, Length(Name) - Dot + 1);
    Name := Name + '.0FN';
    OpenData(Name, F);
    ReadData(F, Header[1], $13);
    Header[0] := #$13;
    if Header <> FontId then
      FatalError(3, Name);
    ReadData(F, SpaceWidth[N], 1);
    ReadData(F, FontHeight[N], 1);
    BufSeg := Seg(FontBlock^);
    FontSeg[N] := BufSeg;
    BufOfs := Ofs(FontBlock^);
    FontStart[N] := BufOfs;
    Total := 0;
    C := 0;
    while not Eof(F) do
    begin
      ReadData(F, Len, 2);
      if Len <= 0 then
        GlyphOfs[N, C] := $FFFF
      else
      begin
        GlyphOfs[N, C] := BufOfs;
        P := Ptr(FontSeg[N], GlyphOfs[N, C]);
        ReadPacked(F, P^, Len);
        Inc(BufOfs, Len);
        Inc(Total, Len);
        if BufOfs > $FA00 then
          FatalError(3, Name)
      end;
      Inc(C)
    end;
    FontSize[N] := Total;
    FontBlock := Ptr(BufSeg, BufOfs);
    Close(F);
    if IOResult <> 0 then
      FatalError(8, Name);
    FontLoaded[N] := True
  end
end;

{ PlayScene alone in this unit has I/O checking on in the exe: its FilePos and Close calls are each checked (its
  Reset is not, by the $I- around it) }
{$I+}
{ 7:301E. Plays scene Name (.0SC): pages of pictures, text and animations, turned by the keys or the clock. FontBuf
  is the fonts' block, Screen the picture's buffer, Work a buffer for packed pictures. }
procedure PlayScene(Name: String; FontBuf, Screen, Work: Word);
var
  Unused1, Unused2: Word;
  PagePos, ImageBase: LongInt;
  Unused3, Unused4: Word;
  ImageCount, I, J: Integer;
  Unused5, Back, FadePending, NeedMode, Done, MusicPaused: Boolean; { Back: never read; MusicPaused: only ever False }
  Song: String[13];
  KeyWait, StopPending: Boolean;        { a Y or N page; the song stops at the page's end or the next song }

  { 7:20F2. Takes the page off the screen as Transition says. }
  procedure EndFade; near;
  begin
    case Transition of
    3: SlideClear;
    4: ;
    else
      FadeOut($F)
    end;
    FadePending := False
  end;

  { 7:223D. Shows page Number and waits for its end. }
  procedure ShowPage(Number: Integer); near;
  var
    SavePos, Pos: LongInt;
    J, I, K, X, Y: Integer;
    Cmd: Char;
    Color, N, Speed: Byte;
    S: String;
    Animating, Next: Boolean;

    { 7:211F. The graphics mode (once), then the picture built so far onto the screen. }
    procedure ShowScreen; near;
    begin
      if NeedMode then
      begin
        SetMode13;
        NeedMode := False
      end;
      case Transition of
      1:
        begin
          asm
            mov ax,SegA000
            mov es,ax
            xor di,di
            mov cx,$3E80
            cld
            db $66; xor ax,ax
            db $66; rep stosw
          end;
          SetPalette(@MainPalette);
          Move(MainPalette, BlendPalette, $300);
          Dissolve(DrawScreen, 8);
          DrawScreen := SegA000
        end;
      2:
        begin
          asm
            mov ax,SegA000
            mov es,ax
            xor di,di
            mov cx,$3E80
            cld
            db $66; xor ax,ax
            db $66; rep stosw
          end;
          SetPalette(@MainPalette);
          Move(MainPalette, BlendPalette, $300);
          Iris(DrawScreen);
          DrawScreen := SegA000
        end;
      4:
        begin
          SetPalette(@MainPalette);
          Move(MainPalette, BlendPalette, $300);
          asm
            mov dx,ds
            mov es,SegA000
            mov ds,DrawScreen
            xor di,di
            xor si,si
            mov cx,$3E80
            cld
            db $66; rep movsw
            mov ds,dx
            mov DrawScreen,es
          end
        end;
      else
        asm
          mov dx,ds
          mov ax,SegA000
          mov es,ax
          mov ax,DrawScreen
          mov ds,ax
          xor di,di
          xor si,si
          mov cx,$3E80
          cld
          db $66; rep movsw
          mov ds,dx
        end;
        DrawScreen := SegA000;
        FadeIn(@MainPalette, $F)
      end
    end;

  begin
    if FadePending then
      EndFade;
    KeyWait := False;
    MusicPaused := False;
    StopPending := False;
    for K := 0 to 7 do
      Anims[K].Playing := False;
    Back := False;
    FadePending := True;
    PageDelay := 0;
    Animating := False;
    AutoNext := True;
    TimerTicks := 0;
    LastTick := 0;
    Left := 0;
    Right := $13F;
    Top := 0;
    Bottom := $C7;
    CursorX := 0;
    CursorY := 0;
    DrawScreen := Screen;
    asm
      mov ax,DrawScreen
      mov es,ax
      db $66; xor ax,ax
      xor di,di
      mov cx,$3E80
      db $66; rep stosw
    end;
    if (Number < 1) or (Number > PageCount) then
      FatalError(2, Name);
    SeekData(Script, Number * 4 + $19 - 4);
    ReadData(Script, PagePos, 4);
    SeekData(Script, PagePos);
    repeat
      ReadData(Script, Cmd, 1);
      if Cmd = Commands[0] then { P: the page's number, and a picture's palette }
      begin
        ReadData(Script, Page, 2);
        ReadData(Script, ImageNo, 2);
        if (ImageNo < 0) or (ImageNo > ImageCount) then
          FatalError(2, Name);
        SavePos := FilePos(Script);
        SeekData(Script, ImageBase + 2 + ImageNo * 4);
        ReadData(Script, Pos, 4);
        SeekData(Script, Pos);
        ReadPacked(Script, MainPalette, 0);
        SeekData(Script, SavePos)
      end
      else if Cmd = Commands[10] then { S: the page so far onto the screen }
        ShowScreen
      else if Cmd = Commands[1] then { E: the page's end }
      begin
        if DrawScreen <> SegA000 then
          ShowScreen;
        Break
      end
      else if Cmd = Commands[2] then { L: a picture at X, Y }
      begin
        ReadData(Script, X, 2);
        ReadData(Script, Y, 2);
        ReadData(Script, ImageNo, 2);
        if (ImageNo < 0) or (ImageNo > ImageCount) then
          FatalError(2, Name);
        SavePos := FilePos(Script);
        SeekData(Script, ImageBase + 2 + ImageNo * 4);
        ReadData(Script, Pos, 4);
        SeekData(Script, Pos);
        ReadPacked(Script, Mem[Work:0], 0);
        PutBlock(X, Y, Mem[Work:0]);
        SeekData(Script, SavePos)
      end
      else if Cmd = Commands[15] then { T: a picture tiled over the screen }
      begin
        ReadData(Script, ImageNo, 2);
        if (ImageNo < 0) or (ImageNo > ImageCount) then
          FatalError(2, Name);
        SavePos := FilePos(Script);
        SeekData(Script, ImageBase + 2 + ImageNo * 4);
        ReadData(Script, Pos, 4);
        SeekData(Script, Pos);
        ReadPacked(Script, Mem[Work:0], 0);
        X := MemW[Work:0];
        Y := MemW[Work:2];
        for I := 200 div Y downto 0 do
          for J := 320 div X downto 0 do
            PutBlock(Word(J) * Word(X), Word(I) * Word(Y), Mem[Work:0]);
        SeekData(Script, SavePos)
      end
      else if Cmd = Commands[8] then { F: the font to use }
      begin
        ReadData(Script, CurrentFont, 2);
        if not FontLoaded[CurrentFont] then
          FatalError(2, '')
      end
      else if Cmd = Commands[26] then { _: the gap between lines }
        ReadData(Script, LineGap, 2)
      else if Cmd = Commands[6] then { A: the letters' colour shift }
        ReadData(Script, ColorShift, 2)
      else if Cmd = Commands[19] then { $DB: the shadow, and its colour }
      begin
        ReadData(Script, Shadow, 1);
        ReadData(Script, ShadowColor, 1)
      end
      else if Cmd = Commands[17] then { J: the alignment }
        ReadData(Script, Align, 1)
      else if Cmd = Commands[11] then { ?: the transition }
        ReadData(Script, Transition, 1)
      else if Cmd = Commands[30] then { #: a question: Y or N ends the page }
        KeyWait := True
      else if Cmd = Commands[16] then { W: the text box }
      begin
        ReadData(Script, Left, 2);
        CursorX := Left;
        ReadData(Script, Top, 2);
        CursorY := Top;
        ReadData(Script, Right, 2);
        ReadData(Script, Bottom, 2)
      end
      else if Cmd = Commands[20] then { $B1: the text box shaded }
      begin
        ReadData(Script, K, 2);
        MakeShadeTable(@MainPalette, @ShadeTable, K);
        ShadeRect(DrawScreen, Left, Top, Right, Bottom, @ShadeTable)
      end
      else if Cmd = Commands[25] then { space: the text box filled with a colour }
      begin
        ReadData(Script, Color, 1);
        asm
          mov ax,DrawScreen
          mov es,ax
          mov di,Top
          mov dx,di
          shl di,8
          shl dx,6
          add di,dx
          add di,Left
          mov bx,Right
          sub bx,Left
          mov al,byte ptr Color
          mov ah,al
          mov dx,Bottom
          sub dx,Top
          { Right and Bottom stay out; with an odd width each row starts a pixel further left }
@fillRow:
          mov cx,bx
          shr cx,1
          rep stosw
          add di,$140
          sub di,bx
          dec dx
          jne @fillRow
        end
      end
      else if Cmd = Commands[9] then { R: a font freed }
      begin
        ReadData(Script, K, 2);
        FreeFont(K)
      end
      else if Cmd = Commands[23] then { Q: the scene ends after this page }
        Skip := True
      else if Cmd = Commands[12] then { G: the cursor }
      begin
        ReadData(Script, CursorX, 2);
        ReadData(Script, CursorY, 2)
      end
      else if Cmd = Commands[18] then { ]: seconds the page stays; whether keys turn it }
      begin
        ReadData(Script, Speed, 1);
        BiosTicks := 0;
        PageDelay := Speed * $12;
        ReadData(Script, AutoNext, 1)
      end
      else if Cmd = Commands[21] then { $A6: an animation loaded }
      begin
        ReadData(Script, N, 1);
        ReadData(Script, X, 2);
        ReadData(Script, Y, 2);
        ReadData(Script, Speed, 1);
        ReadData(Script, ImageNo, 2);
        if (ImageNo < 0) or (ImageNo > ImageCount) then
          FatalError(2, Name);
        SavePos := FilePos(Script);
        SeekData(Script, ImageBase + 2 + ImageNo * 4);
        ReadData(Script, Pos, 4);
        SeekData(Script, Pos);
        LoadAnim(N, Speed, Work, Y * $140 + X);
        SeekData(Script, SavePos)
      end
      else if Cmd = Commands[29] then { H: all capitals }
        ReadData(Script, AllCaps, 1)
      else if Cmd = Commands[24] then { >: Back, which is never read }
        Back := True
      else if Cmd = Commands[22] then { $A7: an animation started }
      begin
        ReadData(Script, N, 1);
        Anims[N].Playing := True;
        Animating := True
      end
      else if Cmd = Commands[7] then { X: a font loaded }
      begin
        ReadData(Script, CurrentFont, 2);
        ReadData(Script, S[0], 1);
        ReadData(Script, S[1], Ord(S[0]));
        LoadFont(S, CurrentFont)
      end
      else if Cmd = Commands[3] then { *: a song }
      begin
        ReadData(Script, S[0], 1);
        ReadData(Script, S[1], Ord(S[0]));
        if SoundOn then
        begin
          if StopPending then
            StopSceneSong;
          StartSong(S)
        end
      end
      else if Cmd = Commands[4] then { (: a song, but S plays, not the name read }
      begin
        ReadData(Script, Song[0], 1);
        ReadData(Script, Song[1], Ord(Song[0]));
        if SoundOn then
        begin
          if StopPending then
            StopSceneSong;
          StartSong(S)
        end
      end
      else if Cmd = Commands[5] then { -: the song stops }
      begin
        if SoundOn then
          StopPending := True
      end
      else if Cmd = Commands[27] then { |: a text screen, and the scene ends }
      begin
        RestoreText;
        ReadData(Script, ImageNo, 2);
        if (ImageNo < 0) or (ImageNo > ImageCount) then
          FatalError(2, Name);
        SavePos := FilePos(Script);
        SeekData(Script, ImageBase + 2 + ImageNo * 4);
        ReadData(Script, Pos, 4);
        SeekData(Script, Pos);
        ReadPacked(Script, Mem[SegB800:0], $FA0);
        SeekData(Script, SavePos);
        Skip := True
      end
      else if Cmd = Commands[28] then { ": the text cursor }
      begin
        ReadData(Script, X, 2);
        ReadData(Script, Y, 2);
        GotoXY(X, Y)
      end
      else if Cmd = Commands[13] then { @: a line of text }
      begin
        ReadData(Script, S[0], 1);
        ReadData(Script, S[1], Ord(S[0]));
        WriteLine(S)
      end
      else if Cmd = Commands[14] then { ^: a line of text with @ codes }
      begin
        ReadData(Script, S[0], 1);
        ReadData(Script, S[1], Ord(S[0]));
        ExpandCodes(S);
        WriteLine(S)
      end
    until False;
    Next := False;
    repeat                              { the page's end: a key, the clock, or the animations' end }
      Animating := Animate(Work);
      if KeyWait then
      begin
        if JoystickOn = 1 then
        begin
          ReadJoystick;
          if JoyX = -1 then
            Keys[$15] := True;
          if JoyX = 1 then
            Keys[$31] := True
        end;
        if Keys[1] or Keys[$31] then    { Esc or N: the scene ends }
        begin
          Next := True;
          Skip := True;
          Keys[1] := False;
          Keys[$31] := False;
          Answer := False
        end;
        if Keys[$15] or Keys[$2C] then  { Y, or Z, the key German keyboards label Y: the next page }
        begin
          Inc(Page);
          if Page > PageCount then
          begin
            Page := PageCount;
            Done := True
          end;
          Next := True;
          Keys[$15] := False;
          Keys[$2C] := False;
          Answer := True
        end
      end
      else
      begin
        if JoystickOn = 1 then
        begin
          ReadJoystick;
          if (JoyX = -1) or (JoyY = -1) then
            Keys[$48] := True;
          if (JoyX = 1) or (JoyY = 1) or JoyButton then
            Keys[$50] := True
        end;
        if Keys[1] then
        begin
          Done := True;
          Next := True
        end
        else if AutoNext then
          if Keys[$48] or Keys[$4B] or Keys[$49] then { up, left, Page Up }
          begin
            if Page > 1 then
            begin
              Dec(Page);
              Next := True;
              Skip := False
            end;
            Keys[$48] := False;
            Keys[$49] := False;
            Keys[$4B] := False;
            KeyHit := False;
            Back := False
          end
          { space, down, right, Page Down, Enter }
          else if Keys[$39] or Keys[$50] or Keys[$4D] or Keys[$51] or Keys[$1C] then
          begin
            Inc(Page);
            if Page > PageCount then
            begin
              Page := PageCount;
              Done := True
            end;
            Next := True;
            Back := False;
            KeyHit := False;
            Keys[$4D] := False;
            Keys[$1C] := False;
            Keys[$50] := False;
            Keys[$39] := False;
            Keys[$51] := False
          end;
        if (PageDelay = 0) and not Animating and not AutoNext or (PageDelay <> 0) and (BiosTicks > PageDelay) then
        begin
          Next := True;
          Inc(Page);
          if Page > PageCount then
          begin
            Page := PageCount;
            Done := True
          end
        end
      end
    until Next;
    if SamplesLoaded then
      FreeSamples;
    EndFade;
    if StopPending then
      StopSceneSong;
    if MusicPaused then
    begin
      StartSong(Song);
      MusicPaused := False
    end
  end;

begin
  if SoundOn and not SpeakerOnly then
    PaletteActive := True;
  KeyHit := False;
  Answer := False;
  StopPending := False;
  AllCaps := False;
  FadePending := False;
  DirectVideo := False;
  NeedMode := True;
  Shadow := False;
  LineGap := 0;
  Align := 0;
  Transition := 0;
  ColorShift := 0;
  Page := 1;
  CurrentFont := $FF;
  Done := False;
  for I := 0 to 2 do
    FontLoaded[I] := False;
  for I := 0 to 2 do
    for J := 0 to $7F do
      GlyphOfs[I, J] := $FFFF;
  FontBlock := Ptr(FontBuf, 0);
  if Pos('.', Name) = 0 then
    Name := Name + '.0SC';
  Assign(Script, Name);
  {$I-}
  Reset(Script, 1);
  {$I+}
  if IOResult <> 0 then
  begin
    SceneOK := False;
    Exit
  end;
  SeekData(Script, $13);
  ReadData(Script, ImageBase, 4);
  ReadData(Script, PageCount, 2);
  SeekData(Script, ImageBase);
  ReadData(Script, ImageCount, 2);
  Skip := False;
  if KeyboardOn then
  begin
    FillChar(Keys, $60, 0);
    KeyHit := False
  end;
  repeat
    ShowPage(Page)
  until Done or Skip;
  if StopPending then
    StopSceneSong;
  if MusicPaused then
    StartSong(Song);
  if FadePending then
    FadeOut($F);
  Close(Script);
  Left := 0;
  Right := $13F;
  Top := 0;
  Bottom := $C7;
  SceneOK := True;
  AllCaps := True;
  NoSound
end;
{$I-}

end.
