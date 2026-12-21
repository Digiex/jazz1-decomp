{ JazzVga: Jazz Jackrabbit 1.3's video and packed-data routines (JAZZ.EXE, 6:2222-2CDC, initialization
6:2CB1). Reconstructed from the executable's code. }
unit JazzVga;
{$F+,G+,S-,R-,I-}
{$C MOVEABLE PRELOAD PERMANENT}
interface
uses SndCalls, JazzData;

type
  TPalette = array[0..767] of Byte;

const
  RowOffsets: array[0..199] of Word = (
    0, 320, 640, 960, 1280, 1600, 1920, 2240, 2560, 2880,
    3200, 3520, 3840, 4160, 4480, 4800, 5120, 5440, 5760, 6080,
    6400, 6720, 7040, 7360, 7680, 8000, 8320, 8640, 8960, 9280,
    9600, 9920, 10240, 10560, 10880, 11200, 11520, 11840, 12160, 12480,
    12800, 13120, 13440, 13760, 14080, 14400, 14720, 15040, 15360, 15680,
    16000, 16320, 16640, 16960, 17280, 17600, 17920, 18240, 18560, 18880,
    19200, 19520, 19840, 20160, 20480, 20800, 21120, 21440, 21760, 22080,
    22400, 22720, 23040, 23360, 23680, 24000, 24320, 24640, 24960, 25280,
    25600, 25920, 26240, 26560, 26880, 27200, 27520, 27840, 28160, 28480,
    28800, 29120, 29440, 29760, 30080, 30400, 30720, 31040, 31360, 31680,
    32000, 32320, 32640, 32960, 33280, 33600, 33920, 34240, 34560, 34880,
    35200, 35520, 35840, 36160, 36480, 36800, 37120, 37440, 37760, 38080,
    38400, 38720, 39040, 39360, 39680, 40000, 40320, 40640, 40960, 41280,
    41600, 41920, 42240, 42560, 42880, 43200, 43520, 43840, 44160, 44480,
    44800, 45120, 45440, 45760, 46080, 46400, 46720, 47040, 47360, 47680,
    48000, 48320, 48640, 48960, 49280, 49600, 49920, 50240, 50560, 50880,
    51200, 51520, 51840, 52160, 52480, 52800, 53120, 53440, 53760, 54080,
    54400, 54720, 55040, 55360, 55680, 56000, 56320, 56640, 56960, 57280,
    57600, 57920, 58240, 58560, 58880, 59200, 59520, 59840, 60160, 60480,
    60800, 61120, 61440, 61760, 62080, 62400, 62720, 63040, 63360, 63680);       { where each row of mode 13h starts }

