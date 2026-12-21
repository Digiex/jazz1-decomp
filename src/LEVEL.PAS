{ Level: Jazz Jackrabbit 1.3's level loop (JAZZ.EXE, 5:0002-8FDE): the water and the sprites drawn into a frame,
the level's map, bombs, pickups and touching objects, the player with shield and bird, spawning, the tally at a
level's end, the view's scroll and the cheat codes. Reconstructed from the executable's code. }
unit Level;
{$F+,G+,S-,R-,I-,V-}
{$C MOVEABLE PRELOAD PERMANENT}
interface

type
  TPlayerEvents = record               { PlayerSet (the player's events, by what he does) seen by field: the
                                          same 44 words as PlayerAnims; the rest are read through PlayerAnims }
    Anims0To5: array[0..5] of Word;
    ShotLeft, ShotRight, ShotDownLeft, ShotDownRight: Word;  { the events whose EFireX, EFireY place a shot }
    Anims10To29: array[10..29] of Word;
    Dying: Word;                        { the player's dying event }
    Anims31To43: array[31..43] of Word
  end;

const
  Hover: array[0..255] of ShortInt = (  { the stars' rise, by phase }
    15, 17, 18, 19, 21, 22, 22, 23, 23, 23, 22, 22, 21, 19, 18, 17,
    15, 13, 12, 11, 9, 8, 8, 7, 7, 7, 8, 8, 9, 11, 12, 13,
    15, 17, 18, 19, 21, 22, 22, 23, 23, 23, 22, 22, 21, 19, 18, 17,
    15, 13, 12, 11, 9, 8, 8, 7, 7, 7, 8, 8, 9, 11, 12, 13,
    15, 14, 12, 11, 9, 8, 6, 5, 4, 3, 2, 1, 1, 1, 2, 3, 4, 5, 6, 8, 9, 11, 12, 14, 15, 16, 17, 17, 17, 17, 17, 16,
    15, 14, 12, 11, 9, 8, 6, 5, 4, 3, 2, 1, 1, 1, 2, 3, 4, 5, 6, 8, 9, 11, 12, 14, 15, 16, 17, 17, 17, 17, 17, 16,
    15, 15, 16, 16, 17, 19, 20, 21, 23, 25, 26, 27, 29, 30, 30, 31,
    31, 31, 30, 30, 29, 27, 26, 25, 23, 21, 20, 19, 17, 16, 16, 15,
    15, 15, 16, 16, 17, 19, 20, 21, 23, 25, 26, 27, 29, 30, 30, 31,
    31, 31, 30, 30, 29, 27, 26, 25, 23, 21, 20, 19, 17, 16, 16, 15,
    15, 16, 17, 17, 17, 17, 17, 16, 15, 14, 12, 11, 9, 8, 6, 5, 4, 3, 2, 1, 1, 1, 2, 3, 4, 5, 6, 8, 9, 11, 12, 14,
    15, 16, 17, 17, 17, 17, 17, 16, 15, 14, 12, 11, 9, 8, 6, 5, 4, 3, 2, 1, 1, 1, 2, 3, 4, 5, 6, 8, 9, 11, 12, 14);
  Wobble: array[0..255] of ShortInt = (  { a bob of 0 to 7: the flying player's and the bird's, the stars' sway }
    7, 7, 7, 7, 7, 7, 7, 6, 6, 6, 6, 5, 5, 5, 4, 4, 3, 3, 3, 2, 2, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 3, 4, 4, 5, 5, 5, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7,
    7, 7, 7, 7, 7, 7, 7, 6, 6, 6, 6, 5, 5, 5, 4, 4, 3, 3, 3, 2, 2, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 3, 4, 4, 5, 5, 5, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7,
    7, 7, 7, 7, 7, 7, 7, 6, 6, 6, 6, 5, 5, 5, 4, 4, 3, 3, 3, 2, 2, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 3, 4, 4, 5, 5, 5, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7,
    7, 7, 7, 7, 7, 7, 7, 6, 6, 6, 6, 5, 5, 5, 4, 4, 3, 3, 3, 2, 2, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3, 3, 4, 4, 5, 5, 5, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7);
  Twinkle: array[0..255] of Byte = (  { the stars' frame, by phase }
    3, 3, 3, 2, 2, 1, 0, 3, 2, 1, 0, 3, 1, 0, 2, 1, 3, 1, 0, 2, 1, 3, 2, 1, 0, 3, 2, 1, 0, 0, 3, 3,
    3, 3, 3, 0, 0, 1, 2, 3, 0, 1, 2, 3, 1, 2, 0, 1, 3, 1, 2, 0, 1, 3, 0, 1, 2, 3, 0, 1, 2, 2, 3, 3,
    3, 3, 3, 2, 2, 1, 0, 3, 2, 1, 0, 3, 1, 0, 2, 1, 3, 1, 0, 2, 1, 3, 2, 1, 0, 3, 2, 1, 0, 0, 3, 3,
    3, 3, 3, 0, 0, 1, 2, 3, 0, 1, 2, 3, 1, 2, 0, 1, 3, 1, 2, 0, 1, 3, 0, 1, 2, 3, 0, 1, 2, 2, 3, 3,
    3, 3, 3, 2, 2, 1, 0, 3, 2, 1, 0, 3, 1, 0, 2, 1, 3, 1, 0, 2, 1, 3, 2, 1, 0, 3, 2, 1, 0, 0, 3, 3,
    3, 3, 3, 0, 0, 1, 2, 3, 0, 1, 2, 3, 1, 2, 0, 1, 3, 1, 2, 0, 1, 3, 0, 1, 2, 3, 0, 1, 2, 2, 3, 3,
    3, 3, 3, 2, 2, 1, 0, 3, 2, 1, 0, 3, 1, 0, 2, 1, 3, 1, 0, 2, 1, 3, 2, 1, 0, 3, 2, 1, 0, 0, 3, 3,
    3, 3, 3, 0, 0, 1, 2, 3, 0, 1, 2, 3, 1, 2, 0, 1, 3, 1, 2, 0, 1, 3, 0, 1, 2, 3, 0, 1, 2, 2, 3, 3);
  Circle: array[0..127] of ShortInt = (  { a circle of radius 16 in 128 steps: the cosine; +$20, minus the sine }
    16, 16, 16, 16, 16, 16, 15, 15, 15, 14, 14, 14, 13, 13, 12, 12, 11, 11, 10, 10, 9, 8, 8, 7, 6, 5, 5, 4, 3, 2, 2, 1,
    0, -1, -2, -2, -3, -4, -5, -5, -6, -7, -8, -8, -9, -10, -10, -11,
    -11, -12, -12, -13, -13, -14, -14, -14, -15, -15, -15, -16, -16, -16, -16, -16,
    -16, -16, -16, -16, -16, -16, -15, -15, -15, -14, -14, -14, -13, -13, -12, -12,
    -11, -11, -10, -10, -9, -8, -8, -7, -6, -5, -5, -4, -3, -2, -2, -1,
    0, 1, 2, 2, 3, 4, 5, 5, 6, 7, 8, 8, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14, 14, 15, 15, 15, 16, 16, 16, 16, 16);
  LeftMasks: array[0..3] of Byte = ($0F, $0E, $0C, $08);  { the boss's bar's planes, by ViewPixelX and 3: left }
  RightMasks: array[0..3] of Byte = (0, 1, 3, 7);           { and right }
  { frames each of the player's animation frames shows, by his speed }
  Speeds: array[0..16] of Word = (5, 5, 5, 4, 4, 4, 3, 3, 3, 2, 2, 2, 2, 1, 1, 1, 1);
  CheatCodes: array[0..15] of String[7] = (  { as scan codes: GUNHED, BOUF, SABLE, CSTRIKE, DARCY, DOOM,
    KEN, HOOKER, MARK, BAD, LAMER, HOCUS, CHECK, ARJAN, GREETZ, TIM }
    #$22#$16#$31#$23#$12#$20, #$30#$18#$16#$21, #$1F#$1E#$30#$26#$12, #$2E#$1F#$14#$13#$17#$25#$12,
    #$20#$1E#$13#$2E#$15, #$20#$18#$18#$32, #$25#$12#$31, #$23#$18#$18#$25#$12#$13,
    #$32#$1E#$13#$25, #$30#$1E#$20, #$26#$1E#$32#$12#$13, #$23#$18#$2E#$16#$1F,
    #$2E#$23#$12#$2E#$25, #$1E#$13#$24#$1E#$31, #$22#$13#$12#$12#$14#$2C, #$14#$17#$32);

var
  Stars: array[0..255] of record      { the trail while the player can't be hurt }
    Phase, Life: Byte;
    StarX, StarY: Word
  end;
  StarSlot: Byte;                       { the slot in Stars the next trail star goes to }
  ScrollXs: array[0..1] of Integer;     { the view's moves across, two frames, as ScrollYs; written, never read }
  ScrollYs: array[0..1] of Integer;     { the view's moves down, two frames: they smooth the next }
  ScrollSlot: Integer;                  { the slot in ScrollXs and ScrollYs this frame's move goes to }
  ViewMoveX: Integer;                   { how far the view is to move across }
  ViewMoveY: Integer;                   { how far the view is to move down }
  Unread3616: array[1..2] of Byte;      { never used; kept for the exe's layout }
  IsHeadClear: Boolean;                 { nothing over the player's head (or in a pulling tile): may rise }
  IsInAir: Boolean;                     { nothing under either foot, not on a platform or a chain }
  IsHighInAir: Boolean;                 { nothing under either foot for 9 pixels down }
var
  Unread361C: array[1..2] of Byte;      { never used; kept for the exe's layout }
  IsOffGround: Boolean;                 { nothing under either foot for 3 pixels down: no jump }
var
  IsLeftFootFree: Boolean;              { nothing under the left foot (the teeter at an edge) }
  IsRightFootFree: Boolean;             { nothing under the right foot (the teeter at an edge) }
  IsWarpPending: Boolean;               { a warp waits for the flash to end, to WarpX, WarpY }
var
  Unread3624: array[1..2] of Byte;      { never used; kept for the exe's layout }
  WarpX: Integer;                       { where a warp puts the player across, in pixels }
  WarpY: Integer;                       { where a warp puts the player down, in pixels }
  LookOffset: Integer;                  { how far the view is moved by looking up (+) or down (-) }
  MessageY: Integer;                    { the top line's height: $53 middle, $A top, -$14 gone }
  MessageHold: Integer;                 { frames before the message slides away; $FF stays }
  DyingFrame: Integer;                  { the frame of the dying animation shown }
  SpawnedColumn: Integer;               { the view's tile column whose objects were brought out last }
  SpawnedRow: Integer;                  { the view's tile row whose objects were brought out last }
  ViewColumn: Integer;                  { the view's left tile column }
  ViewRow: Integer;                     { the view's top tile row }
  FlashFrames: Integer;                 { frames left of a flash; at 0 the palette comes back (and a warp) }
  WaterTarget: Integer;                 { the height the water level moves to, two pixels a frame }
  IdleAnim: Integer;                    { the player's animation while idle ($14) }
  SparksAtPlayer: Byte;                 { SparkCount when the player is drawn; written, never read }
var
  IsInPullTile: Boolean;                { the player is in a tile that pulls ($7A): walls let through }
  IsButtonJump: Boolean;                { the jump came from the joystick button, not the key }
  Unread3644: Boolean;                  { cleared at each scroll; written, never read }
  IsIdling: Boolean;                    { the idle animation plays this frame }
  JumpFrame: Word;                      { FrameCount when the last jump began }
  Unread3648: array[1..2] of Byte;      { never used; kept for the exe's layout }
  GuardAngle: Integer;                  { the guards' angle round the player, into Circle }
  HasFired: Boolean;                    { the player fired this frame }
  IsSwimJump: Boolean;                  { a jump made deep under water this frame }
  Unread364E: Boolean;                  { cleared when the unit starts; written, never read }
var
  Unread3650: Boolean;                  { set each frame before the player moves across; written, never read }
var
  IsFireHeld: Boolean;                  { fire is held since the last shot (no repeat until let go) }
  PauseRequest: Integer;                { 1 when the pause key was pressed this frame }
  LookTime: Integer;                    { frames up (-) or down (+) held while still, to look }
  PageWrap: Byte;                       { the pages' origin wrapped: 1 below, 2 above }
  JumpAtStart: Integer;                 { the jump strength (JumpPower) the level began with }
  HasTopLine: Boolean;                  { a line of text (message, DEMO, PAUSE) was drawn this frame }
  PushTime: Word;                       { frames spent walking into a wall }
  MoveDir: ShortInt;                    { the way the player moved: -1, 0 or 1; written, never read }
  Message: String[20];                  { the top line: the time, TIME UP, GET READY or a cheat's word }
  Surface: Integer;                     { the water's line as last marked on the pages }
  Trail: array[0..7] of record TX, TY: Integer end; { the player's last places }
  TrailSlot: Integer;                   { the slot in Trail the player's place goes to this frame }

procedure LevelLoop;

implementation

uses JazzTile, Crt, SndCalls, JazzData, JazzSfx, JazzVga, JazzPlay, Joystick, Keyboard, Sprites, Actors, Cutscene,
  SaveLoad, Game;

var
  Masks: array[0..255] of Pointer absolute SpriteMasks;
  Events: ^TEventList absolute EventData;
  PlayerEvents: TPlayerEvents absolute PlayerSet;
  PlayerAnims: array[0..43] of Word absolute PlayerSet;  { the player's sprites, by what he does }
  Templ: array[0..$7E] of TTemplate absolute Templates;

{ 5:0002. Takes the water's mark (bit 7) off a line of the three pages, from Ofs. }
procedure DrainLine(Ofs: Word); near; assembler;
asm
  mov dx,$3CE
  mov ax,$803
  out dx,ax
  mov ax,SegA000
  mov es,ax
  mov di,word ptr Ofs
  mov al,$7F
  mov cx,$51
@byteLoop:
  mov dl,byte ptr es:[di]
  mov byte ptr es:[di],al
  mov dl,byte ptr es:[di+$3ABC]
  mov byte ptr es:[di+$3ABC],al
  cmp di,$4590
  jg @wrapPage
  mov dl,byte ptr es:[di+$7578]
  mov byte ptr es:[di+$7578],al
  jmp @nextByte
@wrapPage:
  mov dl,byte ptr es:[di-$3ABC]
  mov byte ptr es:[di-$3ABC],al
@nextByte:
  inc di
  dec cx
  jne @byteLoop
end;

{ 5:004D. Puts the water's mark on a line of the three pages, from Ofs. }
procedure FloodLine(Ofs: Word); near; assembler;
asm
  mov dx,$3CE
  mov ax,$1003
  out dx,ax
  mov ax,SegA000
  mov es,ax
  mov di,word ptr Ofs
  mov al,$80
  mov cx,$51
@byteLoop:
  mov dl,byte ptr es:[di]
  mov byte ptr es:[di],al
  mov dl,byte ptr es:[di+$3ABC]
  mov byte ptr es:[di+$3ABC],al
  cmp di,$4590
  jg @wrapPage
  mov dl,byte ptr es:[di+$7578]
  mov byte ptr es:[di+$7578],al
  jmp @nextByte
@wrapPage:
  mov dl,byte ptr es:[di-$3ABC]
  mov byte ptr es:[di-$3ABC],al
@nextByte:
  inc di
  dec cx
  jne @byteLoop
end;

{ 5:0098. Reads and writes a box of Width fours (0: 40) by Height lines from Ofs, Color through the latches (the
  caller sets how they combine). }
procedure LatchBox(Ofs, Width, Height: Word; Color: Byte); near; assembler;
asm
  mov es,SegA000
  mov di,Ofs
  mov al,Color
  mov cx,Height
  mov bx,Width
  mov si,$54
  sub si,bx
  shl bx,1
@Row:
  jmp word ptr cs:@Table[bx]
@Table:
  dw @40, @1, @2, @3, @4, @5, @6, @7, @8, @9, @10, @11, @12, @13, @14, @15, @16, @17, @18, @19, @20
  dw @21, @22, @23, @24, @25, @26, @27, @28, @29, @30, @31, @32, @33, @34, @35, @36, @37, @38, @39, @40
@40: mov ah,es:[di]; stosb
@39: mov ah,es:[di]; stosb
@38: mov ah,es:[di]; stosb
@37: mov ah,es:[di]; stosb
@36: mov ah,es:[di]; stosb
@35: mov ah,es:[di]; stosb
@34: mov ah,es:[di]; stosb
@33: mov ah,es:[di]; stosb
@32: mov ah,es:[di]; stosb
@31: mov ah,es:[di]; stosb
@30: mov ah,es:[di]; stosb
@29: mov ah,es:[di]; stosb
@28: mov ah,es:[di]; stosb
@27: mov ah,es:[di]; stosb
@26: mov ah,es:[di]; stosb
@25: mov ah,es:[di]; stosb
@24: mov ah,es:[di]; stosb
@23: mov ah,es:[di]; stosb
@22: mov ah,es:[di]; stosb
@21: mov ah,es:[di]; stosb
@20: mov ah,es:[di]; stosb
@19: mov ah,es:[di]; stosb
@18: mov ah,es:[di]; stosb
@17: mov ah,es:[di]; stosb
@16: mov ah,es:[di]; stosb
@15: mov ah,es:[di]; stosb
@14: mov ah,es:[di]; stosb
@13: mov ah,es:[di]; stosb
@12: mov ah,es:[di]; stosb
@11: mov ah,es:[di]; stosb
@10: mov ah,es:[di]; stosb
@9: mov ah,es:[di]; stosb
@8: mov ah,es:[di]; stosb
@7: mov ah,es:[di]; stosb
@6: mov ah,es:[di]; stosb
@5: mov ah,es:[di]; stosb
@4: mov ah,es:[di]; stosb
@3: mov ah,es:[di]; stosb
@2: mov ah,es:[di]; stosb
@1: mov ah,es:[di]; stosb
  add di,si
  dec cx
  jne @Row
end;

{ 5:01B5. Puts the water's mark back on the part under water of the box sprite N covered. }
procedure WetBox(N: Integer); near;
var
  Index, Ofs, Unused, Y, W, H: Integer;
begin
  Index := Byte(OddFrame) shl 7 + N;
  with Saved[Index] do
  begin
    if (Ofs1 = 0) or (Wd <= 0) then
      Exit;
    Y := SY;
    W := Wd;
    H := Ht;
    Ofs := Ofs2 - RowTable[Y - ViewY];
    if (ViewY + $A7 < Y) or (Y + H < WaterLevel) then
      Exit;
    if (Y < WaterLevel) and (Y + H >= WaterLevel) then
    begin
      H := Y + H - WaterLevel - 1;
      Y := WaterLevel + 1
    end;
    if H <= 0 then
      Exit;
    Inc(Ofs, RowTable[Y - ViewY]);
    LatchBox(Ofs, W + 1, H + 3, $80)
  end
end;

{ 5:0292. The water's surface: moves it with the wave, marks or unmarks the lines it passed, and the sprites' boxes
  under it. }
procedure DrawWater; near;
var
  Wave, I, Unused1, Unused2, Unused3: Integer;
begin
  EnableAllPlanes;
  Wave := SineScale($F, FrameCount shl 3) + $10;
  WaterLevel := WaterBase + Wave;
  if WaterLevel < Surface then
    repeat
      if (ViewY <= Surface) and (ViewY + $A7 >= Surface) then
        FloodLine(RowTable[Surface - ViewY] + DrawOffset);
      Dec(Surface)
    until WaterLevel >= Surface
  else if WaterLevel > Surface then
    repeat
      Inc(Surface);
      if (ViewY < Surface) and (ViewY + $A7 >= Surface) then
        DrainLine(RowTable[Surface - 1 - ViewY] + DrawOffset)
    until WaterLevel <= Surface;
  Surface := WaterLevel;
  if ViewY + $A7 > WaterLevel then
  begin
    SetDataRotate($10);
    for I := 0 to SparkCount do
      WetBox(I)
  end;
  SetDataRotate(0)
end;

{ 5:0384. Puts back what sprite N covered in Frame (OddFrame's), from the third page. }
procedure RestoreBox(Frame, N: Integer); near;
var
  Y, D, Size, Src, Dst, Index, W, H: Integer;
begin
  Index := Frame shl 7 + N;
  with Saved[Index] do
  begin
    Src := Ofs1;
    if Src = 0 then
      Exit;
    W := Wd;
    H := Ht;
    Dst := Ofs2;
    Y := SY;
    if Y < ViewY then
    begin
      D := ViewY - Y;
      asm
        mov cx,D
        mov bx,cx
        add bx,bx
        sub H,cx
        mov ax,word ptr RowTable[bx]
        add Dst,ax
        add Src,ax
      end;
      Y := ViewY
    end
    else if ViewY + $A7 < Y then
    begin
      Ofs1 := 0;
      Exit
    end
    else if Y + H > ViewY + $A7 then
      H := ViewY + $A7 - Y;
    if (H <= 0) or (W <= 0) then
    begin
      Ofs1 := 0;
      Exit
    end;
    Size := RowTable[H];
    asm
      push ds
      mov si,word ptr Src
      add si,$7578
      mov di,word ptr Dst
      mov bl,byte ptr H
      xor ch,ch
      mov bh,byte ptr W
      mov dx,$54
      sub dl,bh
      mov ax,SegA000
      mov es,ax
      mov ds,ax
      mov cl,bh
      cmp si,$BB08
      ja @wrapSrc
      mov ax,si
      add ax,word ptr Size
      cmp ax,$BB08
      jbe @fastRow
@slowRow:
      mov cl,bh
@slowByte:
      cmp si,$BB08
      ja @wrapSrc
      movsb
      dec cx
      jne @slowByte
      add di,dx
      add si,dx
      dec bl
      jne @slowRow
      jmp @restored
@wrapSrc:
      sub si,$B034
      jmp @fastCopy
@fastRow:
      mov cl,bh
@fastCopy:
      rep movsb
      add di,dx
      add si,dx
      dec bl
      jne @fastRow
@restored:
      pop ds
    end
  end
end;

{ 5:04BC. Notes what sprite N (in Sparks) will cover in this frame, clipped to the view; nothing if it is off it. }
procedure SaveBox(N: Integer); near;
var
  Unused1, Unused2, W, H, Index, X, Y: Integer;
begin
  Index := Byte(OddFrame) shl 7 + N;
  with Sparks[N] do
  begin
    X := SX - ViewX;
    Y := SY - ViewY;
    if SMode >= $FD then
    begin
      if SMode = $FF then
      begin
        W := 8;
        H := $20
      end
      else
      begin
        Saved[Index].Ofs1 := 0;
        Exit
      end
    end
    else
    begin
      W := Widths[SKind];
      H := Heights[SKind];
      if SMode > 0 then
        case Byte(SpriteKinds[SKind]) of
          1, 3: Inc(W)
        end
    end
  end;
  if (Y >= $A7) or (X > ClipRight) or (X + W < 0) or (Y + H <= 0) then
  begin
    Saved[Index].Ofs1 := 0;
    Exit
  end;
  if X < 0 then
  begin
    Inc(W, X);
    X := 0
  end;
  if Y < 0 then
  begin
    Inc(H, Y);
    Y := 0
  end;
  if X + W > ClipRight then
    W := ClipEnd + 1 - X;
  if Y + H >= $A7 then
    H := $A7 - Y;
  with Saved[Index] do
  begin
    if (W <= 0) or (H <= 0) then
    begin
      Ofs1 := 0;
      Exit
    end;
    Ofs2 := PageStart + X + RowTable[Y];
    Ofs1 := DrawOffset + X + RowTable[Y];
    Wd := W;
    Ht := H;
    SY := Y + ViewY;
    SX := X + ViewX
  end
end;

{ 5:0693. Notes the box of the boss's energy bar, as box N, as covered in this frame. }
procedure SaveBar(N: Integer); near;
var
  Unused1, Unused2, Unused3, Unused4, Index, X, Y: Integer;
begin
  Index := Byte(OddFrame) shl 7 + N;
  Y := $8C - BossEnergy;
  X := $46;
  with Saved[Index] do
  begin
    Ofs2 := PageStart + X + RowTable[Y];
    Ofs1 := DrawOffset + X + RowTable[Y];
    if ViewPixelX and 3 = 0 then
      Wd := 3
    else
      Wd := 4;
    Ht := BossEnergy;
    SY := Y + ViewY;
    SX := X + ViewX
  end
end;

{ 5:075F. Draws the bar in the box SaveBar noted (the last one): colour $20, colour 0 while the boss has just
  been hit. }
procedure DrawBar; near;
var
  Fill, Index, Ofs: Word;
begin
  Index := Byte(OddFrame) shl 7 + SparkCount;
  Ofs := Saved[Index].Ofs2;
  if HitTimers[BossIndex] > 1 then
    Fill := 0
  else
    Fill := $2020;
  asm
    push ds
    push ds
    mov ds,SegA000
    pop es
    mov di,word ptr Ofs
    mov si,di
    mov cx,word ptr es:BossEnergy
    cld
    mov bx,word ptr es:ViewPixelX
    and bx,3
    mov dx,$3C4
    mov al,2
    mov ah,byte ptr es:LeftMasks[bx]
    out dx,ax
    inc dx
    mov ax,word ptr Fill
@leftCol:
    mov byte ptr [di],al
    add di,$54
    dec cx
    jne @leftCol
    mov al,$F
    out dx,al
    inc si
    mov di,si
    mov cx,word ptr es:BossEnergy
    mov ax,word ptr Fill
@midCols:
    mov word ptr [di],ax
    add di,$54
    dec cx
    jne @midCols
    mov al,byte ptr es:RightMasks[bx]
    and al,al
    je @barDone
    out dx,al
    add si,2
    mov di,si
    mov cx,word ptr es:BossEnergy
    xor ax,ax
    mov ax,word ptr Fill
@rightCol:
    mov byte ptr [di],al
    add di,$54
    dec cx
    jne @rightCol
    mov dx,$3C4
    mov ax,$F02
    out dx,ax
@barDone:
    pop ds
  end
end;

{ 5:0807. The planes' masks, read by the drawing below; plane 0's is $0F, all four, so the later planes overwrite
  it. }
procedure PlaneMasks; near; assembler;
asm
  db $0F, $02, $04, $08
end;

{ 5:080C. One bit for each plane, read by FrontMark. }
procedure PlaneBits; near; assembler;
asm
  db $01, $02, $04, $08
end;

{ 5:0811. Fills the 8 by 16 box of Sparks[N] from the screen above it, upside down (its line k from 3k lines
  higher), each pixel's low four bits kept and $20 ($FA) or $30 ($F9) added: a recoloured mirror image of what is
  above. Its SKind is not drawn, and nothing is noted to put back. }
procedure ReflectBox(N: Integer); near;
var
  F, Ofs, Unused1, Skip, W: Word;
  H: Byte;
  X, Y, Color, Plane, Unused2, Line: Integer;
begin
  with Sparks[N] do
  begin
    X := SX - ViewX;
    Y := SY - ViewY;
    F := SKind;
    if SMode = $FA then
      Color := $2020
    else
      Color := $3030
  end;
  Saved[Byte(OddFrame) shl 7 + N].Ofs1 := 0;
  Ofs := PageStart + X + Y * $54;
  if (Y >= $A7) or (X > ClipRight) or (X + 8 <= 0) or (Y + $10 <= 0) then
    Exit;
  Unused1 := 0;                         { read by nothing: as in the exe }
  W := 8;
  H := $10;
  if Y < 0 then
  begin
    Inc(H, Y);
    Ofs := PageStart + X
  end;
  if H + Y >= $A7 then
    H := $A7 - Y;
  if X < 0 then
  begin
    Inc(W, X);
    Inc(Ofs, -X)
  end;
  if ClipRight < X + W then
    W := ClipEnd - X;
  Skip := $54 - W;
  asm
    mov dx,$3CE
    mov ax,$4005
    out dx,ax
  end;
  for Plane := 0 to 3 do
  begin
    Line := 0;
    asm
      mov si,word ptr Skip
      mov dx,$3C4
      mov bx,word ptr Plane
      mov ah,byte ptr cs:[bx+offset PlaneMasks]
      mov al,2
      out dx,ax
      mov dx,$3CE
      mov ah,bl
      mov al,4
      out dx,ax
      mov es,SegA000
      mov di,word ptr Ofs
      mov dx,word ptr Color
      mov ah,cl
      mov ch,byte ptr H
@nextRow:
      mov cl,byte ptr W
      mov bx,word ptr Line
      add bx,bx
      mov bx,word ptr RowTable[bx]
      neg bx
      add word ptr Line,4
@nextPair:
      cmp cl,1
      je @lastPixel
      mov ax,word ptr es:[bx + di]
      and ax,$F0F
      add ax,dx
      mov word ptr es:[di],ax
      add di,2
      sub cl,2
      jne @nextPair
      add di,si
      dec ch
      jne @nextRow
      jmp @boxDone
@lastPixel:
      mov al,byte ptr es:[bx + di]
      and al,$F
      add al,dl
      mov byte ptr es:[di],al
      inc di
      add di,si
      dec ch
      jne @nextRow
@boxDone:
    end
  end;
  asm
    mov dx,$3CE
    mov ax,$4105
    out dx,ax
  end
end;

{ 5:09D5. Draws 8 by 28 of tile F (Sparks[N]'s SKind) where the screen is at least $7F (behind the water's mark),
  $7F in it being see-through; not clipped. }
procedure DrawWet(N: Integer); near;
var
  F, Ofs, Src, Unused1, X, Y, Plane, Unused2: Integer;
begin
  with Sparks[N] do
  begin
    X := SX - ViewX;
    Y := SY - ViewY;
    F := SKind
  end;
  Ofs := PageStart + X + RowTable[Y];
  asm
    mov dx,$3CE
    mov ax,$4005
    out dx,ax
    xor ax,ax
    mov word ptr Plane,ax
    push ds
    mov es,SegA000
    mov bx,word ptr F
    shl bx,2
    add bx,offset TilePtrs
    mov dx,word ptr [bx+2]
    mov bx,word ptr [bx]
    mov word ptr Src,bx
    mov ds,dx
@nextPlane:
    mov di,word ptr Ofs
    mov bx,word ptr Src
    mov dx,$3C5
    mov al,1
    mov cx,word ptr Plane
    shl al,cl
    out dx,al
    mov dx,$3CE
    mov ah,byte ptr Plane
    mov al,4
    out dx,ax
    mov cl,$1C
    mov ah,$7F
@nextRow:
    cmp byte ptr es:[di],ah
    jb @pixel2
    mov al,byte ptr [bx]
    cmp al,ah
    je @pixel2
    mov byte ptr es:[di],al
@pixel2:
    inc di
    cmp byte ptr es:[di],ah
    jb @pixel3
    mov al,byte ptr [bx+4]
    cmp al,ah
    je @pixel3
    mov byte ptr es:[di],al
@pixel3:
    inc di
    cmp byte ptr es:[di],ah
    jb @pixel4
    mov al,byte ptr [bx+8]
    cmp al,ah
    je @pixel4
    mov byte ptr es:[di],al
@pixel4:
    inc di
    cmp byte ptr es:[di],ah
    jb @pixel5
    mov al,byte ptr [bx+$C]
    cmp al,ah
    je @pixel5
    mov byte ptr es:[di],al
@pixel5:
    inc di
    cmp byte ptr es:[di],ah
    jb @pixel6
    mov al,byte ptr [bx+$10]
    cmp al,ah
    je @pixel6
    mov byte ptr es:[di],al
@pixel6:
    inc di
    cmp byte ptr es:[di],ah
    jb @pixel7
    mov al,byte ptr [bx+$14]
    cmp al,ah
    je @pixel7
    mov byte ptr es:[di],al
@pixel7:
    inc di
    cmp byte ptr es:[di],ah
    jb @pixel8
    mov al,byte ptr [bx+$18]
    cmp al,ah
    je @pixel8
    mov byte ptr es:[di],al
@pixel8:
    inc di
    cmp byte ptr es:[di],ah
    jb @rowDone
    mov al,byte ptr [bx+$1C]
    cmp al,ah
    je @rowDone
    mov byte ptr es:[di],al
@rowDone:
    add bx,$20
    add di,$4D
    dec cl
    je @planeDone
    jmp @nextRow
@planeDone:
    inc word ptr Src
    inc word ptr Plane
    cmp word ptr Plane,4
    jge @planesDone
    jmp @nextPlane
@planesDone:
    pop ds
    mov dx,$3CE
    mov ax,$4105
    out dx,ax
  end
end;

{ 5:0B1B. The same for the 8 by 32 tile F, clipped to the view. }
procedure DrawWetClipped(N: Integer); near;
var
  F, Ofs, Src, Skip: Integer;
  W, H: Word;
  X, Y, Plane, SrcSkip, Rows: Integer;
begin
  with Sparks[N] do
  begin
    X := SX - ViewX;
    Y := SY - ViewY;
    F := SKind
  end;
  if (Y >= $A7) or (X > ClipRight) or (X + 8 <= 0) or (Y + $20 <= 0) then
    Exit;
  Ofs := PageStart + X + Y * $54;
  Src := 0;
  W := 8;
  H := $20;
  if Y < 0 then
  begin
    Inc(Src, Abs(-Y shl 5));
    Inc(H, Y);
    Ofs := PageStart + X
  end;
  if Y + H >= $A7 then
    H := $A7 - Y;
  if X < 0 then
  begin
    Inc(Src, -X shl 2);
    Inc(W, X);
    Inc(Ofs, -X)
  end;
  if ClipRight < X + W then
    W := ClipEnd - X;
  Skip := $54 - W;
  SrcSkip := (8 - W) shl 2;
  asm
    mov dx,$3CE
    mov ax,$4005
    out dx,ax
  end;
  for Plane := 0 to 3 do
  begin
    asm
      mov dx,$3C5
      mov al,1
      mov cx,word ptr Plane
      shl al,cl
      out dx,al
      mov dx,$3CE
      mov ax,word ptr Plane
      mov ah,al
      mov al,4
      out dx,ax
      push ds
      mov es,SegA000
      mov di,word ptr Ofs
      mov cx,word ptr W
      mov ch,cl
      mov ax,word ptr H
      mov word ptr Rows,ax
      mov si,word ptr SrcSkip
      mov bx,word ptr F
      shl bx,2
      add bx,offset TilePtrs
      mov dx,word ptr [bx+2]
      mov bx,word ptr [bx]
      mov ds,dx
      add bx,word ptr Src
@nextRow:
      mov cl,ch
@nextPixel:
      cmp byte ptr es:[di],$7F
      jb @skipPixel
      mov al,byte ptr [bx]
      cmp al,$7F
      je @skipPixel
      mov byte ptr es:[di],al
@skipPixel:
      inc di
      add bx,4
      dec cl
      jne @nextPixel
      add bx,si
      add di,word ptr Skip
      dec word ptr Rows
      jne @nextRow
      pop ds
    end;
    Inc(Src)
  end;
  asm
    mov dx,$3CE
    mov ax,$4105
    out dx,ax
  end
end;

{ 5:0CE7. Draws the 8 by 32 sprite F of Sparks[N], clipped, $7F in it being see-through. }
procedure DrawClipped(N: Integer); near;
var
  F, Ofs, Src, Skip: Integer;
  W: Word;
  H: Byte;
  X, Y, Plane, SrcSkip: Integer;
begin
  with Sparks[N] do
  begin
    X := SX - ViewX;
    Y := SY - ViewY;
    F := SKind
  end;
  Ofs := PageStart + X + Y * $54;
  if (Y >= $A7) or (X > ClipRight) or (X + 8 <= 0) or (Y + $20 <= 0) then
    Exit;
  Src := 0;
  W := 8;
  H := $20;
  if Y < 0 then
  begin
    Inc(Src, Abs(-Y) shl 5);
    Inc(H, Y);
    Ofs := PageStart + X
  end
  else if H + Y >= $A7 then
    H := $A7 - Y;
  if X < 0 then
  begin
    Inc(Src, -X shl 2);
    Inc(W, X);
    Inc(Ofs, -X)
  end
  else if ClipRight < X + W then
    W := ClipEnd - X;
  Skip := $54 - W;
  SrcSkip := (8 - W) shl 2;
  asm
    mov dx,$3CE
    mov ax,$4005
    out dx,ax
  end;
  for Plane := 0 to 3 do
  begin
    asm
      mov dx,$3C5
      mov al,1
      mov cx,word ptr Plane
      shl al,cl
      out dx,al
      push ds
      mov es,SegA000
      mov di,word ptr Ofs
      mov cx,word ptr W
      mov ah,cl
      mov ch,byte ptr H
      mov si,word ptr SrcSkip
      mov bx,word ptr F
      shl bx,2
      add bx,offset TilePtrs
      mov dx,word ptr [bx+2]
      mov bx,word ptr [bx]
      mov ds,dx
      add bx,word ptr Src
@nextRow:
      mov cl,ah
@nextPixel:
      mov al,byte ptr [bx]
      cmp al,$7F
      je @skipPixel
      mov byte ptr es:[di],al
@skipPixel:
      inc di
      add bx,4
      dec cl
      jne @nextPixel
      add bx,si
      add di,word ptr Skip
      dec ch
      jne @nextRow
      pop ds
    end;
    Inc(Src)
  end;
  asm
    mov dx,$3CE
    mov ax,$4105
    out dx,ax
  end
end;

{ 5:0E91. Draws the 8 by 32 sprite F of Sparks[N], clipped, $FF in it being see-through. }
procedure DrawSprite(N: Integer); near;
var
  F, Ofs, Src, Skip: Integer;
  W: Word;
  H: Byte;
  X, Y, Plane, SrcSkip: Integer;
begin
  with Sparks[N] do
  begin
    X := SX - ViewX;
    Y := SY - ViewY;
    F := SKind
  end;
  Ofs := PageStart + X + Y * $54;
  if (Y >= $A7) or (X > ClipRight) or (X + 8 <= 0) or (Y + $20 <= 0) then
    Exit;
  Src := 0;
  W := 8;
  H := $20;
  if Y < 0 then
  begin
    Inc(Src, Abs(-Y) shl 5);
    Inc(H, Y);
    Ofs := PageStart + X
  end;
  if H + Y >= $A7 then
    H := $A7 - Y;
  if X < 0 then
  begin
    Inc(Src, -X shl 2);
    Inc(W, X);
    Inc(Ofs, -X)
  end;
  if ClipRight < X + W then
    W := ClipEnd - X;
  Skip := $54 - W;
  SrcSkip := (8 - W) shl 2;
  asm
    mov dx,$3CE
    mov ax,$4005
    out dx,ax
  end;
  for Plane := 0 to 3 do
  begin
    asm
      mov dx,$3C5
      mov bx,word ptr Plane
      mov al,byte ptr cs:[bx+offset PlaneMasks]
      out dx,al
      push ds
      mov es,SegA000
      mov di,word ptr Ofs
      mov cx,word ptr W
      mov ah,cl
      mov ch,byte ptr H
      mov si,word ptr SrcSkip
      mov bx,word ptr F
      shl bx,2
      add bx,offset TilePtrs
      mov dx,word ptr [bx+2]
      mov bx,word ptr [bx]
      mov ds,dx
      add bx,word ptr Src
@nextRow:
      mov cl,ah
@nextPixel:
      mov al,byte ptr [bx]
      cmp al,$FF
      je @skipPixel
      mov byte ptr es:[di],al
@skipPixel:
      inc di
      add bx,4
      dec cl
      jne @nextPixel
      add bx,si
      add di,word ptr Skip
      dec ch
      jne @nextRow
      pop ds
    end;
    Inc(Src)
  end;
  asm
    mov dx,$3CE
    mov ax,$4105
    out dx,ax
  end
end;

{ 5:1038. Draws the 8 by 32 sprite F of Sparks[N] into the three pages, clipped, $FF see-through, $7F as $1F, with
  the water's mark on its lines under the water. }
procedure DrawFixed(N: Integer); near;
var
  F, Ofs, Src, Skip: Integer;
  W, H: Byte;
  X, Y, Plane, SrcSkip: Integer;
  Mark, Wet: Byte;
  Unused: Integer;
begin
  with Sparks[N] do
  begin
    X := SX - ViewX;
    Y := SY - ViewY;
    F := SKind
  end;
  Ofs := DrawOffset + X + Y * $54;
  if (Y >= $A7) or (X > ClipRight) or (X + 8 <= 0) or (Y + $20 <= 0) then
    Exit;
  Src := 0;
  W := 8;
  H := $20;
  if Y < 0 then
  begin
    Inc(Src, Abs(-Y shl 5));
    Inc(H, Y);
    Y := 0;
    Ofs := DrawOffset + X
  end;
  if H + Y >= $A7 then
    H := $A7 - Y;
  if Y + ViewY > WaterLevel then
    Wet := 0
  else if Y + ViewY + H <= WaterLevel then
    Wet := $7F
  else
    Wet := WaterLevel - (Y + ViewY) + 1;
  if Wet = 0 then
    Mark := $80
  else
    Mark := 0;
  if X < 0 then
  begin
    Inc(Src, -X shl 2);
    Inc(W, X);
    Inc(Ofs, -X)
  end;
  if W + X > ClipEnd + 1 then
    W := ClipEnd + 1 - X;
  Skip := $54 - W;
  SrcSkip := (8 - W) shl 2;
  asm
    mov dx,$3CE
    mov ax,$4005
    out dx,ax
  end;
  for Plane := 0 to 3 do
  begin
    asm
      mov dx,$3C5
      mov bx,word ptr Plane
      mov al,byte ptr cs:[bx+offset PlaneMasks]
      out dx,al
      push ds
      mov es,SegA000
      mov di,word ptr Ofs
      mov ch,byte ptr H
      mov dh,byte ptr Mark
      mov dl,byte ptr Wet
      mov bx,word ptr F
      shl bx,2
      add bx,offset TilePtrs
      mov ax,word ptr [bx+2]
      mov bx,word ptr [bx]
      mov ds,ax
      add bx,word ptr Src
@nextRow:
      dec dl
      jns @rowMarked
      mov dh,$80
@rowMarked:
      mov cl,byte ptr W
@nextPixel:
      mov al,byte ptr [bx]
      cmp al,$FF
      je @skipPixel
      cmp al,$7F
      jne @colorSet
      mov al,$1F
@colorSet:
      cmp di,$4590
      jle @inPage
      sub di,$3ABC
@inPage:
      add al,dh
      mov byte ptr es:[di],al
      mov byte ptr es:[di+$3ABC],al
      mov byte ptr es:[di+$7578],al
@skipPixel:
      inc di
      add bx,4
      dec cl
      jne @nextPixel
      add bx,word ptr SrcSkip
      add di,word ptr Skip
      dec ch
      jne @nextRow
      pop ds
    end;
    Inc(Src)
  end;
  asm
    mov dx,$3CE
    mov ax,$4105
    out dx,ax
  end
end;

{ 5:1252. ANDs a box of W fours by H lines at Ofs with $8F through the latches: each pixel keeps its water mark
  and its low four bits. F and Src are not read. }
procedure FrontAnd(F, Ofs, Src, W, H: Word); near;
var
  Unused, Skip: Word;
begin
  if (W = 0) or (H = 0) or (W > 8) or (H > $20) then
    Exit;
  Skip := $54 - W;
  asm
    mov dx,$3CE
    mov ax,$803
    out dx,ax
    mov dx,$3C4
    mov ax,$F02
    out dx,ax
    mov es,SegA000
    mov di,word ptr Ofs
    mov ah,$8F
    mov dx,word ptr H
@nextRow:
    mov cx,word ptr W
@nextByte:
    mov al,byte ptr es:[di]
    mov byte ptr es:[di],ah
    inc di
    loop @nextByte
    add di,word ptr Skip
    dec dx
    jne @nextRow
    mov dx,$3CE
    mov ax,3
    out dx,ax
    mov dx,$3C4
    mov ax,$F02
    out dx,ax
  end
end;

{ 5:12B7. Draws part (from Src) of the 8 by 32 tile F at Ofs, W fours by H lines, $FF see-through. }
procedure FrontPart(F, Ofs, Src, W, H: Word); near;
var
  Plane, Skip: Word;
begin
  if (W = 0) or (H = 0) or (W > 8) or (H > $20) then
    Exit;
  Skip := $54 - W;
  asm
    push ds
    mov es,SegA000
    mov bx,word ptr F
    shl bx,2
    add bx,offset TilePtrs
    mov dx,word ptr [bx+2]
    mov bx,word ptr [bx]
    mov ds,dx
    add bx,word ptr Src
    mov word ptr Src,bx
    mov dx,$3C5
    mov word ptr Plane,0
@nextPlane:
    mov bx,word ptr Plane
    mov al,byte ptr cs:[bx+offset PlaneMasks]
    out dx,al
    mov bx,word ptr Src
    mov si,8
    sub si,word ptr W
    shl si,2
    mov di,word ptr Ofs
    mov ax,word ptr W
    mov cx,word ptr H
@nextRow:
    mov ch,al
@nextPixel:
    mov ah,byte ptr [bx]
    cmp ah,$FF
    je @skipPixel
    mov byte ptr es:[di],ah
@skipPixel:
    inc di
    add bx,4
    dec ch
    jne @nextPixel
    add bx,si
    add di,word ptr Skip
    dec cl
    jne @nextRow
    inc word ptr Src
    inc word ptr Plane
    cmp word ptr Plane,3
    jle @nextPlane
    pop ds
  end
end;

{ 5:134E. Draws part of the tile F at Ofs, $7F see-through; where its colour is $80 or more, the screen's own
  low four bits with the water's mark ($80) instead. }
procedure FrontMark(F, Ofs, Src, W, H: Word); near;
var
  Plane, Skip: Word;
begin
  if (W = 0) or (H = 0) or (W > 8) or (H > $20) then
    Exit;
  Skip := $54 - W;
  asm
    push ds
    mov es,SegA000
    mov bx,word ptr F
    shl bx,2
    add bx,offset TilePtrs
    mov dx,word ptr [bx+2]
    mov bx,word ptr [bx]
    mov ds,dx
    add bx,word ptr Src
    mov word ptr Src,bx
    mov dx,$3C5
    mov word ptr Plane,0
@nextPlane:
    mov bx,word ptr Src
    push bx
    mov dx,$3C4
    mov bx,word ptr Plane
    mov ah,byte ptr cs:[bx+offset PlaneBits]
    mov al,2
    out dx,ax
    mov dx,$3CE
    mov ah,bl
    mov al,4
    out dx,ax
    pop bx
    mov si,8
    sub si,word ptr W
    shl si,2
    mov di,word ptr Ofs
    mov ax,word ptr W
    mov cx,word ptr H
@nextRow:
    mov ch,al
@nextPixel:
    mov ah,byte ptr [bx]
    cmp ah,$7F
    je @skipPixel
    cmp ah,$80
    jb @putPixel
    mov ah,byte ptr es:[di]
    and ah,$F
    add ah,$80
@putPixel:
    mov byte ptr es:[di],ah
@skipPixel:
    inc di
    add bx,4
    dec ch
    jne @nextPixel
    add bx,si
    add di,word ptr Skip
    dec cl
    jne @nextRow
    inc word ptr Src
    inc word ptr Plane
    cmp word ptr Plane,3
    jle @nextPlane
    pop ds
  end
end;

{ 5:1403. As FrontPart, but $7F see-through. }
procedure FrontPart7F(F, Ofs, Src, W, H: Word); near;
var
  Plane, Skip: Word;
begin
  if (W = 0) or (H = 0) or (W > 8) or (H > $20) then
    Exit;
  Skip := $54 - W;
  asm
    push ds
    mov es,SegA000
    mov bx,word ptr F
    shl bx,2
    add bx,offset TilePtrs
    mov dx,word ptr [bx+2]
    mov bx,word ptr [bx]
    mov ds,dx
    add bx,word ptr Src
    mov word ptr Src,bx
    mov dx,$3C5
    mov word ptr Plane,0
@nextPlane:
    mov bx,word ptr Src
    mov al,1
    mov cx,word ptr Plane
    shl al,cl
    out dx,al
    mov si,8
    sub si,word ptr W
    shl si,2
    mov di,word ptr Ofs
    mov ax,word ptr W
    mov cx,word ptr H
@nextRow:
    mov ch,al
@nextPixel:
    mov ah,byte ptr [bx]
    cmp ah,$7F
    je @skipPixel
    mov byte ptr es:[di],ah
@skipPixel:
    inc di
    add bx,4
    dec ch
    jne @nextPixel
    add bx,si
    add di,word ptr Skip
    dec cl
    jne @nextRow
    inc word ptr Src
    inc word ptr Plane
    cmp word ptr Plane,3
    jle @nextPlane
    pop ds
  end
end;

{ 5:1499. Draws again the tiles in front that overlap what sprite N covers: the ones see-through by $7F, by $FF,
  and from medium detail the animated ones, the boxes and the wet ones. }
procedure DrawFront(N: Integer); near;
var
  Tile, Index, Unused, T, Kind, X, Y, X2, Y2, W, H, TX, TY, Left, Right, Top, Bottom: Word;
begin
  with Sparks[N] do
    if (SMode >= $FD) or (SpriteKinds[SKind] = 3) then
      Exit;
  Index := Byte(OddFrame) shl 7 + N;
  with Saved[Index] do
  begin
    if Ofs1 = 0 then
      Exit;
    X := SX;
    W := Wd - 1;
    H := Ht - 1;
    X2 := (X + W + 7) shr 3;
    if X2 > $FF then
      X2 := $FF;
    Y := SY;
    Y2 := (Y + H + $1F) shr 5;
    if Y2 > $3F then
      Y2 := $3F
  end;
  for TX := X shr 3 to X2 do
    for TY := Y shr 5 to Y2 do
    begin
      Tile := TLevelWords(LevelMap^)[TX, TY];
      T := Hi(Tile) and $7F;
      Kind := Templ[T].Kind;
      if (T in [$7B..$7D]) or (Kind in [$25..$26, $28, $2D]) then
      begin
        asm                             { the tile's box cut to the sprite's and the view's: Left to Right,
                                          Top to Bottom }
          mov ax,word ptr TX
          shl ax,3
          cmp ax,ViewX
          jge @leftInView
          mov ax,ViewX
@leftInView:
          cmp ax,word ptr X
          jge @leftSet
          mov ax,word ptr X
@leftSet:
          mov word ptr Left,ax
          mov ax,word ptr TX
          shl ax,3
          add ax,7
          mov bx,ViewX
          add bx,ClipEnd
          cmp ax,bx
          jle @rightInView
          mov ax,ViewX
          add ax,ClipRight
@rightInView:
          mov bx,word ptr X
          add bx,word ptr W
          cmp ax,bx
          jle @rightSet
          mov ax,bx
@rightSet:
          mov word ptr Right,ax
          mov ax,word ptr TY
          shl ax,5
          cmp ax,ViewY
          jge @topInView
          mov ax,ViewY
@topInView:
          cmp ax,word ptr Y
          jge @topSet
          mov ax,word ptr Y
@topSet:
          mov word ptr Top,ax
          mov ax,word ptr TY
          shl ax,5
          add ax,$1F
          mov bx,ViewY
          add bx,$A7
          cmp ax,bx
          jle @bottomInView
          mov ax,bx
          dec ax
@bottomInView:
          mov bx,word ptr Y
          add bx,word ptr H
          cmp ax,bx
          jle @bottomSet
          mov ax,bx
@bottomSet:
          mov word ptr Bottom,ax
        end;
        if (T = $7D) or (Kind = $25) then
          FrontPart7F(Lo(Tile), PageStart + Left - ViewX + RowTable[Top - ViewY],
              (Left and 7) shl 2 + (Top and $1F) shl 5, Right + 1 - Left, Bottom + 1 - Top)
        else if (T = $7C) or (Kind = $26) then
          FrontPart(Lo(Tile), PageStart + Left - ViewX + RowTable[Top - ViewY],
              (Left and 7) shl 2 + (Top and $1F) shl 5, Right + 1 - Left, Bottom + 1 - Top)
        else if Detail >= 1 then
          if T = $7B then
          begin
            if OddFrame then
              FrontPart7F(Templ[$7B].ParamA, PageStart + Left - ViewX + RowTable[Top - ViewY],
                  (Left and 7) shl 2 + (Top and $1F) shl 5, Right + 1 - Left, Bottom + 1 - Top)
            else
              FrontPart7F(Templ[$7B].ParamB, PageStart + Left - ViewX + RowTable[Top - ViewY],
                  (Left and 7) shl 2 + (Top and $1F) shl 5, Right + 1 - Left, Bottom + 1 - Top)
          end
          else if Kind = $28 then
            FrontAnd(Lo(Tile), PageStart + Left - ViewX + RowTable[Top - ViewY],
                (Left and 7) shl 2 + (Top and $1F) shl 5, Right + 1 - Left, Bottom + 1 - Top)
          else if Kind = $2D then
            FrontMark(Lo(Tile), PageStart + Left - ViewX + RowTable[Top - ViewY],
                (Left and 7) shl 2 + (Top and $1F) shl 5, Right + 1 - Left, Bottom + 1 - Top)
      end
    end
end;

{ 5:18C3. Draws sprite N (in Sparks) by its kind (SMode from $80: the ones above), clipped to the view: compiled, by
  its masks, in one colour (SColor), or by planes. }
procedure DrawOne(N: Integer); near;
label
  Done;
var
  F, Src, Dest, Form, SrcSeg, MaskSeg, MaskOfs, Skip, Count: Word;
  X, Y: Integer;
  Plane, W, H: Byte;
  Rows, Base: Word;
  Color, Fx: Byte;
  Size, Unused: Word;
  Proc: Pointer;
begin
  with Sparks[N] do
  begin
    if SMode >= $80 then
      case SMode of
        $FF:
          begin
            DrawWet(N);
            Exit
          end;
        $FE:
          begin
            DrawSprite(N);
            Exit
          end;
        $FD:
          begin
            DrawClipped(N);
            Exit
          end;
        $FC:
          begin
            DrawFixed(N);
            Exit
          end;
        $FB:
          begin
            DrawWetClipped(N);
            Exit
          end;
        $FA, $F9:
          begin
            ReflectBox(N);
            Exit
          end;
        $F0: Saved[Byte(OddFrame) shl 7 + N].Ofs1 := 0;
        $80: Exit
      end;
    X := SX - ViewX;
    Y := SY - ViewY;
    F := SKind;
    Fx := SMode;
    Color := SColor and $7F
  end;
  if F > $124 then
    Exit;
  W := Widths[F];
  H := Heights[F];
  if (W + X <= 0) or ((SpritePixels[F] = nil) and (Masks[F] = nil)) or (Y >= $A7) or (X > ClipRight) or (H + Y <= 0) or
    (W = 0) or (H = 0) then
    Exit;
  Dest := PageStart + X + RowTable[Y];
  Form := SpriteKinds[F];              { the sprite's form; the masked drawing reuses it as a place in the masks }
  { a sprite kept in video memory (from $BB08): its compiled copy through the latches }
  if (Form >= $BB08) and (Color = 0) and (Y >= 0) and (H + Y < $B3) and (X >= -2) and (W + X < ClipRight + 2) then
  begin
    Proc := Compiled[F];
    if Proc <> nil then
    begin
      asm
        push ds
        mov ax,SegA000
        mov es,ax
        mov ds,ax
        mov cx,$53
        mov di,word ptr Dest
        mov dx,$3C4
        mov al,2
        out dx,al
        inc dx
        mov ax,1
        call dword ptr Proc
        pop ds
      end;
      Exit
    end
  end;
  if Form = 3 then
    Form := 1;
  if (Form = 1) and ((Color = 0) or (Color = $35)) then
  begin
    if Color = $35 then
      asm
        mov dx,$3CE
        mov ax,$1803
        out dx,ax
        mov ax,$3F00
        out dx,ax
        mov ax,$F08
        out dx,ax
        mov es,SegA000
        mov al,byte ptr es:[$52]
      end;
    if (Y >= 0) and (H + Y < $B3) and (X >= -2) and (W + X < ClipRight + 2) then
    begin
      Proc := Compiled[F];
      if Proc <> nil then
      begin
        asm
          mov dx,$3CE
          mov ax,$4005
          out dx,ax
          push ds
          mov ax,SegA000
          mov ds,ax
          mov di,word ptr Dest
          add di,$80
          mov si,di
          mov dx,$3C4
          mov al,2
          out dx,al
          inc dx
          mov cl,byte ptr Fx
          mov ax,$11
          rol ax,cl
          out dx,al
          cld
          call dword ptr Proc
          pop ds
          mov dx,$3CE
          mov ax,$4105
          out dx,ax
        end;
        goto Done
      end
    end
  end;
  if F >= FontBase then
    Exit;
  SrcSeg := Seg(SpritePixels[F]^);
  Src := Ofs(SpritePixels[F]^);
  Skip := $54 - W;
  if (Color > 0) and (Form > 3) then
  begin
    asm
      mov dx,$3CE
      mov ax,$4005
      out dx,ax
    end;
    if Y < 0 then
    begin
      Inc(Src, Abs(-Y * W));
      Inc(H, Y);
      Dest := PageStart + X
    end;
    if H + Y >= $A7 then
      H := $A7 - Y;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + W;
      asm
        push ds
        mov es,SegA000
        mov di,word ptr Dest
        mov dx,$3C5
        mov bl,byte ptr Color
        mov si,word ptr Src
        mov ds,word ptr SrcSeg
        mov ah,byte ptr H
@solidRowL:
        mov cx,word ptr Count
@solidPixL:
        lodsb
        and al,al
        je @solidSkipL
        out dx,al
        and ch,ch
        jns @solidSkipL
        mov byte ptr es:[di],bl
@solidSkipL:
        dec ch
        inc di
        dec cl
        jne @solidPixL
        add di,word ptr Skip
        dec ah
        jne @solidRowL
        pop ds
      end
    end
    else if W + X > ClipRight then
    begin
      Count := Swap(Lo(ClipRight - X)) + W;
      asm
        push ds
        mov es,SegA000
        mov di,word ptr Dest
        mov dx,$3C5
        mov bl,byte ptr Color
        mov si,word ptr Src
        mov ds,word ptr SrcSeg
        mov ah,byte ptr H
@solidRowR:
        mov cx,word ptr Count
@solidPixR:
        lodsb
        and al,al
        je @solidSkipR
        out dx,al
        and ch,ch
        js @solidSkipR
        mov byte ptr es:[di],bl
@solidSkipR:
        dec ch
        inc di
        dec cl
        jne @solidPixR
        add di,word ptr Skip
        dec ah
        jne @solidRowR
        pop ds
      end
    end
    else
      asm
        push ds
        mov es,SegA000
        mov di,word ptr Dest
        mov dx,$3C5
        mov bl,byte ptr Color
        mov si,word ptr Src
        mov ds,word ptr SrcSeg
        mov ah,byte ptr H
@solidRow:
        mov cl,byte ptr W
@solidPix:
        lodsb
        and al,al
        je @solidSkip
        out dx,al
        mov byte ptr es:[di],bl
@solidSkip:
        inc di
        dec cl
        jne @solidPix
        add di,word ptr Skip
        dec ah
        jne @solidRow
        pop ds
      end;
    asm
      mov dx,$3CE
      mov ax,$4105
      out dx,ax
    end
  end
  else if (Color > 0) and (Color <> $35) and (Form = 1) and (Fx < 4) then
  begin
    asm
      mov dx,$3CE
      mov ax,$4005
      out dx,ax
    end;
    Size := W * H + 1;
    if Y < 0 then
    begin
      Inc(Src, Abs(-Y * W));
      Inc(H, Y);
      Dest := PageStart + X
    end;
    if H + Y >= $A7 then
      H := $A7 - Y;
    Rows := H;
    Base := Fx and 3;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + W;
      for Plane := Base to Base + 3 do
      begin
        if (Plane <> Base) and (Plane and 3 = 0) then
          Inc(Dest);
        asm
          push ds
          mov es,SegA000
          mov di,word ptr Dest
          mov dx,$3C5
          mov cl,byte ptr Plane
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,word ptr Count
          mov si,word ptr Src
          mov ds,word ptr SrcSeg
          mov bx,word ptr Skip
          mov ah,byte ptr Color
          push bp
          mov bp,word ptr Rows
@tintRowL:
          mov cx,dx
@tintPixL:
          lodsb
          cmp al,$FE
          je @tintSkipL
          and ch,ch
          jns @tintSkipL
          mov byte ptr es:[di],ah
@tintSkipL:
          dec ch
          inc di
          dec cl
          jne @tintPixL
          add di,bx
          dec bp
          jne @tintRowL
          pop bp
          pop ds
        end;
        Inc(Src, Size)
      end
    end
    else if W + X > ClipRight then
    begin
      Count := Swap(Lo(ClipRight - X)) + W;
      for Plane := Base to Base + 3 do
      begin
        if (Plane <> Base) and (Plane and 3 = 0) then
          Inc(Dest);
        asm
          push ds
          mov es,SegA000
          mov di,word ptr Dest
          mov dx,$3C5
          mov cl,byte ptr Plane
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,word ptr Count
          mov si,word ptr Src
          mov ds,word ptr SrcSeg
          mov bx,word ptr Skip
          mov ah,byte ptr Color
          push bp
          mov bp,word ptr Rows
@tintRowR:
          mov cx,dx
@tintPixR:
          lodsb
          cmp al,$FE
          je @tintSkipR
          and ch,ch
          js @tintSkipR
          mov byte ptr es:[di],ah
@tintSkipR:
          dec ch
          inc di
          dec cl
          jne @tintPixR
          add di,bx
          dec bp
          jne @tintRowR
          pop bp
          pop ds
        end;
        Inc(Src, Size)
      end
    end
    else
      for Plane := Base to Base + 3 do
      begin
        if (Plane <> Base) and (Plane and 3 = 0) then
          Inc(Dest);
        asm
          push ds
          mov es,SegA000
          mov di,word ptr Dest
          mov dx,$3C5
          mov cl,byte ptr Plane
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dl,byte ptr W
          mov si,word ptr Src
          mov ds,word ptr SrcSeg
          mov bx,word ptr Skip
          mov ah,byte ptr Color
          push bp
          mov bp,word ptr Rows
@tintRow:
          mov cl,dl
@tintPix:
          lodsb
          cmp al,$FE
          je @tintSkip
          mov byte ptr es:[di],ah
@tintSkip:
          inc di
          dec cl
          jne @tintPix
          add di,bx
          dec bp
          jne @tintRow
          pop bp
          pop ds
        end;
        Inc(Src, Size)
      end;
    asm
      mov dx,$3CE
      mov ax,$4105
      out dx,ax
    end
  end
  else if (Form = 1) and (Fx < 4) then
  begin
    asm
      mov dx,$3CE
      mov ax,$4005
      out dx,ax
    end;
    Size := W * H + 1;
    if Y < 0 then
    begin
      Inc(Src, Abs(-Y * W));
      Inc(H, Y);
      Dest := PageStart + X
    end;
    if H + Y >= $A7 then
      H := $A7 - Y;
    Base := Fx and 3;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + W;
      for Plane := Base to Base + 3 do
      begin
        if (Plane <> Base) and (Plane and 3 = 0) then
          Inc(Dest);
        asm
          push ds
          mov es,SegA000
          mov di,word ptr Dest
          mov dx,$3C5
          mov cl,byte ptr Plane
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,word ptr Count
          mov si,word ptr Src
          mov ds,word ptr SrcSeg
          mov ah,byte ptr H
          mov bx,word ptr Skip
@planeRowL:
          mov cx,dx
@planePixL:
          lodsb
          cmp al,$FE
          je @planeSkipL
          and ch,ch
          jns @planeSkipL
          mov byte ptr es:[di],al
@planeSkipL:
          dec ch
          inc di
          dec cl
          jne @planePixL
          add di,bx
          dec ah
          jne @planeRowL
          pop ds
        end;
        Inc(Src, Size)
      end
    end
    else if W + X > ClipRight then
    begin
      Count := Swap(Lo(ClipRight - X)) + W;
      for Plane := Base to Base + 3 do
      begin
        if (Plane <> Base) and (Plane and 3 = 0) then
          Inc(Dest);
        asm
          push ds
          mov es,SegA000
          mov di,word ptr Dest
          mov dx,$3C5
          mov cl,byte ptr Plane
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,word ptr Count
          mov si,word ptr Src
          mov ds,word ptr SrcSeg
          mov ah,byte ptr H
          mov bx,word ptr Skip
@planeRowR:
          mov cx,dx
@planePixR:
          lodsb
          cmp al,$FE
          je @planeSkipR
          and ch,ch
          js @planeSkipR
          mov byte ptr es:[di],al
@planeSkipR:
          dec ch
          inc di
          dec cl
          jne @planePixR
          add di,bx
          dec ah
          jne @planeRowR
          pop ds
        end;
        Inc(Src, Size)
      end
    end
    else
      for Plane := Base to Base + 3 do
      begin
        if (Plane <> Base) and (Plane and 3 = 0) then
          Inc(Dest);
        asm
          push ds
          mov es,SegA000
          mov di,word ptr Dest
          mov dx,$3C5
          mov cl,byte ptr Plane
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dl,byte ptr W
          mov si,word ptr Src
          mov ds,word ptr SrcSeg
          mov ah,byte ptr H
          mov bx,word ptr Skip
@planeRow:
          mov cl,dl
@planePix:
          lodsb
          cmp al,$FE
          je @planeSkip
          mov byte ptr es:[di],al
@planeSkip:
          inc di
          dec cl
          jne @planePix
          add di,bx
          dec ah
          jne @planeRow
          pop ds
        end;
        Inc(Src, Size)
      end;
    asm
      mov dx,$3CE
      mov ax,$4105
      out dx,ax
    end
  end
  else if Form = 1 then
  begin
    asm
      mov dx,$3CE
      mov ax,$4005
      out dx,ax
    end;
    Size := W * H + 1;
    if Y < 0 then
    begin
      Inc(Src, Abs(-Y * W));
      Inc(H, Y);
      Dest := PageStart + X
    end;
    if H + Y >= $A7 then
      H := $A7 - Y;
    Base := Fx and 3;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + W;
      for Plane := Base to Base + 3 do
      begin
        if (Plane <> Base) and (Plane and 3 = 0) then
          Inc(Dest);
        asm
          push ds
          mov es,SegA000
          mov di,word ptr Dest
          mov dx,$3C5
          mov cl,byte ptr Plane
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,word ptr Count
          mov si,word ptr Src
          mov ds,word ptr SrcSeg
          mov ah,byte ptr H
@fxRowL:
          mov cx,dx
@fxPixL:
          lodsb
          cmp al,$FE
          je @fxSkipL
          and ch,ch
          jns @fxSkipL
          mov byte ptr es:[di],al
@fxSkipL:
          dec ch
          inc di
          dec cl
          jne @fxPixL
          add di,word ptr Skip
          dec ah
          jne @fxRowL
          pop ds
        end;
        Inc(Src, Size)
      end
    end
    else if W + X > ClipRight then
    begin
      Count := Swap(Lo(ClipRight - X)) + W;
      for Plane := Base to Base + 3 do
      begin
        if (Plane <> Base) and (Plane and 3 = 0) then
          Inc(Dest);
        asm
          push ds
          mov es,SegA000
          mov di,word ptr Dest
          mov dx,$3C5
          mov cl,byte ptr Plane
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,word ptr Count
          mov si,word ptr Src
          mov ds,word ptr SrcSeg
          mov ah,byte ptr H
@fxRowR:
          mov cx,dx
@fxPixR:
          lodsb
          cmp al,$FE
          je @fxSkipR
          and ch,ch
          js @fxSkipR
          mov byte ptr es:[di],al
@fxSkipR:
          dec ch
          inc di
          dec cl
          jne @fxPixR
          add di,word ptr Skip
          dec ah
          jne @fxRowR
          pop ds
        end;
        Inc(Src, Size)
      end
    end;
    asm
      mov dx,$3CE
      mov ax,$4105
      out dx,ax
    end
  end
  else
  begin
    if Masks[F] = nil then
      Exit;
    MaskSeg := Seg(Masks[F]^);
    MaskOfs := Ofs(Masks[F]^);
    if Y < 0 then
    begin
      Inc(Form, MemW[MaskSeg:MaskOfs + -Y shl 1]);
      Inc(Src, Abs(-Y * W));
      Inc(H, Y);
      Dest := PageStart + X
    end;
    if H + Y >= $A7 then
      H := $A7 - Y;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + W;
      asm
        push ds
        mov ds,SegA000
        mov di,word ptr Dest
        mov dx,$3C5
        mov bx,word ptr Src
        mov si,word ptr Form
        mov es,word ptr SrcSeg
        mov ah,byte ptr H
@maskRowL:
        mov cx,word ptr Count
@maskHidden:
        and ch,ch
        js @maskShown
        cmp byte ptr es:[bx],0
        je @maskHiddenNext
        inc si
@maskHiddenNext:
        dec ch
        inc di
        inc bx
        dec cl
        jne @maskHidden
        add di,word ptr Skip
        dec ah
        jne @maskRowL
        jmp @maskDoneL
@maskShown:
        mov al,byte ptr es:[bx]
        and al,al
        je @maskShownNext
        out dx,al
        lodsb
        mov byte ptr [di],al
@maskShownNext:
        inc di
        inc bx
        dec cl
        jne @maskShown
        add di,word ptr Skip
        dec ah
        jne @maskRowL
@maskDoneL:
        pop ds
      end
    end
    else if W + X > ClipRight then
    begin
      Count := Swap(Lo(ClipRight - X)) + W;
      asm
        push ds
        mov ds,SegA000
        mov di,word ptr Dest
        mov dx,$3C5
        mov bx,word ptr Src
        mov si,word ptr Form
        mov ax,word ptr SrcSeg
        mov es,ax
@maskRowR:
        mov cx,word ptr Count
@maskPixR:
        mov al,byte ptr es:[bx]
        and al,al
        je @maskSkipR
        mov ah,byte ptr [si]
        inc si
        and ch,ch
        js @maskSkipR
        out dx,al
        mov byte ptr [di],ah
@maskSkipR:
        dec ch
        inc di
        inc bx
        dec cl
        jne @maskPixR
        add di,word ptr Skip
        dec byte ptr H
        jne @maskRowR
        pop ds
      end
    end
    else
      asm
        push ds
        mov ds,SegA000
        mov di,word ptr Dest
        mov dx,$3C5
        mov bx,word ptr Src
        mov si,word ptr Form
        mov es,word ptr SrcSeg
        mov ah,byte ptr H
@maskRow:
        mov cl,byte ptr W
@maskPix:
        mov al,byte ptr es:[bx]
        and al,al
        je @maskSkip
        out dx,al
        lodsb
        mov byte ptr [di],al
@maskSkip:
        inc di
        inc bx
        dec cl
        jne @maskPix
        add di,word ptr Skip
        dec ah
        jne @maskRow
        pop ds
      end
  end;
Done:
  if Color = $35 then
    asm
      mov dx,$3CE
      mov ax,3
      out dx,ax
      mov ax,$FF08
      out dx,ax
    end
end;

{ 5:2534. Puts S as sprites of the big font, centred about the view's middle Y lines from its top; '%' is the
  font's character $24, anything else not a letter or a digit a space ('d' marks it meanwhile). }
procedure CenterText(Y: Integer; S: String); near;
var
  C, I, Unused: Integer;
  X: Word;
  Y2: Integer;
begin
  X := 0;
  Y2 := ViewY + Y;
  for I := 1 to Length(S) do
  begin
    if S[I] in ['0'..'9'] then
      C := Ord(S[I]) + $1A - $30
    else if S[I] in ['A'..'Z'] then
      C := Ord(S[I]) - $41
    else if S[I] in ['a'..'z'] then
      C := Ord(S[I]) - $61
    else if S[I] = '%' then
      C := $24
    else
    begin
      S[I] := 'd';
      Inc(X, 4);
      Continue
    end;
    S[I] := Chr(C);
    Inc(X, Widths[FontBase + C])
  end;
  X := ViewPixelX shr 2 + ($28 - X shr 1);
  for I := 1 to Length(S) do
    if S[I] = 'd' then
      Inc(X, 4)
    else
    begin
      with Sparks[SparkCount] do
      begin
        C := Ord(S[I]) + FontBase;
        SKind := C;
        SX := X;
        Inc(X, Widths[C]);
        SY := Y2;
        SMode := ViewPixelX and 3
      end;
      Inc(SparkCount)
    end
end;

{ 5:2705. Puts S as sprites of the big font, ending at X, Y lines from the view's top. }
procedure RightText(X, Y: Integer; S: String); near;
var
  C, I, X2, Y2: Integer;
begin
  X2 := (ViewPixelX + X) shr 2;
  Y2 := ViewY + Y;
  for I := Length(S) downto 1 do
  begin
    if S[I] in ['0'..'9'] then
      C := Ord(S[I]) + $1A - $30
    else if S[I] in ['A'..'Z'] then
      C := Ord(S[I]) - $41
    else if S[I] in ['a'..'z'] then
      C := Ord(S[I]) - $61
    else if S[I] = '%' then
      C := $24
    else
    begin
      Dec(X2, 4);
      Continue
    end;
    C := FontBase + C;
    Dec(X2, Widths[C]);
    with Sparks[SparkCount] do
    begin
      SKind := C;
      SX := X2;
      SY := Y2;
      SMode := ViewPixelX and 3
    end;
    Inc(SparkCount)
  end
end;

{ 5:284B. Draws the compiled sprite F at X, Y in the level, its planes turned by Fx. }
procedure DrawCompiled(X, Y, F, Fx: Integer); near;
var
  Dest: Word;
  Proc: Pointer;
begin
  if (F > $124) or (F < FontBase) then
    Exit;
  Proc := Compiled[F];
  if Proc = nil then
    Exit;
  X := X - ViewX;
  Y := Y - ViewY;
  Dest := PageStart + X + RowTable[Y];
  asm
    mov dx,$3CE
    mov ax,$4005
    out dx,ax
    push ds
    mov es,SegA000
    mov ds,SegA000
    mov di,word ptr Dest
    add di,$80
    mov si,di
    mov dx,$3C5
    mov cl,byte ptr Fx
    and cl,3
    mov ax,$11
    rol ax,cl
    out dx,al
    call dword ptr Proc
    pop ds
  end
end;

{ 5:2903. Draws S in the big font's compiled sprites from X, Y lines from the view's top; every digit as
  character $23 (the '9' of the routines beside it), though no caller passes a digit. }
procedure DrawText(X, Y: Integer; S: String); near;
var
  C, I, X2, Y2: Integer;
begin
  X2 := (ViewPixelX + X) shr 2;
  Y2 := ViewY + Y;
  for I := 1 to Length(S) do
  begin
    if S[I] in ['0'..'9'] then
      C := $23
    else if S[I] in ['A'..'Z'] then
      C := Ord(S[I]) - $41
    else if S[I] in ['a'..'z'] then
      C := Ord(S[I]) - $61
    else if S[I] = '%' then
      C := $24
    else
    begin
      Inc(X2, 4);
      Continue
    end;
    C := FontBase + C;
    DrawCompiled(X2, Y2, C, ViewPixelX and 3);
    Inc(X2, Widths[C])
  end
end;

{ 5:2A2A. Draws S in the big font's compiled sprites, ending at X, Y lines from the view's top. }
procedure DrawRightText(X, Y: Integer; S: String); near;
var
  C, I, X2, Y2: Integer;
begin
  X2 := (ViewPixelX + X) shr 2;
  Y2 := ViewY + Y;
  for I := Length(S) downto 1 do
  begin
    if S[I] in ['0'..'9'] then
      C := Ord(S[I]) + $1A - $30
    else if S[I] in ['A'..'Z'] then
      C := Ord(S[I]) - $41
    else if S[I] in ['a'..'z'] then
      C := Ord(S[I]) - $61
    else if S[I] = '%' then
      C := $24
    else
    begin
      Dec(X2, 4);
      Continue
    end;
    C := FontBase + C;
    Dec(X2, Widths[C]);
    DrawCompiled(X2, Y2, C, ViewPixelX and 3)
  end
end;

{ 5:2B54. Lights 65536 pixels of colour $1F at random in the pages (CX is cleared first), from the seed in AX;
  its one caller leaves in AX whatever the call before it left there. }
procedure Sparkle; near; assembler;
asm
  mov al,2
  mov dx,$3C4
  out dx,al
  mov es,SegA000
  xor cx,cx
  mov bl,$1F
  cld
@nextPixel:
  add ax,$2B0F
  mov dx,$35C5
  mul dx
  push ax
  push cx
  mov si,ax
  shr si,2
  cmp si,$3ABC
  jl @inPage
  mov si,$3ABC
@inPage:
  mov cx,ax
  and cl,3
  mov al,1
  shl al,cl
  mov dx,$3C5
  out dx,al
  mov byte ptr es:[si],bl
  mov byte ptr es:[si+$AD4],bl
  mov byte ptr es:[si+$4590],bl
  mov byte ptr es:[si-$7FB4],bl
  pop cx
  pop ax
  loop @nextPixel
end;

{ 5:2BAC. Reads the map of LEVELl.www (l the level number's first digit, www the world in three) into LevelMap. }
procedure LoadMap(World, Level: Integer); near;
var
  Unused: LongInt;
  Name, Ext, Num: String;
  F: File;
begin
  Str(World, Ext);
  if Length(Ext) = 1 then
    Ext := '00' + Ext
  else if Length(Ext) = 2 then
    Ext := '0' + Ext;
  Str(Level, Num);
  Num[0] := #1;
  Name := 'LEVEL' + Num + '.' + Ext;
  OpenData(Name, F);
  SeekData(F, $27);
  ReadPacked(F, LevelMap^, $8000);
  Close(F)
end;

{ 5:2CC4. Fades the palette to one colour (R, G, B) in Speed steps. }
procedure FadeTo(Speed, R, G, B: Byte); near; assembler;
asm
  les di,OtherPalette
  mov cx,$100
  cld
  mov al,R
  mov ah,G
  mov bl,B
@color:
  stosw
  mov es:[di],bl
  inc di
  dec cx
  jne @color
  mov di,offset PaletteStorage
  push ds
  push di
  mov di,offset BlendPalette
  push ds
  push di
  mov al,Speed
  xor ah,ah
  push ax
  call StartPaletteTransition
end;

{ 5:2CF9. The smart bomb: explosions about the player, one hit on each living object (two while it has more),
  its end as when shot, and a red flash (red raised, green and blue halved). }
procedure Bomb; near;
var
  I: Integer;
begin
  AddEffect(PlayerX, PlayerY - $1E, ExplosionEffect, $80);
  AddEffect(PlayerX - 6, PlayerY - $A, ExplosionEffect, $80);
  AddEffect(PlayerX + 6, PlayerY - $A, ExplosionEffect, $80);
  AddEffect(PlayerX - 6, PlayerY + $A, ExplosionEffect, $80);
  AddEffect(PlayerX + 6, PlayerY + $A, ExplosionEffect, $80);
  AddEffect(PlayerX, PlayerY + $1E, ExplosionEffect, $80);
  ShakeTime := $A;
  I := 0;
  repeat
    if (ObjectUsed[I] <> 0) and (Objects[I].Energy > 0) then
      with Objects[I] do
      begin
        HitTimers[I] := 4;
        Dec(Energy);
        if Energy > 0 then
          Dec(Energy);
        if Energy = 0 then
        begin
          if (Kind = 7) and (ParamB > 0) then
          begin
            AddParticle0(NowX, NowY, 1, 0, ParamD);
            Dec(ParamB);
            ObjectUsed[I] := 1;
            Energy := Templ[Slot].Energy        { an added object's Slot is its own index (AddObject): as in the exe }
          end
          else
          begin
            if (Role = 0) or (Kind = $15) or (Role = 6) then
            begin
              if (Dir < 0) and (BurstLeft <> 0) then
                AddEffect(NowX, NowY, BurstLeft, 0)
              else if (Dir >= 0) and (BurstRight <> 0) then
                AddEffect(NowX, NowY, BurstRight, 0)
              else
                AddEffect(NowX, NowY, ExplosionEffect, 0);
              if Kind <> $15 then
                Inc(Kills);
              Inc(GameScore, Points);
              ObjectUsed[I] := 0
            end
            else
              AddEffect(NowX, NowY, ExplosionEffect, 0);
            PlayEffectAt(Sound, Integer(NowX) - ViewX);
            Energy := -$63;
            ObjFrame := 0;
            FrameTicks := 0;
            TLevelWords(LevelMap^)[TileX, TileY] := TLevelWords(LevelMap^)[TileX, TileY] and $80FF;
            if Kind = $15 then
            begin
              BlockSlotUsed[ParamF] := 0;
              TLevelWords(LevelMap^)[TileX, TileY] := ParamA + TLevelWords(LevelMap^)[TileX, TileY] and $FF00;
              TilePtrs[ParamE] := BlockTilePtrs[ParamF];
              with Sparks[SparkCount] do
              begin
                SKind := ParamA;
                SX := ObjX;
                SY := ObjY;
                SMode := $FC
              end;
              Inc(SparkCount)
            end
            else if (Kind = $18) and (ParamF = 1) then
            begin
              ParamF := 0;
              ObjectUsed[I] := 1;
              Energy := 1
            end
          end
        end
        else if (Kind = $15) and (ParamB <> 0) then
        begin
          TilePtrs[ParamF + $F0] := TilePtrs[ParamB];
          Move(TileMasks[ParamB], TileMasks[ParamF + $F0], 8);
          with Sparks[SparkCount] do
          begin
            SKind := ParamB;
            SX := ObjX;
            SY := ObjY;
            SMode := $FC
          end;
          Inc(SparkCount)
        end
        else
          AddEffect(NowX, NowY, ExplosionEffect, 0)
      end;
    Inc(I)
  until I > $2F;
  CopyBytes(@BlendPalette, @PaletteStorage, $300);
  asm
    les di,OtherPalette
    mov cx,$100
    cld
@nextColor:
    mov al,byte ptr es:[di]
    add al,$F
    shl al,1
    cmp al,$3F
    jbe @redSet
    mov al,$3F
@redSet:
    stosb
    shr byte ptr es:[di],1
    inc di
    shr byte ptr es:[di],1
    inc di
    dec cx
    jne @nextColor
    mov ax,$3F3F                        { these two loads are used by nothing: as in the exe }
    mov cx,$C0
  end;
  StartPaletteTransition(@PaletteStorage, @BlendPalette, $F);
  FlashFrames := $E
end;

{ 5:31B8. What a thing the player picked up (Obj, shot or touched) does: its points and sound, then by its kind
  (Role): time, health, lives, ammunition, a weapon's power, a scene, the level's end, a warp and others. }
procedure PickUp(var Obj: TObject); near;
label                                   { ItemNN: the code for Role $NN, the table's entry NN }
  Item01, Item02, Item03, Item04, Item05, Item09, Item0A, Item0B, Item0C, Item0D, Item0E, Item0F, Item10, Item11,
  Item12, Item13, Item14, Item15, Item16, Item17, Item18, Item19, Item1A, Item1B, Item1E, Item21, Item22, Item23,
  Item24, Item25, Item26, Item27, Item28, Item29, Other;
var
  AccX, AccY, StepX, StepY, Unused, I, Sel: Integer;
  NoAmmo: Boolean;
begin
  with Obj do
  begin
    Inc(GameScore, Points);
    PlayEffectAt(Sound, Integer(NowX) - ViewX);
    if Role > $29 then
      Exit;
    NoAmmo := False;
    if (ArmedWeapon = 0) and (Ammo[1] = 0) and (Ammo[2] = 0) and (Ammo[3] = 0) and (Ammo[4] = 0) then
      NoAmmo := True;
    Sel := Role;
    asm
      mov bx,Sel
      add bx,bx
      jmp word ptr cs:@Table[bx]
@Table:
      dw Other, Item01, Item02, Item03, Item04, Item05, Other, Other
      dw Other, Item09, Item0A, Item0B, Item0C, Item0D, Item0E, Item0F
      dw Item10, Item11, Item12, Item13, Item14, Item15, Item16, Item17
      dw Item18, Item19, Item1A, Item1B, Other, Other, Item1E, Other
      dw Other, Item21, Item22, Item23, Item24, Item25, Item26, Item27
      dw Item28, Item29
    end;
Item01:                                 { Role $01: invincible for ParamA * 60 frames }
    begin
      InvincibleTime := ParamA * $3C;
      InvincibleSound := Sound;
      Exit
    end;
Item02:                                 { Role $02: 8 health, up to MaxHealth }
    begin
      Inc(PlayerHealth, 8);
      if MaxHealth < PlayerHealth then
        PlayerHealth := MaxHealth;
      Exit
    end;
Item03:                                 { Role $03: full health }
    begin
      PlayerHealth := MaxHealth;
      Exit
    end;
Item04:                                 { Role $04: a life }
    begin
      Inc(LivesLeft);
      Exit
    end;
Item05:                                 { Role $05: a stronger jump (JumpPower one lower: up is negative) }
    begin
      Dec(JumpPower);
      Exit
    end;
Item09:                                 { Role $09: 60 more of TimeLeft, at most $257 }
    begin
      if TimeLeft < $21B then
        Inc(TimeLeft, $3C)
      else
        TimeLeft := $257;
      MessageY := -$14;
      Exit
    end;
Item0A:                                 { Role $0A: a checkpoint }
    begin
      CheckpointViewX := ViewPixelX;
      CheckpointViewY := ViewY;
      CheckpointX := NowX shl 2;
      CheckpointY := NowY - $28;
      Exit
    end;
Item0B:                                 { Role $0B: a counted item, for the tally }
    begin
      Inc(ItemsTaken);
      Exit
    end;
Item0C:                                 { Role $0C: rapid fire, or faster rapid fire }
    begin
      if RapidFire <> 0 then
      begin
        if Integer(FireDelay) > 6 then
          Dec(FireDelay)
      end
      else
      begin
        FireDelay := $F;
        RapidFire := 1
      end;
      Exit
    end;
Item0D:                                 { Role $0D: a warp to ParamA, ParamB (tiles) }
    begin
      FlashFrames := $F;
      FadeTo($F, 0, $3F, $3F);
      IsWarpPending := True;
      WarpX := ParamA shl 5;
      WarpY := ParamB shl 5;
      Exit
    end;
Item0E:                                 { Role $0E: 10 shots of weapon 6 }
    begin
      Inc(Ammo[6], $A);
      Exit
    end;
Item0F:                                 { Role $0F: 15 shots of weapon 1 }
    begin
      if NoAmmo then
        ArmedWeapon := 1;
      Inc(Ammo[1], $F);
      Exit
    end;
Item10:                                 { Role $10: 15 shots of weapon 2 }
    begin
      if NoAmmo then
        ArmedWeapon := 2;
      Inc(Ammo[2], $F);
      Exit
    end;
Item11:                                 { Role $11: 15 shots of weapon 3 }
    begin
      if NoAmmo then
        ArmedWeapon := 3;
      Inc(Ammo[3], $F);
      Exit
    end;
Item12:                                 { Role $12: 2 shots of weapon 1 }
    begin
      if NoAmmo then
        ArmedWeapon := 1;
      Inc(Ammo[1], $2);
      Exit
    end;
Item13:                                 { Role $13: 2 shots of weapon 2 }
    begin
      if NoAmmo then
        ArmedWeapon := 2;
      Inc(Ammo[2], $2);
      Exit
    end;
Item14:                                 { Role $14: 2 shots of weapon 3 }
    begin
      if NoAmmo then
        ArmedWeapon := 3;
      Inc(Ammo[3], $2);
      Exit
    end;
Item15:                                 { Role $15: a shot of weapon 6 }
    begin
      Inc(Ammo[6]);
      Exit
    end;
Item16:                                 { Role $16: player set 0 (ends FlyMode $457) }
    begin
      CopyBytes(@PlayerSets[0], @PlayerSet, $58);
      if FlyMode = $457 then
        FlyMode := 0;
      Exit
    end;
Item17:                                 { Role $17: player set 1, flying for good }
    begin
      CopyBytes(@PlayerSets[$58], @PlayerSet, $58);
      FlyMode := $8AE;
      Exit
    end;
Item18:                                 { Role $18: player set 2 (ends FlyMode $457) }
    begin
      CopyBytes(@PlayerSets[$B0], @PlayerSet, $58);
      if FlyMode = $457 then
        FlyMode := 0;
      Exit
    end;
Item19:                                 { Role $19: player set 3 (ends FlyMode $457) }
    begin
      CopyBytes(@PlayerSets[$108], @PlayerSet, $58);
      if FlyMode = $457 then
        FlyMode := 0;
      Exit
    end;
Item1A:                                 { Role $1A: the speed power-up for ParamA * 60 frames }
    begin
      if SpeedTime = 0 then
      begin
        if SongLoaded then
          SetTempo(FastTempo);
        FadeTo($F, 0, $3F, $3F);
        FlashFrames := $A
      end;
      if SpeedTime <> -$600 then
        SpeedTime := ParamA * $3C;
      Exit
    end;
Item1B:                                 { Role $1B: the level's end }
    begin
      EndLevel(NowY - $64, NowX shl 2 - $94);
      Exit
    end;
Item1E:                                 { Role $1E: a shot of weapon 5, whose blast becomes ParamA }
    begin
      Inc(Ammo[5]);
      ExplosionEffect := ParamA;
      Exit
    end;
Item21:                                 { Role $21: the power-up's two guards }
    begin
      PowerUp := $457;
      Exit
    end;
Item22:                                 { Role $22: the bird, flying in from the object }
    begin
      if BirdState = 0 then
      begin
        BirdState := $457;
        BirdTrailPos := $1F;
        NowX := NowX shl 2;
        StepX := PlayerPixelX - Integer(NowX);
        AccX := 0;
        StepY := PlayerY - Integer(NowY);
        AccY := 0;
        for I := 0 to $1F do
        begin
          MemW[BufferSelectors[1]:I shl 2 + $F000] := AccX div $40 + Integer(NowX);
          MemW[BufferSelectors[1]:I shl 2 + $F002] := AccY div $40 + Integer(NowY);
          Inc(AccX, StepX);
          Inc(AccY, StepY)
        end
      end;
      Exit
    end;
Item23:                                 { Role $23: flying (FlyMode $457) }
    begin
      if FlyMode <> $8AE then
        FlyMode := $457;
      Exit
    end;
Item24:                                 { Role $24: four guards }
    begin
      GuardCount := 4;
      Exit
    end;
Item25:                                 { Role $25: the bonus item }
    begin
      PlayEffect(BonusEffect);
      BonusFound := True;
      FadeTo($F, $3F, $3F, 0);
      FlashFrames := $A;
      Exit
    end;
Item26:                                 { Role $26: flying ends, with a bubble }
    begin
      if (FlyMode <> 0) and (FlyMode <> $8AE) then
      begin
        FlyMode := 0;
        if FacingRight then
          AddParticle3(PlayerX, PlayerY + $1D, 1, 1, BubbleRight)
        else
          AddParticle3(PlayerX, PlayerY + $1D, -1, 1, BubbleLeft)
      end;
      Exit
    end;
Item27:                                 { Role $27: 15 shots of weapon 4 }
    begin
      Inc(Ammo[4], $F);
      Exit
    end;
Item28:                                 { Role $28: 2 shots of weapon 4 }
    begin
      Inc(Ammo[4], 2);
      Exit
    end;
Item29:                                 { Role $29: a level's end to world ParamB, level ParamA }
    begin
      NextLevel := ParamA;
      NextWorld := ParamB;
      LevelExit := 5;
      Ending := $3C;
      FillBytes(@PaletteStorage, $300, 0);
      StartPaletteTransition(@PaletteStorage, @BlendPalette, 7);
      FlashFrames := 6;
      Exit
    end;
Other:
    Exit
  end
end;

{ 5:369D. The player against the objects: standing on a platform (Role 6), being hurt, hurting them (with the
  shield or the power-up), warps, springs, the water's height (Role $1F), and picking things up. }
procedure TouchObjects; near;
var
  Unused1, Unused2, I, DX, X, Y, W, Unused3: Integer;
  Unused4, Hit: Boolean;
begin
  OnPlatform := False;
  PlayerBox;
  for I := 0 to $2F do
    if ObjectUsed[I] <> 0 then
      with Objects[I] do
        if Role = 6 then
        begin
          if OnPlatform then
            Continue;
          begin
            PlatformObject := I;
            with Events^[Sprite] do
            begin
              X := ShortInt(EPartX[ObjFrame]) + Integer(NowX);
              Y := ShortInt(EPartY[ObjFrame]) + Integer(NowY);
              W := Widths[EParts[ObjFrame]] - 2
            end;
            if (PlayerX + 6 > X) and (X + W > PlayerX) and (Y + 5 > PlayerY) and (PlayerY + $1E > Y) then
              OnPlatform := True
            else
              OnPlatform := False;
            if OnPlatform then
            begin
              PlayerY := Y - $1D;
              if PlayerX < X then
                PlatformEdge := -1
              else if PlayerX + 5 > X + W then
                PlatformEdge := 1
              else
                PlatformEdge := 0
            end
          end
        end
        else
        begin
          if Energy < 0 then
            Hit := True
          else if Dir < 0 then
            Hit := TouchesPlayer(Sprite, NowX, NowY, ObjFrame)
          else
            Hit := TouchesPlayer(SpriteRight, NowX, NowY, ObjFrame);
          if Hit then
            if (InvincibleTime = 0) and ((GuardCount > 0) or (PowerUp = $457)) and (Kind <> $15) and (Role = 0) then
            begin
              Dec(Energy);
              if (Energy = 0) and (Role <> 8) then
              begin
                HitTimers[I] := 4;
                Inc(GameScore, Points);
                ObjectUsed[I] := 0;
                Inc(Kills);
                Energy := -$63;
                FrameTicks := 0;
                TLevelWords(LevelMap^)[TileX, TileY] := TLevelWords(LevelMap^)[TileX, TileY] and $80FF;
                if Dir < 0 then
                  FrameTicks := Sprite
                else
                  FrameTicks := SpriteRight;
                FrameTicks := Events^[FrameTicks].EParts[ObjFrame];
                if PlayerSpeedX = 0 then
                  DX := -Dir
                else if PlayerSpeedX > 0 then
                  DX := PlayerSpeedX div 4 + 1
                else
                  DX := PlayerSpeedX div 4 + -1;
                AddParticle1(NowX, NowY, DX, -1, FrameTicks);
                if GuardCount > 0 then
                  Dec(GuardCount)
                else if PowerUp = $457 then
                  PowerUp := 0;
                FrameTicks := 0;
                ObjFrame := 0;
                PlayEffectAt(Sound, Integer(NowX) - ViewX)
              end
            end
            else if (Energy > 0) and ((Role = 0) or (Role = 8)) then
              HitPlayer
            else if Energy <= 0 then
              case Role of
                $D:
                  begin
                    Inc(GameScore, Points);
                    FlashFrames := $F;
                    FadeTo($F, 0, $3F, $3F);
                    IsWarpPending := True;
                    WarpX := ParamA shl 5;
                    WarpY := ParamB shl 5
                  end;
                $1D:
                  begin
                    LookTime := 0;
                    LookOffset := 0;
                    ParamB := 1;
                    JumpSpeed := Templ[Slot].Dir;
                    Dec(PlayerY, 4);
                    KeyedJump := False;
                    KnockedBack := False;
                    IdleTime := 0;
                    PlayEffect(Sound);
                    if ParamF = 1 then
                    begin
                      TLevelWords(LevelMap^)[TileX, TileY] := TLevelWords(LevelMap^)[TileX, TileY] and $80FF;
                      Energy := -$63;
                      ObjectUsed[I] := 0
                    end
                  end;
                $2B:
                  begin
                    LookTime := 0;
                    LookOffset := 0;
                    JumpSpeed := Templ[Slot].Dir;
                    Dec(PlayerY, 4);
                    KeyedJump := False;
                    KnockedBack := False;
                    IdleTime := 0;
                    PlayEffect(Sound)
                  end;
                7:
                  if Energy < 0 then
                  begin
                    TLevelWords(LevelMap^)[TileX, TileY] := TLevelWords(LevelMap^)[TileX, TileY] and $80FF;
                    ObjectUsed[I] := 0
                  end;
                $1F:
                  begin
                    if WaterBase < $7FF then
                    begin
                      TLevelWords(LevelMap^)[TileX, TileY] := TLevelWords(LevelMap^)[TileX, TileY] and $80FF;
                      Energy := -$63;
                      ObjectUsed[I] := 0;
                      if (Dir < 0) and (BurstLeft <> 0) then
                        AddEffect(NowX, NowY, BurstLeft, 0)
                      else if (Dir >= 0) and (BurstRight <> 0) then
                        AddEffect(NowX, NowY, BurstRight, 0);
                      PlayEffectAt(Sound, Integer(NowX) - ViewX);
                      if Traits[3] <> 0 then
                        AddParticle2(NowX, NowY, Traits[3]);
                      WaterTarget := NowY
                    end
                  end
              else
                if Role <> 8 then
                begin
                  TLevelWords(LevelMap^)[TileX, TileY] := TLevelWords(LevelMap^)[TileX, TileY] and $80FF;
                  Energy := -$63;
                  ObjectUsed[I] := 0;
                  if (Dir < 0) and (BurstLeft <> 0) then
                    AddEffect(NowX, NowY, BurstLeft, 0)
                  else if (Dir >= 0) and (BurstRight <> 0) then
                    AddEffect(NowX, NowY, BurstRight, 0);
                  if Traits[3] <> 0 then
                    AddParticle2(NowX, NowY, Traits[3]);
                  PickUp(Objects[I])
                end
              end
        end
end;

{ 5:3DA6. The player: the bubble under him while flying (FlyMode $457), the trail at speed, flashing when hurt,
  dying, objects of template $12 let out under water in world $21 (what $12 is, the level file says), the time
  left (from hard), and the next life (or the game's end) when the dying ends. }
procedure DrawPlayer; near;
var
  Unused1, Unused2, Y, J, K, Color, Bubble: Integer;
begin
  if FrameCount mod Speeds[Abs(PlayerSpeedX)] = 0 then
    Inc(PlayerFrame);
  if SpeedTime = -$600 then
    Color := $35
  else
    Color := 0;
  SparksAtPlayer := SparkCount;
  Bubble := 0;
  if (FlyMode = $457) and (PlayerY < WaterLevel) then
  begin
    Y := PlayerY - Wobble[FrameCount and $FF];
    if Y < 0 then
      Y := 0;
    if FacingRight then
      Bubble := BubbleRight
    else
      Bubble := BubbleLeft;
    PutSprite(Bubble, PlayerX, Y + $1D, FrameCount and $FF, PlayerPixelX and 3, Color)
  end
  else
    Y := PlayerY;
  Inc(TrailSlot);
  TrailSlot := TrailSlot and 7;
  with Trail[TrailSlot] do
  begin
    TX := PlayerPixelX;
    TY := Y
  end;
  if ((Ending > 0) and (LevelExit = 0)) or (RespawnTime > 0) then
  begin
    PutSprite(PlayerEvents.Dying, PlayerX, Y, Events^[PlayerEvents.Dying].EFrames - 1, PlayerPixelX and 3, 0);
    Exit
  end;
  if (CurrentWorld = $21) and (PlayerY > WaterLevel) and (FrameCount and $3F = 0) then
  begin
    K := -1;
    repeat
      Inc(K);
      if K > $2F then
        Break
    until ObjectUsed[K] = 0;
    if K <= $2F then
    begin
      K := PlayerX - SineScale(8, PlayerY + (FrameCount shl 4 + K shl 7) - $1E) div 4;
      if IdleTime > IdleDelay then
      begin
        IdleTime := 0;
        if Random(10) = 0 then
          for J := 0 to $F do
            if FacingRight then                 { the two ways are the same: as in the exe }
              AddObject($12, K + 2 + Random(2), PlayerY - $14 + Random(10), PlayerSpeedX)
            else
              AddObject($12, K + 2 + Random(2), PlayerY - $14 + Random(10), PlayerSpeedX)
      end
      else if FacingRight then
        AddObject($12, K + 8, PlayerY - $1E, PlayerSpeedX)
      else
        AddObject($12, K, PlayerY - $1E, PlayerSpeedX)
    end
  end;
  if (DyingTime > 0) or (RespawnTime > 0) then
  begin
    if KnockedBack then
    begin
      PutSprite(PlayerSprite, PlayerX, Y, PlayerFrame, PlayerPixelX and 3, Color);
      DyingTime := $78;
      DyingFrame := 0
    end
    else
    begin
      PutSprite(PlayerEvents.Dying, PlayerX, Y, DyingFrame, PlayerPixelX and 3, Color);
      if FrameCount and 7 = 0 then
        Inc(DyingFrame);
      if Events^[PlayerEvents.Dying].EFrames <= DyingFrame then
      begin
        if DyingTime = 0 then
          DyingFrame := Events^[PlayerEvents.Dying].EFrames
        else
          DyingTime := 1
      end
      else
        DyingTime := $78
    end
  end
  else if (JustHit or ((Integer(HurtTime) > 0) and not KnockedBack)) and (MaxHealth > PlayerHealth) then
  begin
    if FrameCount mod 6 < 3 then
      PutSprite(PlayerSprite, PlayerX, Y, PlayerFrame, PlayerPixelX and 3, Color)
    else
      PutSprite(PlayerSprite, PlayerX, Y, PlayerFrame, PlayerPixelX and 3, $35)
  end
  else if Word(SpeedTime) > 0 then
  begin
    if Detail = 2 then
    begin
      with Trail[(TrailSlot - 2) and 7] do
      begin
        PutSprite(PlayerSprite, (PlayerPixelX + TX) shr 3, (Y + TY) shr 1, PlayerFrame, (PlayerPixelX + TX) and 3,
          Color);
        if Bubble <> 0 then
          PutSprite(Bubble, (PlayerPixelX + TX) shr 3, (Y + TY) shr 1 + $1D, FrameCount and $FF,
            (PlayerPixelX + TX) and 3, Color)
      end;
      PutSprite(PlayerSprite, PlayerX, Y, PlayerFrame, PlayerPixelX and 3, Color)
    end
    else
    begin
      with Trail[(TrailSlot - 4) and 7] do
      begin
        PutSprite(PlayerSprite, (PlayerPixelX + TX) shr 3, (Y + TY) shr 1, PlayerFrame, (PlayerPixelX + TX) and 3,
          Color);
        if Bubble <> 0 then
          PutSprite(Bubble, (PlayerPixelX + TX) shr 3, (Y + TY) shr 1 + $1D, FrameCount and $FF,
            (PlayerPixelX + TX) and 3, Color)
      end;
      with Trail[(TrailSlot - 2) and 7] do
      begin
        PutSprite(PlayerSprite, (PlayerPixelX + TX) shr 3, (Y + TY) shr 1, PlayerFrame, (PlayerPixelX + TX) and 3,
          Color);
        if Bubble <> 0 then
          PutSprite(Bubble, (PlayerPixelX + TX) shr 3, (Y + TY) shr 1 + $1D, FrameCount and $FF,
            (PlayerPixelX + TX) and 3, Color)
      end;
      PutSprite(PlayerSprite, PlayerX, Y, PlayerFrame, PlayerPixelX and 3, Color)
    end
  end
  else if (Icy <> 0) and not IsIdling and (PlayerSpeedX = 0) and (PlayerSpeedY = 0) then
  begin                                 { still on ice: a shake of one pixel; ParticleIndex is only a spare here }
    ParticleIndex := PlayerPixelX + (FrameCount shr 1) and 1;
    PutSprite(PlayerSprite, ParticleIndex shr 2, Y, PlayerFrame, ParticleIndex and 3, Color)
  end
  else
    PutSprite(PlayerSprite, PlayerX, Y, PlayerFrame, PlayerPixelX and 3, Color);
  if Integer(HurtTime) > 0 then
  begin
    Dec(HurtTime);
    if Integer(HurtTime) < $3C then
      KnockedBack := False
  end;
  if (Word(SpeedTime) > 0) and (Word(SpeedTime) < $FA00) then
  begin
    Dec(SpeedTime);
    if (SpeedTime = 0) and SongLoaded then
      SetTempo(SongTempo)
  end;
  JustHit := False;
  if PlayerHealth < 0 then
  begin
    PlayerHealth := 0;
    if DyingTime = 0 then
      DyingTime := $78
  end;
  if (Difficulty >= 2) and (TallyStage = 0) and (TimeLeft < $3C) then
    if TimeLeft = 0 then
    begin
      if DyingTime = 0 then
      begin
        DyingTime := $78;
        DyingFrame := 0
      end;
      MessageY := $53;
      MessageHold := $1E;
      Message := 'TIME UP'
    end
    else if TimeLeft > 0 then
    begin
      Str(TimeLeft, Message);
      if Length(Message) = 1 then
        Message := '0' + Message;
      MessageY := $A;
      MessageHold := $FF
    end;
  if DyingTime > 0 then
  begin
    Dec(DyingTime);
    if IsInAir then
      Inc(PlayerY);
    if PlayerY > $7FF then
    begin
      DyingTime := 0;
      PlayerY := $7FF
    end;
    if DyingTime = 0 then
    begin
      Dec(LivesLeft);
      if LivesLeft < 0 then
      begin
        LevelExit := 0;
        Ending := $2D;
        FlyMode := 0;
        FillBytes(@PaletteStorage, $300, 0);
        StartPaletteTransition(@PaletteStorage, @BlendPalette, $1F)
      end
      else
      begin
        if SoundOn and not SpeakerOnly then
          PaletteActive := True;
        if (Word(SpeedTime) > 0) and SongLoaded then
          SetTempo(SongTempo);
        ClearObjects;
        LoadMap(CurrentWorld, CurrentLevel);
        CopyBytes(@PlayerSets, @PlayerSet, $58);
        BossEnergy := 0;
        InvincibleTime := 0;
        FillBytes(@Stars, $600, 0);
        RapidFire := 0;
        FireDelay := $F;
        WaterBase := WaterStart;
        WaterTarget := WaterBase;
        PlayerHealth := MaxHealth;
        SpeedTime := 0;
        BirdState := 0;
        if FlyMode = $457 then
          FlyMode := 0;
        GuardCount := 0;
        Kills := 0;
        ItemsTaken := 0;
        LookOffset := 0;
        FacingRight := True;
        JumpPower := JumpAtStart;
        MessageY := -$1E;
        Message[0] := #0;
        BonusFound := False;
        IdleTime := 0;
        FillChar(Ammo, $10, 0);
        ArmedWeapon := 0;
        ShowFace(0);
        if RestartRed = 1 then
          FadeTo($1F, $3F, 0, 0)
        else
        begin
          FillBytes(@PaletteStorage, $300, 0);
          StartPaletteTransition(@PaletteStorage, @BlendPalette, $1F)
        end;
        RespawnTime := $1F;
        TimeLeft := TimeAllowed
      end
    end
  end
end;

{ 5:4682. Brings out the object the level places at X, Y if the difficulty wants it and a slot is free. }
procedure Spawn(X, Y: Integer); near;
label
  Go;
var
  Tile: Byte;
  K, Unused1, Unused2, Unused3, Unused4: Integer;
begin
  if (X < 0) or (X > $FF) or (Y < 0) or (Y > $3F) then
    Exit;
  Tile := TLevelBytes(LevelMap^)[X, Y, 1] and $7F;
  if (Tile = 0) or (Tile >= $7A) then
    Exit;
  with Templ[Tile] do
  begin
    if (Templ[Tile].Level = 3) and (Difficulty = 0) then
      goto Go
    else if (Templ[Tile].Level = 4) and (Difficulty = 1) then
      goto Go
    else if (Difficulty < 2) and (Templ[Tile].Level = 5) then
      goto Go
    else if Templ[Tile].Level > Difficulty then
      Exit;
  Go:
    if Templ[Tile].Kind in [$19, $25..$26, $28, $2D] then
      Exit
  end;
  if TMarks(SpawnMarks^)[X, Y] <> 0 then
    Exit;
  K := -1;
  repeat
    Inc(K);
    if K > $2F then
      Break
  until ObjectUsed[K] = 0;
  if K > $2F then
    Exit;
  TMarks(SpawnMarks^)[X, Y] := 1;
  ObjectUsed[K] := 1;
  CopyBytes(@Templ[Tile], @Objects[K], $20);
  with Objects[K] do
    if Kind = $15 then
    begin
      K := -1;
      repeat
        Inc(K)
      until (BlockSlotUsed[K] = 0) or (K > $F);
      if K > $F then
      begin
        TMarks(SpawnMarks^)[X, Y] := 0;
        ObjectUsed[K] := 0;             { K is $10 here, not the object taken: as in the exe }
        Exit
      end;
      BlockSlotUsed[K] := 1;
      ParamE := TLevelWords(LevelMap^)[X, Y] and $FF;
      BlockTilePtrs[K] := TilePtrs[ParamE];
      TilePtrs[K + $F0] := TilePtrs[ParamE];
      TLevelWords(LevelMap^)[X, Y] := K + $F0 + TLevelWords(LevelMap^)[X, Y] and $FF00;
      CopyBytes(@TileMasks[ParamE], @TileMasks[K + $F0], 8);
      ObjX := X shl 3;
      ObjY := Y shl 5;
      NowX := ObjX;
      NowY := ObjY;
      TileX := X;
      TileY := Y;
      ParamF := K
    end
    else if Kind = $1C then
    begin
      NowX := X shl 3;
      NowY := Y shl 5 + $20 - ShortInt(Events^[Sprite].EHeight);
      TileX := X;
      TileY := Y;
      ObjX := X shl 3;
      ObjY := Y shl 5;
      AddChain(K)
    end
    else
    begin
      PlatformObject := K;
      ObjFrame := Random($1F);
      K := Events^[Sprite].EParts[ObjFrame mod Events^[Sprite].EFrames];  { read by nothing: as in the exe }
      ObjX := X shl 3;
      ObjY := Y shl 5;
      NowX := ObjX;
      NowY := ObjY + $20 - ShortInt(Events^[Sprite].EHeight);
      TileX := X;
      TileY := Y
    end
end;

{ 5:4A82. Brings out the objects around the view when a level starts. }
procedure SpawnAll; near;
var
  I, J: Integer;
begin
  ViewColumn := ViewX shr 3;
  ViewRow := ViewY shr 5;
  for I := ViewColumn - 4 to ViewColumn + $C do
    for J := ViewRow - 2 to ViewRow + 8 do
      Spawn(I, J);
  SpawnedColumn := ViewColumn;
  SpawnedRow := ViewRow
end;

{ 5:4AF6. Spikes (tile $7E) at a corner of the player hurt; the column or row the view has just reached brings out
  its objects. }
procedure SpawnEdges; near;
var
  I, J, K, Unused: Integer;
begin
  if (InvincibleTime = 0) and (PlayerY > 0) then
    if (TLevelBytes(LevelMap^)[(PlayerPixelX + $A) shr 5, PlayerY shr 5, 1] and $7F = $7E) or
      (TLevelBytes(LevelMap^)[(PlayerPixelX + $14) shr 5, PlayerY shr 5, 1] and $7F = $7E) or
      (TLevelBytes(LevelMap^)[(PlayerPixelX + $14) shr 5, (PlayerY + $1B) shr 5, 1] and $7F = $7E) or
      (TLevelBytes(LevelMap^)[(PlayerPixelX + $A) shr 5, (PlayerY + $1B) shr 5, 1] and $7F = $7E) then
      HitPlayer;
  if SpawnedColumn <> ViewColumn then
  begin
    if ViewMovedX < 0 then
    begin
      I := ViewColumn - 4;
      for K := ViewRow - 2 to ViewRow + 8 do
        Spawn(I, K)
    end
    else if ViewMovedX > 0 then
    begin
      I := ViewColumn + $C;
      for K := ViewRow - 2 to ViewRow + 8 do
        Spawn(I, K)
    end;
    SpawnedColumn := ViewColumn
  end;
  if SpawnedRow <> ViewRow then
  begin
    if ViewMovedY < 0 then
    begin
      I := ViewRow - 2;
      for J := ViewColumn - 4 to ViewColumn + $C do
        Spawn(J, I)
    end
    else if ViewMovedY > 0 then
    begin
      I := ViewRow + 8;
      for J := ViewColumn - 4 to ViewColumn + $C do
        Spawn(J, I)
    end;
    SpawnedRow := ViewRow
  end
end;

{ 5:4CD7. While the player can't be hurt, stars trail behind; with the power-up or the shield the guards
  circle the player (four at most). }
procedure DrawShield; near;
var
  X, Y, Unused, I, N, Kind: Integer;
begin
  if Word(InvincibleTime) > 0 then
  begin
    StarSlot := (StarSlot + 1) and $FF;
    Dec(InvincibleTime);
    if SoundOn and ((InvincibleTime = $78) or (InvincibleTime = $3C)) and (Word(InvincibleSound) > 0) and
      (HurtTime = 0) then
      PlayEffect(InvincibleSound);
    if HurtTime = 0 then
      with Stars[StarSlot] do
      begin
        Life := $F;
        StarX := PlayerX;
        StarY := PlayerY;
        Phase := StarSlot * $43
      end;
    N := $FF;
    for I := 0 to N do
      with Stars[I] do
        if Life > 0 then
        begin
          Dec(Life);
          Phase := (Phase + 1) and $FF;
          if SparkCount < $7F then
            with Sparks[SparkCount] do
            begin
              SKind := Lo(StarSprite) + Life shr 2;
              SX := StarX + Wobble[Phase] + SpriteOffsetX[SKind];
              SY := StarY + Hover[Phase] + SpriteOffsetY[SKind];
              SMode := (Twinkle[Phase] + PlayerPixelX) and 3;
              Inc(SparkCount)
            end
          else
            Break
        end
  end
  else
  begin
    FillBytes(@Stars, $600, 0);
    if (PowerUp > 0) or (GuardCount > 0) then
    begin
      if GuardCount > 0 then
      begin
        Kind := GuardSprite;
        PowerUp := 0
      end
      else
        Kind := PowerUpSprite;
      if PlayerSpeedX = 0 then
        if FacingRight then
          Inc(GuardAngle, 2)
        else
          Dec(GuardAngle, 2)
      else
        Inc(GuardAngle, PlayerSpeedX);
      if GuardCount >= 4 then
      begin
        GuardCount := 4;
        X := Circle[(GuardAngle + $20) and $7F] + PlayerPixelX;
        Y := Circle[(GuardAngle) and $7F] + PlayerY;
        PutSprite(Kind, X shr 2, Y, FrameCount shr 2, X and 3, 0);
        X := Circle[(GuardAngle + $60) and $7F] + PlayerPixelX;
        Y := Circle[(GuardAngle + $40) and $7F] + PlayerY;
        PutSprite(Kind, X shr 2, Y, FrameCount shr 2, X and 3, 0);
        X := Circle[(GuardAngle + $20 + $20) and $7F] + PlayerPixelX;
        Y := Circle[(GuardAngle + $20) and $7F] + PlayerY;
        PutSprite(Kind, X shr 2, Y, FrameCount shr 2, X and 3, 0);
        X := Circle[(GuardAngle + $20 + $60) and $7F] + PlayerPixelX;
        Y := Circle[(GuardAngle + $20 + $40) and $7F] + PlayerY;
        PutSprite(Kind, X shr 2, Y, FrameCount shr 2, X and 3, 0);
      end
      else if GuardCount = 3 then
      begin
        X := Circle[(GuardAngle + $20) and $7F] + PlayerPixelX;
        Y := Circle[(GuardAngle) and $7F] + PlayerY;
        PutSprite(Kind, X shr 2, Y, FrameCount shr 2, X and 3, 0);
        X := Circle[(GuardAngle + $20 + $2A) and $7F] + PlayerPixelX;
        Y := Circle[(GuardAngle + $2A) and $7F] + PlayerY;
        PutSprite(Kind, X shr 2, Y, FrameCount shr 2, X and 3, 0);
        X := Circle[(GuardAngle + $20 + $55) and $7F] + PlayerPixelX;
        Y := Circle[(GuardAngle + $55) and $7F] + PlayerY;
        PutSprite(Kind, X shr 2, Y, FrameCount shr 2, X and 3, 0);
      end
      else if (GuardCount = 2) or (PowerUp > 0) then
      begin
        X := Circle[(GuardAngle + $20) and $7F] + PlayerPixelX;
        Y := Circle[(GuardAngle) and $7F] + PlayerY;
        PutSprite(Kind, X shr 2, Y, FrameCount shr 2, X and 3, 0);
        X := Circle[(GuardAngle + $60) and $7F] + PlayerPixelX;
        Y := Circle[(GuardAngle + $40) and $7F] + PlayerY;
        PutSprite(Kind, X shr 2, Y, FrameCount shr 2, X and 3, 0);
      end
      else
      begin
        X := Circle[(GuardAngle + $20) and $7F] + PlayerPixelX;
        Y := Circle[(GuardAngle) and $7F] + PlayerY;
        PutSprite(Kind, X shr 2, Y, FrameCount shr 2, X and 3, 0);
      end
    end
  end
end;

{ 5:524C. The bird that follows the player, from a ring of his last 32 places kept at BufferSelectors[1]:$F000:
  across where he was 31 and 32 frames ago, down the mean of 32, 8 and 4 frames ago; it flashes after it was hit. }
procedure DrawBird; near;
var
  Color, X, X1, Y1, X2, Y2, Unused1, Y3, Unused2: Integer;
  P: Word;
begin
  if BirdState < 0 then
  begin
    Dec(BirdState);
    if BirdState < -$3C then
      BirdState := 0
  end;
  BirdTrailPos := (BirdTrailPos + 1) and $1F;
  P := (BirdTrailPos and $1F) shl 2 + $F000;
  X1 := MemW[BufferSelectors[1]:P];
  Y1 := MemW[BufferSelectors[1]:P + 2] - $1E;
  P := (BirdTrailPos + 1) and $1F shl 2 + $F000;
  X2 := MemW[BufferSelectors[1]:P];
  P := (BirdTrailPos - 8) and $1F shl 2 + $F002;
  Y2 := MemW[BufferSelectors[1]:P] - $1E;
  P := (BirdTrailPos - 4) and $1F shl 2 + $F000;
  Y3 := MemW[BufferSelectors[1]:P + 2] - $1E;
  BirdY := (Y1 + Y2 + Y3) div 3;
  X1 := (X1 + X2) div 2;
  Dec(BirdY, Wobble[FrameCount and $FF]);
  X := Wobble[(FrameCount + $40) and $FF] + X1;
  BirdX := X shr 2;
  if SpeedTime = -$600 then
    Color := $35
  else
    Color := 0;
  if BirdY + $14 > WaterLevel then
    BirdY := WaterLevel - $14;
  if BirdState < 0 then
    if FrameCount and 3 < 2 then
      PutSprite(BirdLeft, BirdX, BirdY, PlayerFrame, X and 3, $35)
    else
      PutSprite(BirdLeft, BirdX, BirdY, PlayerFrame, X and 3, Color)
  else if FacingRight then
    PutSprite(BirdRight, BirdX, BirdY, PlayerFrame, X and 3, Color)
  else
    PutSprite(BirdLeft, BirdX, BirdY, PlayerFrame, X and 3, Color);
  P := BirdTrailPos shl 2 + $F000;
  MemW[BufferSelectors[1]:P] := PlayerPixelX;
  Inc(P, 2);
  if Ducking then
    MemW[BufferSelectors[1]:P] := PlayerY + $A
  else
    MemW[BufferSelectors[1]:P] := PlayerY
end;

{ 5:547A. The tally at a level's end: the time and perfect bonuses count into the score, the percentages count
  up, with a tick each step; when nothing is left to count and $B4 frames have passed, the level ends (to the
  bonus stage if one was found). }
procedure Tally; near;
var
  Unused1, Unused2: Integer;
  S: String[10];
  Changed: Boolean;
begin
  HasTopLine := True;
  Changed := False;
  LastSpriteSpark := SparkCount - 1;
  Inc(TallyFrames);
  Inc(TallyTick);
  if TallyTick > 2 then
  begin
    TallyTick := 0;
    if TimeBonus > 0 then
    begin
      if TimeBonus > $32 then
      begin
        Dec(TimeBonus, $A);
        Inc(GameScore, $A)
      end
      else
      begin
        Dec(TimeBonus);
        Inc(GameScore, 1)
      end;
      Changed := True
    end;
    if KillTally < KillPercent then
    begin
      if KillPercent - 5 > KillTally then
        Inc(KillTally, 5)
      else
        Inc(KillTally);
      Changed := True
    end;
    if ItemTally < ItemPercent then
    begin
      if ItemPercent - 5 > ItemTally then
        Inc(ItemTally, 5)
      else
        Inc(ItemTally);
      Changed := True
    end;
    if PerfectBonus > 0 then
    begin
      if PerfectBonus > $32 then
      begin
        Dec(PerfectBonus, $A);
        Inc(GameScore, $A)
      end
      else
      begin
        Dec(PerfectBonus);
        Inc(GameScore, 1)
      end;
      Changed := True
    end;
    if not Changed and (TallyFrames > $B4) then
    begin
      TallyStage := 3;
      Ending := $28;
      if BonusFound then
      begin
        LevelExit := 9;
        PlayEffect(BonusEffect);
        FillBytes(@PaletteStorage, $300, 0)
      end
      else
      begin
        PlayEffect(TallyEndEffect);
        FillBytes(@PaletteStorage, $300, 0);
        LevelExit := 2
      end;
      StartPaletteTransition(@PaletteStorage, @BlendPalette, $1F);
      Exit
    end
  end;
  if Changed then
    PlayEffect(TallyEffect);
  Str(TimeBonus, S);
  RightText($11E, $2C, S);
  Str(KillPercent, S);                  { the final figures, not KillTally and ItemTally counted above: as in the exe }
  RightText($136, $40, S + '%');
  Str(ItemPercent, S);
  RightText($136, $54, S + '%');
  Str(PerfectBonus, S);
  RightText($11E, $68, S);
  if GameScore = 0 then
    RightText($11E, $90, '0')
  else
  begin
    Str(GameScore:6, S);
    RightText($11E, $90, S + '0')
  end;
  EnableAllPlanes
end;

{ 5:56E6. The line at the top: DEMO in a demo, else the message (the time, or one that slides away), or
  PAUSE. }
procedure DrawMessage; near;
begin
  HasTopLine := False;
  LastSpriteSpark := SparkCount - 1;
  if MacroSlot > 0 then
  begin
    CenterText($A, 'DEMO');
    HasTopLine := True
  end
  else if MessageY > -$14 then
  begin
    if MessageHold = $FF then
    begin
      CenterText(MessageY, Message);
      HasTopLine := True
    end
    else
    begin
      HasTopLine := True;
      Dec(MessageHold, Byte(OddFrame));
      if MessageHold < 0 then
        Inc(MessageY, MessageHold);
      CenterText(MessageY, Message);
      if MessageY < -$13 then
        MessageY := -$14
    end
  end
  else if PauseRequest = 1 then
  begin
    CenterText($1E, 'PAUSE');
    HasTopLine := True
  end;
  if not HasTopLine then
    LastSpriteSpark := SparkCount - 1;
  EnableAllPlanes
end;

{ 5:5791. Ends the tally at once (a key pressed): what is left counts at one go. }
procedure EndTally; near;
begin
  if TimeBonus > 0 then
  begin
    Inc(GameScore, TimeBonus);
    TimeBonus := 0
  end;
  if KillTally < KillPercent then
    KillTally := KillPercent;
  if ItemTally < ItemPercent then
    ItemTally := ItemPercent;
  if PerfectBonus > 0 then
  begin
    Inc(GameScore, PerfectBonus);
    PerfectBonus := 0
  end;
  TallyStage := 3;
  Ending := $28;
  if BonusFound then
  begin
    LevelExit := 9;
    PlayEffect(BonusEffect)
  end
  else
    LevelExit := 2;
  FillBytes(@PaletteStorage, $300, 0);
  StartPaletteTransition(@PaletteStorage, @BlendPalette, $1F);
  PlayEffect(TallyEndEffect)
end;

{ 5:585E. The tally's words, and once it has ended its final figures, drawn each frame in the compiled font. }
procedure DrawTallyText; near;
var
  Unused: Integer;
  S: String[10];
begin
  DrawText($A, $28, 'Time ');
  DrawText($A, $3C, 'enemies');
  DrawText($A, $50, 'items');
  DrawText($A, $64, 'perfect');
  DrawText($A, $8C, 'score');
  if TallyStage = 3 then
  begin
    DrawRightText($11E, $2C, '0');
    Str(KillPercent, S);
    DrawRightText($136, $40, S + '%');
    Str(ItemPercent, S);
    DrawRightText($136, $54, S + '%');
    DrawRightText($11E, $68, '0');
    if GameScore = 0 then
      DrawRightText($11E, $90, '0')
    else
    begin
      Str(GameScore:6, S);
      DrawRightText($11E, $90, S + '0')
    end
  end;
  EnableAllPlanes
end;

{ 5:5988. A frame's sprites: the cycling sprite (high detail, style 1), the stars and guards, the bird, the
  boss's energy bar, the top line; then what the sprites of two frames ago covered is put back, what they will
  cover saved, and they are drawn (those marked $80 last), the fronts over them. }
procedure DrawFrame; near;
var
  I: Word;
  Unused1, Unused2, Unused3, N: Integer;
  Later: array[0..63] of Integer;
begin
  if (Detail = 2) and (LevelStyle = 1) then
    with Sparks[SparkCount] do
    begin
      SKind := CycleSprite + ViewPixelX and 3;
      SX := ViewX + $40;
      SY := ViewY + $14;
      SMode := $FF;
      Inc(SparkCount)
    end;
  DrawShield;
  if BirdState <> 0 then
    DrawBird;
  if Integer(BossEnergy) > 0 then
  begin
    if (BossBarFrame = 0) and (HitTimers[BossIndex] > 1) then
      BossBarFrame := 1;
    if BossBarFrame > 0 then
    begin
      PutSprite(BossBarSprite, ViewX + $46, ViewY + $8C - Integer(BossEnergy), BossBarFrame, ViewPixelX and 3, $80);
      Inc(BossBarFrame);
      if Events^[BossBarSprite].EFrames < BossBarFrame then
        BossBarFrame := 0
    end
    else
      PutSprite(BossBarSprite, ViewX + $46, ViewY + $8C - Integer(BossEnergy), 0, ViewPixelX and 3, $80)
  end;
  HasTopLine := False;
  if TallyStage = 2 then
    Tally
  else
  begin
    LastSpriteSpark := SparkCount - 1;
    DrawMessage
  end;
  ClipRight := $50 - Byte(ViewPixelX and 3 = 0);
  ClipEnd := $51 - Byte(ViewPixelX and 3 = 0);
  Dec(SparkCount);
  SetLatchMode;
  EnableAllPlanes;
  if not OddFrame then
  begin
    if PageWrap <> 0 then
    begin
      if LastSaved1 <> -1 then
        for I := 0 to LastSaved1 do
          RestoreBox(1, I);
      LastSaved1 := -1
    end;
    if LastSaved0 <> -1 then
      for I := 0 to LastSaved0 do
        RestoreBox(0, I);
    LastSaved0 := SparkCount
  end
  else
  begin
    if PageWrap <> 0 then
    begin
      if LastSaved0 <> -1 then
        for I := 0 to LastSaved0 do
          RestoreBox(0, I);
      LastSaved0 := -1
    end;
    if LastSaved1 <> -1 then
      for I := 0 to LastSaved1 do
        RestoreBox(1, I);
    LastSaved1 := SparkCount
  end;
  if SparkCount <> $FFFF then
  begin
    for I := 0 to SparkCount do
      SaveBox(I);
    if Integer(BossEnergy) > 0 then
      SaveBar(SparkCount + 1);
    N := 0;
    for I := 0 to LastSpriteSpark do
      if Sparks[I].SColor and $80 = 0 then
        DrawOne(I)
      else
      begin
        Later[N] := I;
        Inc(N)
      end;
    if N > 0 then
      for I := 0 to N - 1 do
        DrawOne(Later[I]);
    SetNormalMode;
    if (Test8086 <> 2) or (Detail <> 0) then
      for I := 0 to LastSpriteSpark do
        if Sparks[I].SColor and $80 = 0 then
          DrawFront(I);
    if HasTopLine then
    begin
      SetLatchMode;
      for I := LastSpriteSpark + 1 to SparkCount do
        DrawOne(I);
      SetNormalMode
    end;
    if Integer(BossEnergy) > 0 then
    begin
      Inc(SparkCount);
      DrawBar;
      if not OddFrame then
        Inc(LastSaved0)
      else
        Inc(LastSaved1)
    end
  end
  else
    SetNormalMode
end;

{ 5:5D30. What is around the player: ground under each foot, a ceiling, the tiles that pull ($7A) and
  the one the player is in, when it pushes (FeelPushX, FeelPushY), with its sound every 32 frames. }
procedure Feel; near;
var
  Unused: array[0..$2B] of Byte;
begin
  IsLeftFootFree := MaskClear(PlayerX + 3, PlayerY + $1F) and MaskClear(PlayerX + 3, PlayerY + $28);
  IsRightFootFree := MaskClear(PlayerX + 5, PlayerY + $1F) and MaskClear(PlayerX + 5, PlayerY + $28);
  IsInAir := MaskClear(PlayerX + 3, PlayerY + $1F) and not OnPlatform and not OnChain and
    MaskClear(PlayerX + 5, PlayerY + $1F);
  IsOffGround := IsInAir and MaskClear(PlayerX + 3, PlayerY + $22) and MaskClear(PlayerX + 5, PlayerY + $22);
  IsHighInAir := IsInAir and MaskClear(PlayerX + 3, PlayerY + $28) and MaskClear(PlayerX + 5, PlayerY + $28);
  IsHeadClear := MaskClear(PlayerX + 5, PlayerY) and MaskClear(PlayerX + 3, PlayerY);
  IsInPullTile := False;
  if PlayerY > 0 then
    if (TLevelBytes(LevelMap^)[PlayerX shr 3, PlayerY shr 5, 1] and $7F = $7A) or
      (TLevelBytes(LevelMap^)[(PlayerX + 7) shr 3, PlayerY shr 5, 1] and $7F = $7A) or
      (TLevelBytes(LevelMap^)[PlayerX shr 3, (PlayerY + $1E) shr 5, 1] and $7F = $7A) or
      (TLevelBytes(LevelMap^)[(PlayerX + 7) shr 3, (PlayerY + $1E) shr 5, 1] and $7F = $7A) then
    begin
      IsHeadClear := True;
      IsInPullTile := True
    end;
  FeelTile := TLevelBytes(LevelMap^)[(PlayerX + 3) shr 3, (PlayerY + $13) shr 5, 1] and $7F;
  with Templ[FeelTile] do
    if (not IsInAir and (Role = $1C)) or (Role = $20) or (Kind = $25) or (Kind = $26) then
    begin
      IdleTime := 0;
      if not Feeling then
      begin
        FeelFrame := FrameCount;
        if FacingRight then
          PlayEffectAt(Templ[FeelTile].Sound, $14)
        else
          PlayEffectAt(Templ[FeelTile].Sound, $3C);
        Feeling := True
      end
      else if FrameCount and $1F = FeelFrame and $1F then
        if FacingRight then
          PlayEffectAt(Templ[FeelTile].Sound, $14)
        else
          PlayEffectAt(Templ[FeelTile].Sound, $3C);
      FeelPushX := Dir;
      if ParamB = 1 then
        FeelPushY := -ParamA
      else
        FeelPushY := ParamA;
      if ((Kind = $25) or (Kind = $26)) and (FeelPushX = 0) then
      begin
        PlayerPixelX := (PlayerPixelX + $10) and $FFE0;
        PlayerX := PlayerPixelX shr 2
      end;
      FeelFixed := ParamC
    end
    else
    begin
      if Feeling and (FeelPushY < 0) then
      begin
        IsHeadClear := True;
        KeyedJump := False;
        PlayerSpeedY := FeelPushY shl 2
      end;
      Feeling := False
    end
end;

{ 5:60D9. Moves the view by ViewMoveX across and ViewMoveY down: a line or a column at a time, drawing the
  new edge (the procedures in ScrollLeft..ScrollDown); the pages' origin wraps (PageWrap: 1 below, 2 above),
  and when it does the page drawn on changes. }
procedure Scroll; near;
begin
  ViewMovedX := ViewMoveX;
  ViewMovedY := ViewMoveY;
  PageWrap := 0;
  ShadeChanged := False;
  Unread3644 := False;
  if ViewMoveY > 0 then
  begin
    while (ViewMoveY > 0) and (ViewY <= $758) do
    begin
      Inc(ViewY);
      Inc(DrawOffset, $54);
      if DrawOffset > $4590 then
      begin
        PageWrap := 1;
        Dec(DrawOffset, $3ABC)
      end;
      ScrollDown;
      Dec(ViewMoveY)
    end;
    ShadeChanged := True
  end
  else if ViewMoveY < 0 then
  begin
    while (ViewMoveY < 0) and (ViewY > 0) do
    begin
      Dec(ViewY);
      Dec(DrawOffset, $54);
      if DrawOffset < $AD4 then
      begin
        PageWrap := 2;
        Inc(DrawOffset, $3ABC)
      end;
      ScrollUp;
      Inc(ViewMoveY)
    end;
    ShadeChanged := True
  end;
  if ViewMoveX < 0 then
    while (ViewMoveX < 0) and (ViewPixelX > 0) do
    begin
      if ViewPixelX and 3 = 0 then
      begin
        Dec(DrawOffset);
        if DrawOffset < $AD4 then
        begin
          if PageWrap = 0 then
            PageWrap := 2
          else
            PageWrap := 0;
          Inc(DrawOffset, $3ABC)
        end;
        Dec(ViewX);
        ScrollLeft
      end;
      Dec(ViewPixelX);
      Inc(ViewMoveX)
    end
  else if ViewMoveX > 0 then
    while (ViewMoveX > 0) and (ViewX < $7AB) do
    begin
      if ViewPixelX and 3 = 3 then
      begin
        Inc(DrawOffset);
        if DrawOffset > $4590 then
        begin
          if PageWrap = 0 then
            PageWrap := 1
          else
            PageWrap := 0;
          Dec(DrawOffset, $3ABC)
        end;
        ScrollRight;
        Inc(ViewX)
      end;
      Inc(ViewPixelX);
      Dec(ViewMoveX)
    end;
  Dec(ViewMovedX, ViewMoveX);
  Dec(ViewMovedY, ViewMoveY);
  if PageWrap <> 0 then
    OddFrame := not OddFrame
end;

{ 5:6271. The pause (P): any key but Backspace ends it; Backspace starts a cheat word (CheatCodes, as scan codes),
  typed until it matches or Esc, Enter, Space, an eleventh key or the joystick's button; the time stands still
  meanwhile. It begins with a jump over a line the authors left for whoever reads the exe. }
procedure PauseGame; near;
var
  N: Integer;
  I: Word;
  Found: Integer;
  S: String[20];
  Done: Boolean;
begin
  asm
    jmp @pastText
    db 'Hiya cheatfinders! have fun with this'
@pastText:
  end;
  FillChar(Keys, $60, 0);
  if LastKey <> $E then
    LastKey := 0;
  SavedTicks := TicksLeft;
  SavedTime := TimeLeft;
  Found := -1;
  S := '';
  Done := False;
  repeat
    if not Done then
    begin
      if LastKey = $E then
      begin
        Done := True;
        LastKey := 0
      end
      else if LastKey <> 0 then
        Break
    end
    else
    begin
      if Length(S) > $A then
        Break;
      if (LastKey > 1) and (LastKey <> $1C) and (LastKey <> $39) then
      begin
        S := S + Chr(LastKey);
        for I := 0 to $F do
          if S = CheatCodes[I] then
            Found := I;
        LastKey := 0
      end
      else if LastKey in [1, $1C, $39] then
        Break
    end
  until JoyButton or (Found <> -1);
  if Found <> -1 then
  begin
    Cheated := 1;
    case Found of
      0:                                { GUNHED }
        begin
          FireDelay := 6;
          RapidFire := 1;
          Ammo[1] := $64;
          Ammo[2] := $64;
          Ammo[3] := $64;
          Ammo[5] := 5;
          ArmedWeapon := 1;
          MessageY := $53;
          MessageHold := $1E;
          Message := 'BIG GUN';
          FadeTo($F, 0, $3F, 0);
          FlashFrames := $F
        end;
      4:                                { DARCY }
        case PowerUp of
          0:
            if GuardCount > 0 then
              GuardCount := 0
            else
              PowerUp := $457;
          $457:
            begin
              GuardCount := 4;
              PowerUp := 0
            end;
        else
          PowerUp := 0
        end;
      5:                                { DOOM: each template from 1 to $7E steps every frame and has ten
                                          more energy }
        begin
          FadeTo($1F, $3F, 0, 0);
          FlashFrames := $1F;
          asm
            mov si,offset Templates
            add si,$20
            mov cx,$7E
            cld
@template:
            mov byte ptr [si+$F],0
            mov al,[si+9]
            and al,al
            jle @nextTemplate
            add al,$A
            mov [si+9],al
@nextTemplate:
            add si,$20
            dec cx
            jnz @template
          end
        end;
      6:                                { KEN }
        Halt(0);
      7:                                { HOOKER }
        begin
          PlayEffect(BonusEffect);
          BonusFound := True;
          FadeTo($F, $3F, $3F, 0);
          FlashFrames := $A
        end;
      8:                                { MARK: a life more, and the player dies }
        begin
          Inc(LivesLeft);
          DyingTime := $78;
          DyingFrame := 0
        end;
      9:                                { BAD }
        if BirdState = 0 then
        begin
          BirdState := $457;
          BirdTrailPos := 0;
          for I := 0 to $1F do
          begin
            MemW[BufferSelectors[1]:I shl 2 + $F000] := PlayerPixelX;
            MemW[BufferSelectors[1]:I shl 2 + $F002] := PlayerY + ($1F - I) shl 1
          end
        end
        else
          BirdState := 0;
      $A:                               { LAMER }
        if Ending = 0 then
        begin
          LevelExit := 6;
          Ending := $32;
          FillBytes(@PaletteStorage, $300, 0);
          StartPaletteTransition(@PaletteStorage, @BlendPalette, $F)
        end;
      $B:                               { HOCUS }
        begin
          I := 0;
          repeat
            WarpX := Random($FF);
            WarpY := Random($3C);
            Inc(I)
          until (I > $3E8) or (TLevelBytes(LevelMap^)[WarpX, WarpY, 1] and $7F = 1);
          if I < $3E8 then              { a place found at try 1,000 or 1,001 is dropped: as in the exe }
          begin
            MessageY := $53;
            MessageHold := $1E;
            Message := 'ABRACADABRA';
            FlashFrames := $F;
            FadeTo($F, 0, $3F, $3F);
            IsWarpPending := True;
            WarpX := WarpX shl 5;
            WarpY := WarpY shl 5
          end
        end;
      3:                                { CSTRIKE }
        if FlyMode = $457 then
        begin
          FlyMode := 0;
          if FacingRight then
            AddParticle3(PlayerX, PlayerY + $1D, 1, 1, BubbleRight)
          else
            AddParticle3(PlayerX, PlayerY + $1D, -1, 1, BubbleLeft)
        end
        else
        begin
          FadeTo($F, 0, $3F, 0);
          FlashFrames := $F;
          if FlyMode = 0 then
            FlyMode := $457
        end;
      1:                                { BOUF }
        begin
          PlayerHealth := MaxHealth;
          HurtTime := 0;
          if InvincibleTime = 0 then
          begin
            InvincibleTime := $1770;
            FadeTo($F, 0, $3F, 0);
            FlashFrames := $F
          end
          else
            InvincibleTime := 0
        end;
      2:                                { SABLE }
        if SpeedTime = 0 then
        begin
          FadeTo($F, 0, $3F, $3F);
          FlashFrames := $F;
          SpeedTime := -$600;
          if SongLoaded then
            SetTempo(FastTempo)
        end
        else
        begin
          SpeedTime := 0;
          if SongLoaded then
            SetTempo(SongTempo)
        end;
      $C:                               { CHECK: largest free block in K, the player's place, objects, blocks }
        begin
          SetLatchMode;
          EnableAllPlanes;
          DrawNumber(0, 5, MaxAvail div $400);
          DrawNumber($3F0, 5, PlayerPixelX);
          DrawNumber($3FA, 5, PlayerY);
          DrawNumber($404, 5, ObjectCount);
          N := 0;
          for I := 0 to $F do
            if BlockSlotUsed[I] <> 0 then
              Inc(N);
          DrawNumber($7E0, 5, N);
          SetNormalMode
        end;
      $D:                               { ARJAN }
        begin
          MessageY := $53;
          MessageHold := $1E;
          Message := 'HAHAHA';
          ShakeTime := $3E8;
          Inc(GameScore, $2710)
        end;
      $E:                               { GREETZ }
        Greetings;
      $F:                               { TIM }
        begin
          MessageY := $53;
          MessageHold := $1E;
          Message := 'AWESOME';
          Dec(JumpPower)
        end
    end
  end;
  FillChar(Keys, $60, 0);
  TicksLeft := SavedTicks;
  TimeLeft := SavedTime
end;

{ 5:6828. A level: set up, then a frame at a time until it ends (Ending past $40): the demo or the joystick and
  keys, the menus, walking, jumping, swimming, flying and the weapons, the player's sprite, the view, and the
  frame drawn; then the music fades. }
procedure LevelLoop;
var
  K, I, Unused1, Unused2, Unused3, Unused4: Integer;
  Dir, Code: Byte;
begin
  StartMusic;
  if SoundOn and not SpeakerOnly then
    PaletteActive := True;
  SetBorder($1F);
  DrawHud;
  FillBytes(@RowShade, $7FF, $7F);      { $7FF bytes: RowShade[$7FF] keeps its old value, as in the exe }
  ScrollLeft := LeftEdge2;
  ScrollRight := RightEdge2;
  ScrollUp := TopEdge2;
  ScrollDown := BottomEdge2;
  if LevelKind = 1 then
  begin
    FillBytes(@RowShade, $7FF, $7F);    { one short again }
    ScrollLeft := LeftEdge1;
    ScrollRight := RightEdge1;
    ScrollUp := TopEdge1;
    ScrollDown := BottomEdge1
  end
  else if LevelKind = 2 then
  begin
    for I := 0 to $7FF do
      RowShade[I] := (I shr 1) mod $64 + $9C;
    ScrollLeft := LeftEdge3;
    ScrollRight := RightEdge3;
    ScrollUp := TopEdge3;
    ScrollDown := BottomEdge3
  end
  else if LevelKind in [3..7, $B] then
  begin
    for I := 0 to WaterViewY do
      RowShade[I] := (I shr 1) mod $64 + $9C;
    for I := WaterViewY to $7FF do
      RowShade[I] := $7F;
    ScrollLeft := LeftEdge4;
    ScrollRight := RightEdge4;
    ScrollUp := TopEdge4;
    ScrollDown := BottomEdge4
  end;
  if SoundOn and not SpeakerOnly then
  begin
    MusicLevel := MusicVolume;
    EffectLevel := EffectVolume;
    if SongLoaded then
      SetTempo(SongTempo)
  end
  else
    SongLoaded := False;
  BonusFound := False;
  ItemsTaken := 0;
  SpeedTime := 0;
  JumpAtStart := JumpPower;
  IdleTime := 0;
  Ending := 0;
  JustHit := False;
  OnChain := False;
  PlayerSpeedY := 0;
  PlayerSpeedX := 0;
  TallyStage := 0;
  Buttons[0] := False;
  Buttons[1] := False;
  Buttons[2] := False;
  Buttons[3] := False;
  ShowFace(ArmedWeapon);
  SpawnAll;
  FillChar(Keys, $60, 0);
  LookTime := 0;
  WaterTarget := WaterBase;
  FaceStep := $21;
  FillBytes(@ScrollXs, 4, 0);
  FillBytes(@ScrollYs, 4, 0);
  RandSeed := 0;
  ScrollSlot := 0;
  PauseRequest := 0;
  TimeBonus := 0;
  FrameCount := 0;
  RespawnTime := 0;
  FlashFrames := 0;
  Kills := 0;
  ShakeX := 0;
  ShakeY := 0;
  JumpSpeed := 0;
  JumpPressed := False;
  FireFrame := 0;
  FacingRight := True;
  SlowMotion := False;
  IsWarpPending := False;
  BirdShotFrame := 0;
  BirdHasTarget := False;
  case Difficulty of
    0:
      begin
        MaxStepX := 8;
        MaxStepY := 7;
        FullUnchain := False;
        MaxHealth := $20;
        TimeAllowed := $258
      end;
    1:
      begin
        MaxStepX := $A;
        MaxStepY := 8;
        FullUnchain := False;
        MaxHealth := $18;
        TimeAllowed := $1E0
      end;
  else
    MaxStepX := $C;
    MaxStepY := 8;
    MaxHealth := $10;
    if Difficulty = 2 then
      TimeAllowed := $168
    else
      TimeAllowed := $F0
  end;
  TimeLeft := TimeAllowed;
  if MaxHealth < PlayerHealth then
    PlayerHealth := MaxHealth;
  if JoystickOn = 1 then
    ReadJoystick;
  FirePressed := False;
  JumpPressed := False;
  SwitchPressed := False;
  if MacroSlot <= 0 then
  begin
    MessageY := $53;
    MessageHold := $1E;
    Message := 'GET READY'
  end;
  LastWeapon := ArmedWeapon;
  KnockedBack := False;
  PaletteActive := False;
  repeat
    if RespawnTime > 0 then
    begin
      Dec(RespawnTime);
      if RespawnTime = 0 then
      begin
        PlayerPixelX := CheckpointX;
        PlayerX := PlayerPixelX shr 2;
        PlayerY := CheckpointY;
        ViewPixelX := CheckpointViewX;
        ViewX := ViewPixelX shr 2;
        ViewY := CheckpointViewY;
        ShakeX := 0;
        ShakeY := 0;
        DrawView(False);
        SpawnAll;
        Fading := True;
        ShadeChanged := True;
        CyclePalette;
        FillBytes(@PaletteStorage, $300, 0);
        StartPaletteTransition(@BlendPalette, @PaletteStorage, $1F);
        TimeLeft := TimeAllowed;
        InvincibleTime := $78;
        HurtTime := $79;
        PaletteActive := False
      end
    end
    else if FlashFrames > 0 then
    begin
      Dec(FlashFrames);
      if FlashFrames = 0 then
      begin
        if IsWarpPending then
        begin
          PlayerPixelX := WarpX;
          PlayerX := PlayerPixelX shr 2;
          PlayerY := WarpY;
          ViewPixelX := PlayerPixelX - $92;
          ViewX := ViewPixelX shr 2;
          ViewY := PlayerY - $4E;
          Fading := True;
          DrawView(False);
          SpawnAll;
          IsWarpPending := False;
          InvincibleTime := $78;
          HurtTime := $79
        end;
        ShadeChanged := True;
        CyclePalette;
        StartPaletteTransition(@BlendPalette, @PaletteStorage, $1F);
        PaletteActive := False
      end
    end;
    if WaterTarget > WaterBase then
    begin
      Inc(WaterBase);
      if WaterTarget > WaterBase then
        Inc(WaterBase)
    end
    else if WaterTarget < WaterBase then
    begin
      Dec(WaterBase);
      if WaterTarget < WaterBase then
        Dec(WaterBase)
    end;
    Feel;
    IsIdling := False;
    Ducking := False;
    HasFired := False;
    if KnockedBack and (Word(FlyMode) > 0) and (Integer(HurtTime) < $3C) then
      KnockedBack := False;
    if not KnockedBack and (DyingTime <= 0) then
    begin
      if FrameCount and 3 = 1 then
        if MacroSlot > 0 then
        begin                           { a demo plays: a byte of its macro every four frames }
          Code := Macro[MacroPos];
          Inc(MacroPos);
          JoyX := Code and 3 - 1;
          JoyY := Code shr 2 and 3 - 1;
          FirePressed := Code and $10 = $10;
          SwitchPressed := Code and $20 = $20;
          JumpPressed := Code and $40 = $40;
          if Code and $80 = $80 then
          begin
            Ending := $32;
            MacroSlot := 0;
            FillBytes(@PaletteStorage, $300, 0);
            StartPaletteTransition(@PaletteStorage, @BlendPalette, $F);
            LivesLeft := 0
          end
        end
        else if JoystickOn = 1 then
        begin
          ReadJoystick;
          if JoyBit($10) then
          begin
            if not Buttons[0] then
            begin
              FirePressed := True;
              Buttons[0] := True
            end
          end
          else
          begin
            FirePressed := False;
            Buttons[0] := False
          end;
          if JoyBit($20) then
          begin
            if not Buttons[1] then
            begin
              JumpPressed := True;
              Buttons[1] := True
            end
          end
          else
          begin
            Buttons[1] := False;
            JumpPressed := False
          end;
          if (not Gravis and FirePressed and (JoyY = -1)) or JoyBit($40) then
          begin
            LookTime := 0;
            LookOffset := 0;
            if not Buttons[2] then
            begin
              FirePressed := False;
              SwitchPressed := True;
              Buttons[2] := True
            end
          end
          else
          begin
            Buttons[2] := False;
            SwitchPressed := False
          end;
          if MacroSlot <= -1 then
          begin                         { a demo is recorded }
            Dir := JoyX + 1;
            Code := Dir;
            Dir := JoyY + 1;
            Code := Code + Dir shl 2;
            if FirePressed then
              Code := Code + $10;
            if SwitchPressed then
              Code := Code + $20;
            if JumpPressed then
              Code := Code + $40;
            if (Ending > 0) or (Word(MacroPos) >= $3FF) then
            begin
              Code := Code + $80;
              Macro[MacroPos] := Code;
              Inc(MacroPos);
              BonusLevel := $FFFF;
              SaveMacro(-MacroSlot);
              Write(#7);
              NoSound;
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
        begin
          JoyX := 0;
          JoyY := 0;
          FirePressed := False;
          JumpPressed := False;
          SwitchPressed := False
        end;
      if Keys[KeyMap[1]] or (JoyY = 1) then
      begin
        IdleTime := 0;
        if FlyMode = $457 then
        begin
          if Word(SpeedTime) > 0 then
            PlayerSpeedY := 4
          else
            PlayerSpeedY := 2;
          LookTime := 0
        end
        else if not IsInAir then
        begin
          PlayerSpeedY := 0;
          Ducking := True;
          Inc(LookTime)
        end
        else
          Inc(PlayerSpeedY)
      end
      else if (FlyMode = $457) and not Keys[KeyMap[0]] and (JoyY <> -1) then
        PlayerSpeedY := 0;
      if not Keys[KeyMap[3]] and not Keys[KeyMap[2]] and (JoyX = 0) then
        PushTime := 0;
      if (not Keys[KeyMap[3]] and Keys[KeyMap[2]]) or (JoyX = -1) then
      begin
        IdleTime := 0;
        if PlayerY > WaterLevel then
        begin
          if PlayerSpeedX = 0 then
            PlayerSpeedX := -1
          else if Word(SpeedTime) > 0 then
            Dec(PlayerSpeedX, Byte(OddFrame))
          else if FrameCount and $F = 0 then
            Dec(PlayerSpeedX)
        end
        else if Word(SpeedTime) > 0 then
          Dec(PlayerSpeedX, Byte(OddFrame))
        else if Icy = 1 then
        begin
          if PlayerSpeedX > 0 then
          begin
            if FrameCount and 3 = 0 then
              Dec(PlayerSpeedX)
          end
          else if PlayerSpeedX = 0 then
            PlayerSpeedX := -1
          else if FrameCount and 7 = 0 then
            Dec(PlayerSpeedX)
        end
        else if PlayerSpeedX > 0 then
        begin
          if FrameCount and 1 = 0 then
            Dec(PlayerSpeedX)
        end
        else if PlayerSpeedX = 0 then
          PlayerSpeedX := -1
        else if FrameCount and 7 = 0 then
          Dec(PlayerSpeedX);
        FacingRight := False
      end
      else if PlayerSpeedX < 0 then
        if PlayerY > WaterLevel then
        begin
          if FrameCount and 1 = 0 then
            Inc(PlayerSpeedX)
        end
        else if Icy = 1 then
        begin
          if FrameCount and 7 = 0 then
            Inc(PlayerSpeedX)
        end
        else
          Inc(PlayerSpeedX, Byte(Gravity));
      if (Keys[KeyMap[3]] and not Keys[KeyMap[2]]) or (JoyX = 1) then
      begin
        IdleTime := 0;
        if PlayerY > WaterLevel then
        begin
          if PlayerSpeedX = 0 then
            PlayerSpeedX := 1
          else if Word(SpeedTime) > 0 then
            Inc(PlayerSpeedX, Byte(OddFrame))
          else if FrameCount and $F = 0 then
            Inc(PlayerSpeedX)
        end
        else if Word(SpeedTime) > 0 then
          Inc(PlayerSpeedX, Byte(OddFrame))
        else if Icy = 1 then
        begin
          if PlayerSpeedX < 0 then
          begin
            if FrameCount and 3 = 0 then
              Inc(PlayerSpeedX)
          end
          else if PlayerSpeedX = 0 then
            PlayerSpeedX := 1
          else if FrameCount and 7 = 0 then
            Inc(PlayerSpeedX)
        end
        else if PlayerSpeedX < 0 then
        begin
          if FrameCount and 1 = 0 then
            Inc(PlayerSpeedX)
        end
        else if PlayerSpeedX = 0 then
          PlayerSpeedX := 1
        else if FrameCount and 7 = 0 then
          Inc(PlayerSpeedX);
        FacingRight := True
      end
      else if PlayerSpeedX > 0 then
        if PlayerY > WaterLevel then
        begin
          if FrameCount and 1 = 0 then
            Dec(PlayerSpeedX)
        end
        else if Icy = 1 then
        begin
          if FrameCount and 7 = 0 then
            Dec(PlayerSpeedX)
        end
        else
          Dec(PlayerSpeedX, Byte(Gravity));
      if Keys[88] then                  { the keys by scan code: F12 lets all go }
        FillChar(Keys, $60, 0);
      if not OddFrame then
        AdjustVolume;
      if Keys[20] then                  { T }
      begin
        Keys[20] := False;
        SlowMotion := not SlowMotion
      end
      else if Keys[25] then             { P }
      begin
        Keys[25] := False;
        PauseRequest := 1
      end
      else if Keys[1] then              { Esc: the menu (7 leaves, 1 saves, 2 loads) }
      begin
        if SoundOn and not SpeakerOnly then
          PaletteActive := True;
        Keys[1] := False;
        RetraceClick;
        if (Ending = 0) and not Fading then
        begin
          I := GameMenu;
          case I of
            7:
              begin
                LevelExit := 1;
                Ending := $40;
                FillBytes(@PaletteStorage, $300, 0);
                StartPaletteTransition(@PaletteStorage, @BlendPalette, $F);
                Break
              end;
            1:
              Keys[64] := True;
            2:
              Keys[63] := True
          end
        end;
        PaletteActive := False
      end;
      if not Fading and (Keys[63] or Keys[38]) then     { F5 or L: load }
      begin
        if SoundOn and not SpeakerOnly then
          PaletteActive := True;
        Keys[63] := False;
        Keys[38] := False;
        if Ending = 0 then
        begin
          if SoundOn and not SpeakerOnly then
            PaletteActive := True;
          I := SlotMenu(0);
          if I >= 0 then
          begin
            I := LoadGame(I);
            if I = 0 then
            begin
              LevelExit := 0;
              Ending := $46;
              FillBytes(@PaletteStorage, $300, 0);
              StartPaletteTransition(@PaletteStorage, @BlendPalette, 7);
              Sparkle;
              Break
            end
          end
        end;
        PaletteActive := False
      end
      else if not Fading and (Keys[64] or Keys[31]) then  { F6 or S: save }
      begin
        Keys[64] := False;
        Keys[31] := False;
        if Ending = 0 then
        begin
          if SoundOn and not SpeakerOnly then
            PaletteActive := True;
          I := SlotMenu(1);
          PaletteActive := False
        end
      end;
      if Keys[14] and Keys[60] then     { Backspace and F2 }
      begin
        SaveScreenshot;
        Keys[60] := False
      end;
      if Keys[2] then                   { 1 to 5: a weapon }
      begin
        ArmedWeapon := 0;
        Ammo[0] := $3E7;
        Keys[2] := False
      end
      else if Keys[3] then
      begin
        ArmedWeapon := 1;
        Keys[3] := False
      end
      else if Keys[4] then
      begin
        ArmedWeapon := 2;
        Keys[4] := False
      end
      else if Keys[5] then
      begin
        ArmedWeapon := 3;
        Keys[5] := False
      end
      else if Keys[6] then
      begin
        ArmedWeapon := 5;
        Keys[6] := False
      end;
      if Keys[KeyMap[0]] or (JoyY = -1) then
      begin
        IdleTime := 0;
        if FlyMode = $457 then
        begin
          if IsHeadClear then
            if Word(SpeedTime) > 0 then
              PlayerSpeedY := -4
            else
              PlayerSpeedY := -2;
          LookTime := 0
        end
        else if PlayerSpeedX = 0 then
          Dec(LookTime)
      end
      else if not Keys[KeyMap[1]] and (JoyY <> 1) and (FlyMode = $457) then
        PlayerSpeedY := 0;
      if LookTime <> 0 then
      begin
        if not Keys[KeyMap[1]] and (JoyY <> 1) and not Keys[KeyMap[0]] and (JoyY <> -1) then
        begin
          LookOffset := 0;
          LookTime := 0
        end;
        if LookTime < -$3C then
          Dec(LookOffset, 2)
        else if LookTime > $3C then
          Inc(LookOffset, 2);
        if LookOffset <> 0 then
          if LookOffset < -$4A then
            LookOffset := -$4A
          else if LookOffset > $3C then
            LookOffset := $3C
      end;
      IsSwimJump := False;
      if ((Keys[KeyMap[6]] and (FlyMode = 0)) or JumpPressed) and (PlayerSpeedY >= 0) and (PlayerY < WaterLevel) and
        IsHeadClear and not IsOffGround then
      begin
        if JumpPressed then
          IsButtonJump := True
        else
          IsButtonJump := False;
        LookTime := 0;
        LookOffset := 0;
        JumpSpeed := JumpPower;
        KeyedJump := True;
        if Word(SpeedTime) > 0 then
          Dec(JumpSpeed, 2);
        IdleTime := 0;
        Dec(JumpSpeed, Abs(PlayerSpeedX) shr 1);
        if PlayerY > WaterLevel then
          Inc(JumpSpeed);
        if Word(SpeedTime) > 0 then
          JumpStyle := 1
        else if Abs(PlayerSpeedX) < 4 then
          JumpStyle := 8
        else
          JumpStyle := Random(10);
        if Abs(FrameCount - JumpFrame) > 7 then
          PlayEffect(JumpEffect);
        JumpFrame := FrameCount
      end
      else if (PlayerY - $A > WaterLevel) and (Keys[KeyMap[6]] or JumpPressed) then
      begin
        LookTime := 0;
        LookOffset := 0;
        if JumpPressed then
          IsButtonJump := True
        else
          IsButtonJump := False;
        JumpSpeed := JumpPower;
        KeyedJump := True;
        if Word(SpeedTime) > 0 then
          Dec(JumpSpeed, 2);
        JumpSpeed := JumpSpeed div 3;
        IdleTime := 0;
        JumpStyle := 8;
        IsSwimJump := True;
        JumpFrame := FrameCount
      end
      else if (PlayerY > WaterLevel) and IsHeadClear and (Keys[KeyMap[6]] or JumpPressed) then
      begin
        LookTime := 0;
        LookOffset := 0;
        if JumpPressed then
          IsButtonJump := True
        else
          IsButtonJump := False;
        JumpSpeed := JumpPower;
        KeyedJump := True;
        if Word(SpeedTime) > 0 then
          Dec(JumpSpeed, 2);
        IdleTime := 0;
        JumpStyle := 8;
        JumpFrame := FrameCount
      end;
      if IsButtonJump then
      begin
        if KeyedJump and (JumpSpeed < 0) and not JumpPressed then
          if PlayerY > WaterLevel then
            Inc(JumpSpeed, Byte(Gravity))
          else
            Inc(JumpSpeed)
      end
      else if KeyedJump and (JumpSpeed < 0) and not Keys[KeyMap[6]] then
        if PlayerY > WaterLevel then
          Inc(JumpSpeed, Byte(Gravity))
        else
          Inc(JumpSpeed);
      if Keys[KeyMap[5]] or SwitchPressed then
      begin
        SwitchPressed := False;
        IdleTime := ArmedWeapon;        { IdleTime keeps the old weapon for the test below, then is cleared }
        Ammo[0] := 1;
        repeat
          Inc(ArmedWeapon);
          asm
            and ArmedWeapon,7           { an AND in place, as in the exe }
          end
        until Ammo[ArmedWeapon] > 0;
        Keys[KeyMap[5]] := False;
        if ArmedWeapon = IdleTime then
          FaceStep := -1;
        IdleTime := 0
      end
      else if Ammo[ArmedWeapon] = 0 then
      begin
        for I := 4 downto 0 do
          if I = 0 then
          begin
            ArmedWeapon := 0;
            Break
          end
          else if Ammo[I] > 0 then
          begin
            ArmedWeapon := I;
            Break
          end;
        if LastWeapon <> ArmedWeapon then
          LastWeapon := ArmedWeapon
      end;
      if (BirdState <> 0) and BirdHasTarget and (Abs(FrameCount - BirdShotFrame) > $10) then
      begin
        BirdShotFrame := FrameCount;
        if FacingRight then
          with Events^[BirdRight] do
            FireWeapon(ShortInt(EFireX) + BirdX, ShortInt(EFireY) + BirdY, 1, BirdWeapon, 1)
        else
          with Events^[BirdLeft] do
            FireWeapon(ShortInt(EFireX) + BirdX, ShortInt(EFireY) + BirdY, -1, BirdWeapon, 1)
      end;
      if (Keys[KeyMap[4]] or FirePressed) and (DyingTime = 0) then
      begin
        PushTime := 0;
        if RapidFire <> 0 then
          if (FrameCount > FireFrame + Integer(FireDelay)) or (FrameCount < FireFrame - Integer(FireDelay)) then
            IsFireHeld := False;
        if not IsFireHeld then
        begin
          IsFireHeld := True;
          if (TallyStage = 2) and (TallyFrames > $8C) then
            EndTally;
          IdleTime := 0;
          FireFrame := FrameCount;
          HasFired := True;
          PlayerFrame := 0;
          if ArmedWeapon > 0 then
            Dec(Ammo[ArmedWeapon]);
          K := ArmedWeapon;
          if K = 4 then
            K := FourthWeaponKind;
          if ArmedWeapon > 4 then
          begin
            if ArmedWeapon = 6 then     { weapon 6 does nothing here }
            else
              Bomb;
            for I := 4 downto 0 do
              if I = 0 then
              begin
                ArmedWeapon := 0;
                Break
              end
              else if Ammo[I] > 0 then
              begin
                ArmedWeapon := I;
                Break
              end;
          end
          else if Ducking and (PlayerSpeedX = 0) then
            if FacingRight then
              with Events^[PlayerEvents.ShotDownRight] do
                FireWeapon(ShortInt(EFireX) + PlayerX, ShortInt(EFireY) + PlayerY, 1, K, 1)
            else
              with Events^[PlayerEvents.ShotDownLeft] do
                FireWeapon(ShortInt(EFireX) + PlayerX, ShortInt(EFireY) + PlayerY, -1, K, 1)
          else if FacingRight then
            with Events^[PlayerEvents.ShotRight] do
              FireWeapon(ShortInt(EFireX) + PlayerX, ShortInt(EFireY) + PlayerY, 1, K, 1)
          else
            with Events^[PlayerEvents.ShotLeft] do
              FireWeapon(ShortInt(EFireX) + PlayerX, ShortInt(EFireY) + PlayerY, -1, K, 1)
        end
      end
      else
        IsFireHeld := False
    end;
    if (FlyMode = 0) and not IsSwimJump and (IdleTime >= IdleDelay) then
    begin
      if IdleTime < $7FFF then
      begin
        IdleTime := $7FFF;
        PlayerFrame := 0;
        IdleAnim := $14;
        PlayEffect(IdleEffect)
      end
      else
      begin
        Inc(IdleTime);
        if IdleTime > $81FF then
        begin
          PlayerFrame := 0;
          IdleTime := 0
        end
      end;
      IsIdling := True
    end
    else
      Inc(IdleTime);
    MoveDir := 0;
    if Feeling then
      if FeelFixed <> 0 then
      begin
        PlayerSpeedX := FeelPushX;
        PlayerSpeedY := FeelPushY
      end
      else
      begin
        if FeelPushX > 0 then
        begin
          if Keys[KeyMap[2]] or (JoyX = -1) then
          begin
            if FrameCount and 7 = 0 then
              Inc(PlayerSpeedX)
          end
          else if PlayerSpeedX < FeelPushX then
            Inc(PlayerSpeedX)
        end
        else if FeelPushX < 0 then
        begin
          if Keys[KeyMap[3]] or (JoyX = 1) then
          begin
            if FrameCount and 7 = 0 then
              Dec(PlayerSpeedX)
          end
          else if PlayerSpeedX > FeelPushX then
            Dec(PlayerSpeedX)
        end;
        if FeelPushY > 0 then
        begin
          if Keys[KeyMap[0]] or (JoyY = -1) then
          begin
            if FrameCount and 7 = 0 then
              Inc(PlayerSpeedY)
          end
          else if PlayerSpeedY < FeelPushY then
            Inc(PlayerSpeedY)
        end
        else if FeelPushY < 0 then
        begin
          if Keys[KeyMap[1]] or (JoyY = 1) then
          begin
            if FrameCount and 7 = 0 then
              Dec(PlayerSpeedY)
          end
          else if PlayerSpeedY > FeelPushY then
            Dec(PlayerSpeedY)
        end
      end;
    Unread3650 := True;
    if PlayerSpeedX < 0 then
    begin
      if PlayerPixelX <= 0 then
        PlayerSpeedX := 0;
      MoveDir := -1;
      if MaskClear(PlayerPixelX shr 2 + 0, PlayerY + 6) or MaskClear(PlayerPixelX shr 2 + 0, PlayerY + $12) then
      begin
        if (Word(SpeedTime) > 0) or Feeling then
        begin
          if PlayerY > WaterLevel then
          begin
            if PlayerSpeedX < -4 then
                PlayerSpeedX := -4
          end
          else if -MaxStepX > PlayerSpeedX then
              PlayerSpeedX := -MaxStepX
        end
        else if PlayerY > WaterLevel then
        begin
          if PlayerSpeedX < -2 then
              PlayerSpeedX := -2
        end
        else if PlayerSpeedX < -6 then
            PlayerSpeedX := -6;
        PlayerPixelX := PlayerPixelX + PlayerSpeedX;
        if not MaskClear(PlayerPixelX shr 2, PlayerY + $1E) then
        begin
          if FlyMode = $457 then
          begin
            if MaskClear(PlayerPixelX shr 2, PlayerY + PlayerSpeedX - 1) or IsInPullTile then
              PlayerY := PlayerY + PlayerSpeedX
          end
          else
            PlayerY := PlayerY + PlayerSpeedX;
          if PlayerY < 0 then
            PlayerY := 0;
          if (SpeedTime = 0) and (PlayerSpeedX < -5) then
            PlayerSpeedX := -5
        end
        else if (JumpSpeed >= 0) and (FlyMode = 0) and not MaskClear(PlayerPixelX shr 2 + 4, PlayerY +
          $20 - PlayerSpeedX) then
          for I := 0 to -PlayerSpeedX - 1 do
            if MaskClear(PlayerPixelX shr 2 + 3, PlayerY + $20) then
              Inc(PlayerY)
            else
              Break;
        if PlayerPixelX < 0 then
          PlayerPixelX := 0
      end
      else
        PlayerSpeedX := 0
    end
    else if PlayerSpeedX > 0 then
    begin
      MoveDir := 1;
      if MaskClear(PlayerPixelX shr 2 + 8, PlayerY + 6) or MaskClear(PlayerPixelX shr 2 + 8, PlayerY + $12) then
      begin
        if (Word(SpeedTime) > 0) or Feeling then
        begin
          if PlayerY > WaterLevel then
          begin
            if PlayerSpeedX > 4 then
                PlayerSpeedX := 4
          end
          else if PlayerSpeedX > MaxStepX then
              PlayerSpeedX := MaxStepX
        end
        else if PlayerY > WaterLevel then
        begin
          if PlayerSpeedX > 2 then
              PlayerSpeedX := 2
        end
        else if PlayerSpeedX > 6 then
            PlayerSpeedX := 6;
        PlayerPixelX := PlayerPixelX + PlayerSpeedX;
        if not MaskClear(PlayerPixelX shr 2 + 7, PlayerY + $1E) then
        begin
          if FlyMode = $457 then
          begin
            if MaskClear(PlayerPixelX shr 2 + 7, PlayerY - PlayerSpeedX - 1) or IsInPullTile then
              PlayerY := PlayerY - PlayerSpeedX
          end
          else
            PlayerY := PlayerY - PlayerSpeedX;
          if PlayerY < 0 then
            PlayerY := 0;
          if (SpeedTime = 0) and (PlayerSpeedX > 5) then
            PlayerSpeedX := 5
        end
        else if (JumpSpeed >= 0) and (FlyMode = 0) and not MaskClear(PlayerPixelX shr 2 + 3, PlayerY + $20 +
          PlayerSpeedX) then
          for I := 0 to PlayerSpeedX - 1 do
            if MaskClear(PlayerPixelX shr 2 + 4, PlayerY + $20) then
              Inc(PlayerY)
            else
              Break;
        if PlayerPixelX > $1FE0 then
          PlayerPixelX := $1FE0
      end
      else
        PlayerSpeedX := 0
    end;
    if DyingTime > 0 then
    begin
      PlayerSpeedX := 0;
      PlayerSpeedY := 0;
      JumpSpeed := 4
    end;
    if JumpSpeed < 0 then
    begin
      if PlayerY > WaterLevel then
      begin
        if FrameCount and 3 = JumpFrame and 3 then
          Inc(JumpSpeed);
        PlayerSpeedY := JumpSpeed;
        if PlayerSpeedY < -3 then
          PlayerSpeedY := -3
      end
      else
      begin
        if FrameCount and 1 = JumpFrame and 1 then
          Inc(JumpSpeed);
        PlayerSpeedY := JumpSpeed
      end
    end
    else if PlayerY > WaterLevel then
    begin
      PlayerSpeedY := 0;
      if Keys[KeyMap[1]] or (JoyY = 1) then
        PlayerSpeedY := 1;
      if Word(SpeedTime) > 0 then
        Inc(PlayerSpeedY, Byte(OddFrame) shl 1)
      else
        Inc(PlayerSpeedY, Byte(OddFrame))
    end
    else if FlyMode = 0 then
      if FrameCount and 1 = JumpFrame and 1 then
        Inc(PlayerSpeedY);
    if PlayerSpeedY < 0 then
    begin
      if IsHeadClear then
      begin
        if KeyedJump then
        begin
          if PlayerSpeedY < -5 then
            PlayerSpeedY := -5
        end
        else if PlayerSpeedY < -$C then
          PlayerSpeedY := -$C;
        if IsInPullTile then
          Inc(PlayerY, PlayerSpeedY)
        else
          for I := 0 to -PlayerSpeedY do
          begin
            Dec(PlayerY);
            if (PlayerY <= 0) or (not MaskClear(PlayerPixelX shr 2 + 3, PlayerY - 1) and
              not MaskClear(PlayerPixelX shr 2 + 6, PlayerY - 1)) then
            begin
              PlayerSpeedY := 0;
              Break
            end
          end;
        if PlayerY < -1 then
        begin
          PlayerY := -1;
          JumpSpeed := 0;
          PlayerSpeedY := 0
        end
      end
      else
      begin
        JumpSpeed := 0;
        PlayerSpeedY := 0
      end
    end
    else if PlayerSpeedY > 0 then
      if IsInAir then
      begin
        if (Word(SpeedTime) > 0) or Feeling then
        begin
          if PlayerSpeedY > 8 then
            PlayerSpeedY := 8
        end
        else if PlayerSpeedY > 5 then
          PlayerSpeedY := 5;
        for I := 0 to PlayerSpeedY do
        begin
          Inc(PlayerY);
          if not MaskClear(PlayerPixelX shr 2 + 3, PlayerY + $20) and not MaskClear(PlayerPixelX shr 2 + 6, PlayerY +
            $20) then
          begin
            PlayerSpeedY := 0;
            Break
          end
        end;
        if (PlayerY >= $7E0) and (DyingTime = 0) then
        begin
          DyingTime := $3C;
          DyingFrame := 0
        end
      end
      else
      begin
        KnockedBack := False;
        PlayerSpeedY := 0
      end;
    PlayerX := PlayerPixelX shr 2;
    MoveObjects;
    if OddFrame or HasFired then
    begin
      if KnockedBack and (FlyMode = 0) then
        if KnockFacingRight then
          PlayerSprite := $D
        else
          PlayerSprite := $C
      else if PlayerY > WaterLevel then
        if FacingRight then
          PlayerSprite := $1B
        else
          PlayerSprite := $1A
      else if FlyMode = $457 then
        if KnockedBack then
          if KnockFacingRight then
            PlayerSprite := $11
          else
            PlayerSprite := $10
        else if FacingRight then
          PlayerSprite := $11
        else
          PlayerSprite := $10
      else if ((Keys[KeyMap[3]] and not Keys[KeyMap[2]]) or (JoyX = 1)) and not IsHighInAir then
      begin
        if PlayerSpeedX = 0 then
        begin
          PlayerSprite := 1;
          if not MaskClear(PlayerX + 8, PlayerY + 8) and not MaskClear(PlayerX + 8, PlayerY + $12) then
          begin
            if PushTime > $34 then
              PlayerSprite := $F;
            Inc(PushTime);
            if PushTime and $3F = $34 then
              if FacingRight then
                PlayEffectAt(PushEffect, $14)
              else
                PlayEffectAt(PushEffect, $3C)
          end
        end
        else if PlayerSpeedX < 0 then
          if Icy = 1 then
            PlayerSprite := $10
          else
            PlayerSprite := $20
        else if PlayerSpeedX >= 4 then
          PlayerSprite := $1D
        else
          PlayerSprite := 1
      end
      else if ((Keys[KeyMap[2]] and not Keys[KeyMap[3]]) or (JoyX = -1)) and not IsHighInAir then
      begin
        if PlayerSpeedX = 0 then
        begin
          PlayerSprite := 0;
          if not MaskClear(PlayerX, PlayerY + 8) and not MaskClear(PlayerX, PlayerY + $12) then
          begin
            if PushTime > $34 then
              PlayerSprite := $E;
            Inc(PushTime);
            if PushTime and $3F = $34 then
              if FacingRight then
                PlayEffectAt(PushEffect, $14)
              else
                PlayEffectAt(PushEffect, $3C)
          end
        end
        else if PlayerSpeedX > 0 then
          if Icy = 1 then
            PlayerSprite := $11
          else
            PlayerSprite := $21
        else if PlayerSpeedX <= -4 then
          PlayerSprite := $1C
        else
          PlayerSprite := 0
      end
      else if IsSwimJump then
        if FacingRight then
          PlayerSprite := $1B
        else
          PlayerSprite := $1A
      else if (PlayerSpeedX = 0) and (LookOffset <> 0) then
        if LookOffset < 0 then
          PlayerSprite := $18
        else if FireFrame + 8 > FrameCount then
          if FacingRight then
            PlayerSprite := 9
          else
            PlayerSprite := 8
        else
          PlayerSprite := $19
      else if (PlayerSpeedY < 0) and IsInAir then
        if not KeyedJump then
          if FacingRight then
            PlayerSprite := $24
          else
            PlayerSprite := $25
        else if JumpStyle < 3 then
          if FacingRight then
            PlayerSprite := 5
          else
            PlayerSprite := 4
        else if Word(SpeedTime) > 0 then
          if FacingRight then
            PlayerSprite := $1D
          else
            PlayerSprite := $1C
        else
          if FacingRight then
            PlayerSprite := 3
          else
            PlayerSprite := 2
      else if Ducking then
        if FacingRight then
          PlayerSprite := 9
        else
          PlayerSprite := 8
      else if IsInAir and IsHighInAir then
        if Abs(PlayerSpeedX) > 5 then
          if FacingRight then
            PlayerSprite := $1D
          else
            PlayerSprite := $1C
        else
          if FacingRight then
            PlayerSprite := $B
          else
            PlayerSprite := $A
      else if IsIdling then
        PlayerSprite := IdleAnim
      else
      begin
        if PlayerSpeedX < 0 then
          if Icy = 1 then
            PlayerSprite := $10
          else
            PlayerSprite := $22
        else if PlayerSpeedX > 0 then
          if Icy = 1 then
            PlayerSprite := $11
          else
            PlayerSprite := $23
        else if OnChain then
          if FacingRight then
            PlayerSprite := $13
          else
            PlayerSprite := $12
        else if OnPlatform then
          if FacingRight then
            if PlatformEdge > 0 then
              PlayerSprite := $17
            else
              PlayerSprite := $13
          else if PlatformEdge < 0 then
            PlayerSprite := $16
          else
            PlayerSprite := $12
        else if FacingRight and IsRightFootFree then
          PlayerSprite := $17
        else if not FacingRight and IsLeftFootFree then
          PlayerSprite := $16
        else
          if FacingRight then
            PlayerSprite := $13
          else
            PlayerSprite := $12;
        if (FireFrame + 8 > FrameCount) and (FrameCount > FireFrame) then
          if FacingRight then
            PlayerSprite := 7
          else
            PlayerSprite := 6
      end;
      PlayerSprite := PlayerAnims[PlayerSprite]
    end;
    if OnPlatform then
    begin
      if PlatformStepX > 0 then
      begin
        for I := 0 to PlatformStepX - 1 do
          if MaskClear(PlayerX + 8, PlayerY + 8) and MaskClear(PlayerX + 8, PlayerY + $12) then
          begin
            Inc(PlayerPixelX);
            PlayerX := PlayerPixelX shr 2
          end
      end
      else if PlatformStepX < 0 then
        for I := 0 downto PlatformStepX + 1 do
          if MaskClear(PlayerX + 1, PlayerY + 8) and MaskClear(PlayerX + 1, PlayerY + $12) then
          begin
            Dec(PlayerPixelX);
            PlayerX := PlayerPixelX shr 2
          end;
      if PlatformStepY > 0 then
      begin
        for I := 0 to PlatformStepY - 1 do
          if MaskClear(PlayerX + 2, PlayerY + $1F) and MaskClear(PlayerX + 6, PlayerY + $1F) and (PlayerY < $7FF) then
            Inc(PlayerY)
      end
      else if (PlatformStepY < 0) and (PlayerY > 0) then
      begin
        Inc(PlayerY, PlatformStepY);
        if not MaskClear(PlayerX + 2, PlayerY + 3) or not MaskClear(PlayerX + 6, PlayerY + 3) then
        begin
          JumpStyle := $A;
          if FacingRight then
            PlayerSpeedX := -4
          else
            PlayerSpeedX := 4;
          JumpSpeed := -1;
          KeyedJump := False;
          Inc(PlayerY, $D);
          PlayEffect(HurtEffect)
        end
      end
    end;
    if (Integer(ShakeTime) > 0) and (FrameCount and 3 = 0) then
    begin
      Dec(ShakeTime);
      ShakeX := Random($14) + -$A;
      ShakeY := Random($14) + -$A
    end;
    if TallyStage = 0 then
    begin
      if PlayerPixelX < ViewPixelX + $92 then
      begin
        ViewMoveX := PlayerPixelX - (ViewPixelX + $92) + ShakeX;
        if -MaxStepX > ViewMoveX then
          ViewMoveX := -MaxStepX
      end
      else if PlayerPixelX > ViewPixelX + $92 then
      begin
        ViewMoveX := PlayerPixelX - (ViewPixelX + $92) + ShakeX;
        if ViewMoveX > MaxStepX then
          ViewMoveX := MaxStepX
      end
      else
        ViewMoveX := PlayerSpeedX + ShakeX;
      if LevelStyle >= 3 then
      begin
        if LevelStyle = 3 then
          I := ViewY + $1E - LookOffset
        else
          I := ViewY + $32 - LookOffset;
        if I + $4E > PlayerY then
        begin
          if PlayerY >= 0 then
            ViewMoveY := PlayerY - (I + $4E) + ShakeY;
          if -MaxStepY > ViewMoveY then
            ViewMoveY := -MaxStepY
        end
        else if I + $50 < PlayerY then
        begin
          ViewMoveY := PlayerY - (I + $50) + ShakeY;
          if ViewMoveY > MaxStepY then
            ViewMoveY := MaxStepY
        end
        else
          ViewMoveY := PlayerSpeedY + ShakeY
      end
      else if ViewY + $4E - LookOffset > PlayerY then
      begin
        if PlayerY >= 0 then
          ViewMoveY := PlayerY - (ViewY + $4E - LookOffset) + ShakeY;
        if -MaxStepY > ViewMoveY then
          ViewMoveY := -MaxStepY
      end
      else if ViewY + $50 - LookOffset < PlayerY then
      begin
        ViewMoveY := PlayerY - (ViewY + $50 - LookOffset) + ShakeY;
        if ViewMoveY > MaxStepY then
          ViewMoveY := MaxStepY
      end
      else
        ViewMoveY := PlayerSpeedY + ShakeY;
      if ShakeY > 0 then
        Dec(ShakeY)
      else if ShakeY < 0 then
        Inc(ShakeY);
      if ShakeX > 0 then
        Dec(ShakeX)
      else if ShakeX < 0 then
        Inc(ShakeX);
      ScrollXs[ScrollSlot] := ViewMoveX;
      ScrollYs[ScrollSlot] := ViewMoveY;
      ViewMoveY := ViewMoveY div 2;
      for I := 0 to 1 do
        Inc(ViewMoveY, ScrollYs[I]);
      ViewMoveY := ViewMoveY div 2;
      ScrollYs[ScrollSlot] := ViewMoveY;
      Inc(ScrollSlot);
      if ScrollSlot > 1 then
        ScrollSlot := 0
    end
    else
    begin
      LookOffset := 0;
      LookTime := 0;
      ViewMoveX := 0;
      ViewMoveY := 0;
      if TallyStage = 1 then
      begin
        if Abs(EndViewY - ViewY) > 1 then
        begin
          ViewMoveY := EndViewY - ViewY;
          if ViewMoveY > 2 then
            ViewMoveY := 2
          else if ViewMoveY < -2 then
            ViewMoveY := -2
        end;
        if Abs(EndViewX - ViewPixelX) > 1 then
        begin
          ViewMoveX := EndViewX - ViewPixelX;
          if ViewMoveX > 2 then
            ViewMoveX := 2
          else if ViewMoveX < -2 then
            ViewMoveX := -2
        end;
        if (Abs(EndViewY - ViewY) <= 1) and (Abs(EndViewX - ViewPixelX) <= 1) then
          TallyStage := 2
      end
    end;
    OddFrame := not OddFrame;
    Scroll;
    PlayerX := PlayerPixelX shr 2;
    ViewColumn := ViewX shr 3;
    ViewRow := ViewY shr 5;
    PageStart := DrawOffset;
    if OddFrame then
      Inc(PageStart, $3ABC);
    Inc(FrameCount);
    Gravity := ShortInt(FrameCount and 3 = 0);
    if Ending > 0 then
      Inc(Ending);
    SpawnEdges;
    DrawPlayer;
    if (TallyStage < 2) and (DyingTime = 0) then
      TouchObjects;
    MoveShots;
    DrawEffects;
    MoveParticles;
    UpdateHud;
    if SpeakerOnly and (SpeakerEnabled > 0) and (SpeakerLength > 0) then
      Sound(SpeakerTone)
    else
      NoSound;
    DrawFrame;
    if ((LevelKind >= 3) and (LevelKind < 8)) or (LevelKind = $B) then
      DrawWater;
    if TallyStage >= 2 then
      DrawTallyText;
    SparkCount := 0;
    FillBytes(@Sparks, $400, 0);
    if SoundOn then
      PollSound;
    asm                                 { shows the page drawn: its start outside the retrace, the panning in it }
      mov dx,$3DA
@endRetrace:
      in al,dx
      test al,8
      jne @endRetrace
      mov dx,$3D4
      mov bx,PageStart
      mov ah,bh
      mov al,$C
      out dx,ax
      mov ah,bl
      mov al,$D
      out dx,ax
      mov dx,$3DA
@startRetrace:
      in al,dx
      test al,8
      je @startRetrace
      mov dx,$3C0
      mov al,$33
      out dx,al
      mov ax,ViewPixelX
      and ax,3
      shl ax,1
      out dx,al
      sti                               { with no cli before it: as in the exe }
    end;
    CyclePalette;
    AdvancePaletteDirect;
    if (Ending > 0) and SoundOn then
    begin
      if MusicLevel > 2 then
        Dec(MusicLevel, 2)
      else
        MusicLevel := 1;
      if EffectLevel > 4 then
        Dec(EffectLevel, 4)
      else
        EffectLevel := 1;
      SetMusicVolume(MusicLevel);
      SetEffectVolume(EffectLevel)
    end;
    if PauseRequest = 1 then
    begin
      if SoundOn then
      begin
        PauseSound;
        for I := 0 to 9 do
          WaitRetrace
      end;
      PauseGame;
      if SoundOn and SongLoaded then
        StartMusic;
      PauseRequest := 0
    end;
    if SlowMotion then
    begin
      WaitRetrace;
      if SoundOn then
        PollSound
    end;
    SpeakerTick
  until Ending > $40;
  NoSound;
  if SoundOn and not SpeakerOnly then
    PaletteActive := True;
  SetBorder($1F);
  while Fading do
  begin
    WaitRetrace;
    AdvancePalette;
    if SoundOn then
    begin
      if MusicLevel > 4 then
        Dec(MusicLevel, 4)
      else
        MusicLevel := 1;
      if EffectLevel > 4 then
        Dec(EffectLevel, 4)
      else
        EffectLevel := 1;
      SetMusicVolume(MusicLevel);
      SetEffectVolume(EffectLevel);
      PollSound
    end
  end;
  if SoundOn and (MusicLevel > 1) then
    repeat
      WaitRetrace;
      if MusicLevel > 4 then
        Dec(MusicLevel, 4)
      else
        MusicLevel := 1;
      if EffectLevel > 8 then
        Dec(EffectLevel, 8)
      else
        EffectLevel := 1;
      SetMusicVolume(MusicLevel);
      SetEffectVolume(EffectLevel);
      PollSound
    until MusicLevel = 1;
  if SoundOn then
    Sound1C
end;

{ 5:8F79. The unit's start: the first page and the player's state. }
begin
  DrawOffset := $AD4;
  PageStart := DrawOffset;
  PlayerSprite := 1;
  OddFrame := True;
  FacingRight := True;
  PlayerFrame := 0;
  PageWrap := 0;
  ArmedWeapon := 0;
  SpawnedColumn := 0;
  SpawnedRow := 0;
  FrameCount := 0;
  OnPlatform := False;
  PlatformStepX := 0;
  PlatformStepY := 0;
  Ducking := False;
  MoveDir := 0;
  Unread364E := False;
  HurtTime := 0;
  InvincibleSound := 0
end.