var
  AnimateColors: Boolean;               { the colours move (the colour animation option) }
  SlowColors: Boolean;                  { the colours go to the DAC a byte at a time (slow colour option) }
  MainPalette: TColors;                 { the palette as loaded: the level's, a scene's or the menu's }
  EpisodePalette: TShades;              { the episodes' palette }
  Gradient: TColors;                    { a level's colours by height, first third; the menus' second palette }
  Gradient2: TColors;                   { a level's colours by height, second third }
  Gradient3: TColors;                   { a level's colours by height, last third; the episodes' palette kept }
  UntintedPalette: TColors;             { the level's palette before its water tint }
  CycleTable: TColors;                  { colours $70-$7E and $F0-$FE for each of the cycle's 8 steps }
  Unread577C: array[1..764] of Byte;    { never used }
  Buffers: array[0..20] of Pointer;     { the big buffers: startup fills 1 to 17 }
  BufferSelectors: array[1..20] of Word; { their selectors }
  DrawSelector: Word;                   { the buffer drawn into (SelectDrawBuffer) }
  DrawBuffer: Byte;                     { its number; never read }
  ShadeTable: array[0..$FF] of Byte;    { a scene's shading, from MakeShadeTable }
  ShadeTable2: array[0..$FF] of Byte;   { a second table: the episodes' blend, the difficulty dissolve's order }
  BlendPalette: array[0..1] of TPalette; { the palette shown; the second, a fade's blend when the first is its target }
  CurrentPalette: Pointer;              { the palette shown: BlendPalette }
  FadeTarget: Pointer;                  { a fade's palettes (StartPaletteTransition) }
  FadeSource: Pointer;
  OtherPalette: Pointer;                { PaletteStorage }
  PaletteStorage: array[0..1] of TPalette; { the other end of most fades; the second as in BlendPalette }
  Fading: Boolean;
  RetraceCount: Integer;                { set to 0 by StartPaletteTransition, never read }
  Unread690C: array[1..2] of Byte;      { never used }
  FadeStep: Integer;
  FadeLength: Word;

procedure SkipPacked(var F: File; UnpackedSize: Word);
procedure ReadPacked(var F: File; var Dest; UnpackedSize: Word);
function CopyToPlanes(SourceSeg, Left, Top, Right, Bottom, Dest: Word): Word;
procedure Dissolve(SourceSeg: Word; Delay: Integer);
procedure Iris(SourceSeg: Word);
procedure SlideClear;
procedure EnableAllPlanes;
procedure SetLatchMode;
procedure SetNormalMode;
procedure CopyBytes(Source, Dest: Pointer; Count: Word);
procedure FillBytes(Dest: Pointer; Count, Value: Word);
procedure SetBorder(Color: Byte);
procedure SetDataRotate(Mode: Byte);
procedure SelectPlane(Plane: Byte);
procedure WritePlanes(SourceSeg, SourceOfs, Dest, Count: Word);
procedure SetPalette(Source: Pointer);
procedure SelectDrawBuffer(Index: Byte);
procedure SetDisplayStart(Start: Word);
procedure FlipPage(Start: Word);
procedure FadeOut(Steps: Integer);
procedure FadeIn(Source: Pointer; Steps: Integer);
procedure ApproachPalette(Target: Pointer; Unused: Word);
procedure WaitRetrace;
procedure RetraceClick;
procedure StartPaletteTransition(Target, Source: Pointer; Duration: Integer);
procedure AdvancePalette;
procedure AdvancePaletteDirect;
procedure SetBiosPalette(Source: Pointer);
procedure MakeShadeTable(Palette, Table: Pointer; Scale: Word);
procedure ShadeRect(BufferSeg, Left, Top, Right, Bottom: Word; Table: Pointer);

implementation
uses JazzSfx, Crt;

{ 6:2222. Passes over a packed block in F (its size first). UnpackedSize is never read. }
procedure SkipPacked(var F: File; UnpackedSize: Word);
var
  Size: Word;
begin
  ReadData(F, Size, 2);
  SeekData(F, FilePos(F) + Size)
end;

{ 6:225B. Reads a packed block from F to PackedSelector:0 and unpacks it to Dest: runs and copies up to a zero
  count, then one byte more. UnpackedSize is never read. }
procedure ReadPacked(var F: File; var Dest; UnpackedSize: Word);
var
  Size: Word;
begin
  ReadData(F, Size, 2);
  ReadData(F, Mem[PackedSelector:0], Size);
  asm
    push ds
    les di,Dest
    mov ds,PackedSelector
    mov si,0
  @@run:
    xor ah,ah
    lodsb
    and al,al
    jz @@last
    jns @@raw
    sub ax,$80
    mov cx,ax
    lodsb
    jcxz @@last
    rep stosb
    jmp @@run
  @@raw:
    mov cx,ax
    jcxz @@last
    rep movsb
    jmp @@run
  @@last:
    movsb
    pop ds
  end
end;

{ 6:2382. Copies a rectangle of a 320-byte-wide buffer at SourceSeg (Right left out, Bottom included) to the four
  planes at Dest, every fourth pixel to a plane; returns its width in bytes. }
function CopyToPlanes(SourceSeg, Left, Top, Right, Bottom, Dest: Word): Word;
var
  Plane, Pass: Integer;
  OutputAt, InputAt: Word;
  Extent: record Width, Height: Word end;   { Height is never used }
  Start: Word;

  { 6:22B4. One plane's pixels, then on to the next plane. }
  procedure CopyPlane; near;
  var
    Y, X: Integer;
  begin
    SelectPlane(Plane);
    InputAt := Start;
    OutputAt := Dest;
    for Y := 0 to Bottom do
    begin
      for X := 0 to Extent.Width - 1 do
        Mem[SegA000:OutputAt + X] := Mem[SourceSeg:InputAt + (X shl 2)];
      Inc(OutputAt, Extent.Width);
      Inc(InputAt, 320)
    end;
    Inc(Start);
    Inc(Plane)
  end;

begin
  EnableAllPlanes;
  Plane := 0;
  Start := RowOffsets[Top] + Left;
  Right := Right - Left;
  Extent.Width := Right shr 2;
  Bottom := Bottom - Top;
  for Pass := 0 to 3 do
    CopyPlane;
  CopyToPlanes := Extent.Width
end;

{ 6:23DB. Waits for the next vertical retrace to start. }
procedure WaitRetrace; assembler;
asm
  mov dx,$3DA
@finish:
  in al,dx
  test al,8
  jnz @finish
@start:
  in al,dx
  test al,8
  jz @start
end;

{ 6:23E9. A click: the PC speaker, when it is the sound device, sounds for one vertical retrace. }
procedure RetraceClick;
begin
  if SpeakerOnly and (SpeakerEnabled > 0) then
  begin
    Sound(100);
    WaitRetrace;
    NoSound
  end
end;

{ 6:240D. Copies the picture at SourceSeg to the screen pixel by pixel in a scattered order: the offsets come from
  AX := (AX + $2B0F) * $35C5, which goes through all 65,536 once; those past the screen are passed over. After every
  Delay + 1 groups of 256 it waits for a retrace. }
procedure Dissolve(SourceSeg: Word; Delay: Integer);
begin
  asm
    push ds
    mov ax,SegA000
    mov es,ax
    mov ax,SourceSeg
    mov ds,ax
    xor cx,cx
    cld
    mov bl,0
  @group:
    mov bh,0
  @pixel:
    add ax,$2B0F
    mov dx,$35C5
    mul dx
    mov si,ax
    cmp si,64000
    jae @skip
    mov dl,[si]
    mov es:[si],dl
  @skip:
    dec bh
    jnz @pixel
    inc cx
    cmp cx,Delay
    jle @advance
    xor cx,cx
    push ax
    mov dx,$3DA
  @start:
    in al,dx
    test al,8
    jz @start
  @finish:
    in al,dx
    test al,8
    jnz @finish
    pop ax
  @advance:
    dec bl
    jnz @group
    pop ds
  end
end;

{ 6:249A. Copies the circle of Radius round CenterX, CenterY from SourceSeg's picture to the screen: one octant
  worked out, mirrored eight ways. }
procedure RevealCircle(SourceSeg: Word; CenterX, CenterY, Radius: Integer); near;
var
  X, Y, StepX, StepY, Error: Integer;

  { 6:245B. Copies the two pixels at PX, PY from ImageSeg to the screen, if PX, PY is on it. }
  procedure Plot(ImageSeg: Word; PX, PY: Integer); near;
  begin
    asm
      push ds
      mov ax,SegA000
      mov es,ax
      mov ax,ImageSeg
      mov ds,ax
      mov ax,PY
      cmp ax,0
      js @done
      cmp ax,200
      jge @done
      mov bx,PX
      cmp bx,0
      js @done
      cmp bx,320
      jge @done
      mov di,ax
      shl ax,8
      shl di,6
      add di,ax
      add di,bx
      mov ax,[di]
      mov es:[di],ax
    @done:
      pop ds
    end
  end;

begin
  X := Radius;
  Y := 0;
  StepX := -2 - 2 * X;
  StepY := 1;
  Error := 0;
  while -StepX >= StepY do
  begin
    Plot(SourceSeg, CenterX + Y, CenterY + X);
    Plot(SourceSeg, CenterX - Y, CenterY + X);
    Plot(SourceSeg, CenterX - Y, CenterY - X);
    Plot(SourceSeg, CenterX + Y, CenterY - X);
    Plot(SourceSeg, CenterX + X, CenterY - Y);
    Plot(SourceSeg, CenterX - X, CenterY - Y);
    Plot(SourceSeg, CenterX + X, CenterY + Y);
    Plot(SourceSeg, CenterX - X, CenterY + Y);
    Inc(Y);
    Inc(Error, StepY);
    if Error > Radius then
    begin
      Inc(Error, StepX);
      Inc(StepX, 2);
      Dec(X)
    end;
    Inc(StepY, 2)
  end
end;

{ 6:25A0. Opens SourceSeg's picture on the screen as a circle growing from the middle, three rings per retrace. }
procedure Iris(SourceSeg: Word);
var
  Radius: Integer;
begin
  Radius := 0;
  while Radius < 220 do
  begin
    RevealCircle(SourceSeg, 160, 100, Radius);
    Inc(Radius);
    RevealCircle(SourceSeg, 160, 100, Radius);
    Inc(Radius);
    RevealCircle(SourceSeg, 160, 100, Radius);
    Inc(Radius);
    asm
      mov dx,$3DA
    @finish:
      in al,dx
      test al,8
      jnz @finish
    @start:
      in al,dx
      test al,8
      jz @start
    end
  end
end;

{ 6:25F6. Slides the picture out to the left: 80 times the next four columns from the left are cleared and the display
  start moves on four pixels, one step a retrace; at the end the start goes back to 0. }
procedure SlideClear; assembler;
asm
  mov ax,SegA000
  mov es,ax
  xor di,di
  mov cx,80
@column:
  mov di,80
  sub di,cx
  shl di,2
  mov bx,50
  db $66
  xor ax,ax
@group:
  db $66
  mov es:[di],ax
  db $66
  mov es:[di+320],ax
  db $66
  mov es:[di+640],ax
  db $66
  mov es:[di+960],ax
  add di,1280
  dec bx
  jnz @group
  mov dx,$3DA
@endRetrace:
  in al,dx
  test al,8
  jnz @endRetrace
  mov dx,$3D4
  mov bx,81
  sub bx,cx
  mov ah,bh
  mov al,$0C
  out dx,ax
  mov ah,bl
  mov al,$0D
  out dx,ax
  mov dx,$3DA
@newRetrace:
  in al,dx
  test al,8
  jz @newRetrace
  loop @column
  mov dx,$3DA
@finish:
  in al,dx
  test al,8
  jnz @finish
  mov dx,$3D4
  xor ax,ax
  mov al,$0C
  out dx,ax
  mov al,$0D
  out dx,ax
  mov dx,$3DA
@start:
  in al,dx
  test al,8
  jz @start
end;

{ 6:266B. All four planes in the map mask. }
procedure EnableAllPlanes; assembler;
asm
  mov dx,$3C4
  mov ax,$0F02
  out dx,ax
end;

{ 6:2673. Graphics controller mode $59: write mode 1 (latch copies), read mode 1. }
procedure SetLatchMode; assembler;
asm
  mov dx,$3CE
  mov ax,$5905
  out dx,ax
end;

{ 6:267B. Graphics controller mode $40: write and read mode 0. }
procedure SetNormalMode; assembler;
asm
  mov dx,$3CE
  mov ax,$4005
  out dx,ax
end;

{ 6:2683. Count bytes from Source to Dest, by words. }
procedure CopyBytes(Source, Dest: Pointer; Count: Word); assembler;
asm
  mov dx,ds
  lds si,Source
  les di,Dest
  mov cx,Count
  shr cx,1
  rep movsw
  adc cx,cx
  rep movsb
  mov ds,dx
end;

{ 6:269F. Count bytes at Dest set to Value's low byte. }
procedure FillBytes(Dest: Pointer; Count, Value: Word); assembler;
asm
  les di,Dest
  mov ax,Value
  mov ah,al
  mov cx,Count
  shr cx,1
  rep stosw
  adc cx,cx
  rep stosb
end;

{ 6:26B9. The border (overscan) colour. }
procedure SetBorder(Color: Byte); assembler;
asm
  mov dx,$3DA
  in al,dx
  mov dx,$3C0
  mov al,$31
  out dx,al
  mov al,Color
  out dx,al
end;

{ 6:26CE. The graphics controller's data rotate register: how writes combine with the latches. }
procedure SetDataRotate(Mode: Byte); assembler;
asm
  mov dx,$3CE
  mov al,3
  mov ah,Mode
  out dx,ax
end;

{ 6:26DE. Only plane Plane in the map mask. }
procedure SelectPlane(Plane: Byte); assembler;
asm
  mov dx,$3C4
  mov al,2
  out dx,al
  inc dx
  mov al,1
  mov cl,Plane
  shl al,cl
  out dx,al
end;

{ 6:26F4. Count bytes to each plane at Dest: plane N takes every fourth byte from SourceOfs + N. }
procedure WritePlanes(SourceSeg, SourceOfs, Dest, Count: Word); assembler;
asm
  push ds
  mov ax,SegA000
  mov es,ax
  mov ds,SourceSeg
  mov si,SourceOfs
  mov di,Dest
  mov cx,Count
  mov dx,$3C4
  mov ax,$102
  out dx,ax
@plane0:
  movsb
  add si,3
  loop @plane0
  mov si,SourceOfs
  add si,1
  mov di,Dest
  mov cx,Count
  mov dx,$3C4
  mov ax,$202
  out dx,ax
@plane1:
  movsb
  add si,3
  loop @plane1
  mov si,SourceOfs
  add si,2
  mov di,Dest
  mov cx,Count
  mov dx,$3C4
  mov ax,$402
  out dx,ax
@plane2:
  movsb
  add si,3
  loop @plane2
  mov si,SourceOfs
  add si,3
  mov di,Dest
  mov cx,Count
  mov dx,$3C4
  mov ax,$802
  out dx,ax
@plane3:
  movsb
  add si,3
  loop @plane3
  pop ds
end;

{ 6:2766. Sends the 256 colours at Source to the DAC once a retrace starts, then copies 768 bytes to CurrentPalette^
  from offset 6 of Source's segment, not from Source, as in the exe. }
procedure SetPalette(Source: Pointer); assembler;
asm
  push ds
  les di,CurrentPalette
  mov cx,768
  lds si,Source
  mov dx,$3DA
@wait:
  in al,dx
  test al,8
  jz @wait
  mov dl,$C8
  xor al,al
  out dx,al
  inc dl
@component:
  lodsb
  out dx,al
  loop @component
  mov si,6
  mov cx,384
  rep movsw
  pop ds
end;

{ 6:2794. Makes buffer Index the one drawn into. }
procedure SelectDrawBuffer(Index: Byte);
begin
  DrawSelector := BufferSelectors[Index];
  DrawBuffer := Index
end;

{ 6:27B1. The CRT controller's display start. }
procedure SetDisplayStart(Start: Word); assembler;
asm
  mov dx,$3D4
  mov bx,Start
  mov ah,bh
  mov al,12
  out dx,ax
  mov ah,bl
  mov al,13
  out dx,ax
end;

{ 6:27C8. SetDisplayStart outside a retrace, then waits for the next one to start. }
procedure FlipPage(Start: Word); assembler;
asm
  mov dx,$3DA
@endRetrace:
  in al,dx
  test al,8
  jnz @endRetrace
  mov dx,$3D4
  mov bx,Start
  mov ah,bh
  mov al,12
  out dx,ax
  mov ah,bl
  mov al,13
  out dx,ax
  mov dx,$3DA
@startRetrace:
  in al,dx
  test al,8
  jz @startRetrace
end;

{ 6:27EF. Fades CurrentPalette^ to black over Steps + 1 retraces. }
procedure FadeOut(Steps: Integer);
var
  Frame: Integer;
  Unused: Word;                       { never used }
  Scratch: Pointer;
  Colors: TPalette;
  Scale: Word;                          { Frame / Steps in 256ths }
  WasActive: Boolean;
begin
  FillBytes(@Colors, SizeOf(Colors), 0);
  Scratch := @Colors;
  WasActive := PaletteActive;
  PaletteActive := False;
  for Frame := Steps downto 0 do
  begin
    if SoundOn and not SpeakerOnly then
      PollSound;
    { as in the exe: 256 divided by Steps unsigned, then a 32-bit multiply (System's) of which the low word is kept }
    Scale := LongInt(256 div Word(Steps)) * LongInt(Frame);
    asm
      push ds
      les di,CurrentPalette
      lds si,Scratch
      mov bx,si
      mov cx,768
    @scale:
      mov al,es:[di]
      xor ah,ah
      mul byte ptr Scale
      mov [si],ah
      inc si
      inc di
      loop @scale
      mov si,bx
      mov cx,768
      mov dx,$3DA
    @endRetrace:
      in al,dx
      test al,8
      jnz @endRetrace
    @startRetrace:
      in al,dx
      test al,8
      jz @startRetrace
      mov dl,$C8
      xor al,al
      out dx,al
      inc dl
    @component:
      lodsb
      out dx,al
      loop @component
      pop ds
    end
  end;
  PaletteActive := WasActive
end;

{ 6:28A3. Fades from black to Source over Steps + 1 retraces; Source then goes to CurrentPalette^. }
procedure FadeIn(Source: Pointer; Steps: Integer);
var
  Frame: Integer;
  Unused: Word;                       { never used }
  Scratch: Pointer;
  Colors: TPalette;
  Scale: Word;                          { Frame / Steps in 256ths }
  WasActive: Boolean;
begin
  FillBytes(@Colors, SizeOf(Colors), 0);
  Scratch := @Colors;
  WasActive := PaletteActive;
  PaletteActive := False;
  for Frame := 0 to Steps do
  begin
    if SoundOn and not SpeakerOnly then
      PollSound;
    { as in FadeOut }
    Scale := LongInt(256 div Word(Steps)) * LongInt(Frame);
    asm
      push ds
      les di,Source
      lds si,Scratch
      mov bx,si
      mov cx,768
    @scale:
      mov al,es:[di]
      xor ah,ah
      mul byte ptr Scale
      mov [si],ah
      inc si
      inc di
      loop @scale
      mov si,bx
      mov cx,768
      mov dx,$3DA
    @endRetrace:
      in al,dx
      test al,8
      jnz @endRetrace
    @startRetrace:
      in al,dx
      test al,8
      jz @startRetrace
      mov dl,$C8
      xor al,al
      out dx,al
      inc dl
    @component:
      lodsb
      out dx,al
      loop @component
      pop ds
    end
  end;
  asm
    mov dx,ds
    les di,CurrentPalette
    lds si,Source
    mov cx,384
    cld
    rep movsw
    mov ds,dx
  end;
  PaletteActive := WasActive
end;

{ 6:2972. Moves BlendPalette's first palette a step towards Target at each of 32 retraces, sending it to the DAC
  each time. A second step is coded but never taken (after one step the colour cannot have passed Target). The last
  argument is never read. }
procedure ApproachPalette(Target: Pointer; Unused: Word);
var
  Frame: Integer;
  Unused1: Word;                       { never used }
  Scratch: Pointer;
  Unused2: Word;                   { never used }
begin
  Scratch := @BlendPalette;
  for Frame := 0 to 31 do
    asm
      cld
      push ds
      les di,Target
      lds si,Scratch
      mov cx,768
    @adjust:
      mov ah,es:[di]
      mov al,[si]
      cmp al,ah
      jl @lighter
      jg @darker
      jmp @next
    @lighter:
      inc al
      cmp al,ah
      jle @putLight
      inc al
    @putLight:
      mov [si],al
      jmp @next
    @darker:
      dec al
      cmp al,ah
      jge @putDark
      dec al
    @putDark:
      mov [si],al
    @next:
      inc si
      inc di
      dec cx
      jnz @adjust
      sub si,768
      mov cx,768
      mov dx,$3DA
    @endRetrace:
      in al,dx
      test al,8
      jnz @endRetrace
    @startRetrace:
      in al,dx
      test al,8
      jz @startRetrace
      mov dl,$C8
      xor al,al
      out dx,al
      inc dl
    @component:
      lodsb
      out dx,al
      loop @component
      pop ds
    end
end;

{ 6:29E8. Starts a fade from Source to Target over Duration steps (AdvancePalette); with a negative duration it
  first waits for a retrace. }
procedure StartPaletteTransition(Target, Source: Pointer; Duration: Integer);
begin
  FadeTarget := Target;
  FadeSource := Source;
  FadeStep := 0;
  if Duration < 0 then
  begin
    WaitRetrace;
    RetraceCount := 0;
    FadeLength := -Duration
  end
  else
    FadeLength := Duration;
  Fading := True
end;

{ 6:2A33. One step of the fade: the blend goes into the 768 bytes after the target and, outside a retrace, to the
  DAC; the last step sends the target itself and copies it to CurrentPalette^. }
procedure AdvancePalette;
var
  Weight: Word;
begin
  if Fading then
  begin
    if FadeLength = FadeStep then
      asm
        push ds
        cld
        lds si,FadeTarget
        mov cx,768
        xor ax,ax
        mov dx,$3C8
        out dx,al
        inc dx
      @copy:
        lodsb
        out dx,al
        loop @copy
        pop ds
      end
    else
    begin
      Weight := (256 div FadeLength) * FadeStep;
      asm
        push ds
        cld
        les di,FadeSource
        lds si,FadeTarget
        push si
        mov cx,768
      @blend:
        mov al,[si]
        mov bl,es:[di]
        sub al,bl
        js @less
        xor ah,ah
        mul byte ptr Weight
        add ah,bl
        mov [si+768],ah
        inc si
        inc di
        loop @blend
        jmp @send
      @less:
        neg al
        xor ah,ah
        mul byte ptr Weight
        sub bl,ah
        mov [si+768],bl
        inc si
        inc di
        loop @blend
      @send:
        pop si
        add si,768
        mov dx,$3DA
      @finish:
        in al,dx
        test al,8
        jnz @finish
        mov cx,768
        mov dx,$3C8
        xor ax,ax
        out dx,al
        inc dl
      @emit:
        lodsb
        out dx,al
        loop @emit
        pop ds
      end
    end;
    Inc(FadeStep);
    if FadeStep > FadeLength then
    begin
      Fading := False;
      asm
        mov dx,ds
        les di,CurrentPalette
        lds si,FadeTarget
        mov cx,384
        rep movsw
        mov ds,dx
      end
    end
  end
end;

{ 6:2B11. AdvancePalette without the retrace wait: each blended component goes straight to the DAC, and the last
  step blends too. Only Weight's low byte is used, so a weight of 256 counts as 0. }
procedure AdvancePaletteDirect;
var
  Weight: Word;
begin
  if Fading then
  begin
    Weight := (256 div FadeLength) * FadeStep;
    asm
      push ds
      cld
      les di,FadeSource
      lds si,FadeTarget
      mov cx,768
      mov dx,$3C8
      xor ax,ax
      out dx,al
      inc dx
    @blend:
      mov al,[si]
      mov bl,es:[di]
      sub al,bl
      js @less
      xor ah,ah
      mul byte ptr Weight
      mov al,ah
      add al,bl
      mov [si+768],al
      out dx,al
      inc si
      inc di
      loop @blend
      jmp @done
    @less:
      neg al
      xor ah,ah
      mul byte ptr Weight
      sub bl,ah
      mov al,bl
      mov [si+768],al
      out dx,al
      inc si
      inc di
      loop @blend
    @done:
      pop ds
    end;
    Inc(FadeStep);
    if FadeStep > FadeLength then
    begin
      Fading := False;
      asm
        mov dx,ds
        les di,CurrentPalette
        lds si,FadeTarget
        mov cx,384
        rep movsw
        mov ds,dx
      end
    end
  end
end;

{ 6:2BB3. The 256 colours at Source to the DAC through the BIOS (int 10h, 1012h), and to CurrentPalette^. }
procedure SetBiosPalette(Source: Pointer);
begin
  asm
    mov al,$12
    mov ah,$10
    xor bx,bx
    mov cx,256
    les dx,Source
    int $10
    push ds
    les di,CurrentPalette
    lds si,Source
    mov cx,384
    cld
    rep movsw
    pop ds
  end
end;

{ 6:2BD7. For each colour of Palette, scaled by Scale / 256, the closest colour of Palette (the least sum of the
  red, green and blue differences, the first on ties) goes into Table. }
procedure MakeShadeTable(Palette, Table: Pointer; Scale: Word);
var
  Red, Green, Blue, Closest, Candidates, Entries: Word;
begin
  asm
    push ds
    les di,Table
    lds si,Palette
    mov Entries,256
    cld
  @entry:
    xor ah,ah
    mov al,[si]
    mul Scale
    shr ax,8
    mov Red,ax
    xor ah,ah
    mov al,[si+1]
    mul Scale
    shr ax,8
    mov Green,ax
    xor ah,ah
    mov al,[si+2]
    mul Scale
    shr ax,8
    mov Blue,ax
    push si
    push di
    lds si,Palette
    mov di,1000
    mov Candidates,256
  @compare:
    lodsb
    xor ah,ah
    sub ax,Red
    jns @redOK
    neg ax
  @redOK:
    mov cx,ax
    lodsb
    xor ah,ah
    sub ax,Green
    jns @greenOK
    neg ax
  @greenOK:
    add cx,ax
    lodsb
    xor ah,ah
    sub ax,Blue
    jns @blueOK
    neg ax
  @blueOK:
    add cx,ax
    cmp cx,di
    jge @next
    mov di,256
    sub di,Candidates
    mov Closest,di
    mov di,cx
  @next:
    dec Candidates
    jnz @compare
    pop di
    pop si
    mov ax,Closest
    mov es:[di],al
    inc di
    add si,3
    dec Entries
    jnz @entry
    pop ds
  end
end;

{ 6:2C6C. Each pixel of a rectangle (its edges included) of a 320-byte-wide buffer is passed through Table. }
procedure ShadeRect(BufferSeg, Left, Top, Right, Bottom: Word; Table: Pointer);
begin
  asm
    push ds
    les di,Table
    mov ds,BufferSeg
    mov si,Top
    mov ax,si
    shl ax,8
    shl si,6
    add si,ax
    add si,Left
    mov ax,Right
    sub ax,Left
    inc ax
    mov dx,Bottom
    sub dx,Top
    inc dx
    xor bh,bh
  @row:
    mov cx,ax
  @pixel:
    mov bl,[si]
    mov bl,es:[bx+di]
    mov [si],bl
    inc si
    dec cx
    jnz @pixel
    add si,320
    sub si,ax
    dec dx
    jnz @row
    pop ds
  end
end;

{ 6:2CB1. Installs both palette buffer pointers and clears the startup flags. }
begin
  CurrentPalette := @BlendPalette;
  Fading := False;
  SlowColors := False;
  AnimateColors := False;
  OtherPalette := @PaletteStorage
end.
