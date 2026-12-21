{ Sprites: Jazz Jackrabbit 1.3's big font, boxes and menus during play (Esc, save and load), the panel, putting
sprites into the frame's list, and touch tests (JAZZ.EXE, 4:1A1D-3D23). Reconstructed from the executable's code.
PutSprite, Touches, Collide and TouchesPlayer take an event, one of EventData's records (here TSignedEvent): a
sprite (a picture) per frame, and at most nine more events drawn with it. }
unit Sprites;

{$F+,G+,S-,R-,I-}

interface

type
  TLink = record                        { a link of a chain: where it hangs now, and lowest }
    LinkY, LinkLow: Integer
  end;
  TChain = record                       { a chain (a bridge) the player walks on: 138 bytes }
    Used: Boolean;
    ChainX: Integer;
    ChainY: Word;
    Sag: Byte;                          { the link the player stands on; 0: none }
    Count, ChainSprite, Gap, Height: Byte;
    Links: array[0..31] of TLink
  end;

var
  Unread3B86: Word;                     { cleared by DrawHud; written, never read }
  Unread3B88: Word;                     { cleared by DrawHud; written, never read }
  Unread3B8A: array[1..2] of Byte;      { never used; kept for the exe's layout }
  ObjectDrawn, ObjectSubX, ObjectColor: Byte; { this frame: the object was drawn; how and in what colour to draw it }
  Unread3B8F: Byte;                     { never used; kept for the exe's layout }
  Chains: array[0..3] of TChain;
  Eggs, BossX, BossY, BossDir: Integer;  { the eggs left to lay; the boss's place and way, for what flies round it }
  Unread3DC0: array[0..2] of Integer;   { cleared by the last boss's machine when its energy goes above ParamD
                                          (at its start); read by nothing }
  Unread3DC6: array[1..4] of Byte;      { never used; kept for the exe's layout }
  TargetX: Integer;                     { where the boss walks to lay }
  BoxLeft: Integer;                     { the player's part, set by PlayerBox }
  BoxTop: Integer;
  BoxRight: Integer;
  BoxBottom: Integer;

procedure Greetings;
function GameMenu: Integer;
function SlotMenu(Mode: Integer): Integer;
procedure DrawNumber(Dest, Width: Integer; Value: Word);
procedure ShowFace(Face: Word);
procedure ScrollFace(Rows, Face: Word);
procedure UpdateHud;
procedure DrawHud;
procedure PutSprite(Kind, X, Y, Frame: Integer; Mode, Color: Byte);
function Touches(Sprite, SX, SY, Frame, Kind, X, Y: Integer): Boolean;
function Collide(Sprite, SX, SY, Frame, Kind, X, Y: Integer): Boolean;
procedure PlayerBox;
function TouchesPlayer(Sprite, X, Y, Frame: Integer): Boolean;

const
  AmmoShown: Word = $D5;                { the ammunition shown }
  Unread076A: Word = $D5;               { never used; kept for the exe's layout }
  Unread076C: Word = $D5;               { never used; kept for the exe's layout }

implementation

uses JazzPlay, Joystick, Keyboard, Crt, Dos, JazzData, SndCard, JazzSfx, JazzVga, Cutscene, SaveLoad;

type
  { EventData's 64-byte records: JazzData's TEvent under another name and with the same field names, but with
    ShortInt for ENextX, ENextY, EPartX and EPartY where TEvent has Byte: the sums here are signed, as in the exe }
  TSignedEvent = record
    EFireX, EFireY: Byte;               { not read here }
    ENext: Byte;                        { the event drawn with this one; 0: none }
    ENextX, ENextY: ShortInt;           { where that one goes }
    EHeight, EFrames: Byte;
    EParts: array[0..18] of Byte;       { each frame's sprite; $FF: none }
    EPartX, EPartY: array[0..18] of ShortInt
  end;
  TSignedEvents = array[0..128] of TSignedEvent;

{ 4:1A1D. Puts the view back from the third page (the view without sprites, from DrawOffset + $7578) onto the page
  being drawn, through the latches, in two pieces around the wrap; used to take a box or menu away. }
procedure RestoreView; near;
var
  Before, After: Integer;
begin
  EnableAllPlanes;
  SetLatchMode;
  Before := $804C - (DrawOffset + $3ABC);
  After := $3ABC - Before;
  if Before > 0 then
    Move(Mem[SegA000:DrawOffset + $7578], Mem[SegA000:PageStart], Before + 1);
  if After > 0 then
    Move(Mem[SegA000:$0AD5], Mem[SegA000:PageStart + 1 + Before], After);
  SetNormalMode
end;

{ 4:1AA8. Text S from X on row Row in the big font (each letter a compiled routine); Mode above 0 XORs it with the
  colour latched from video offset Mode + $51 (StartLevel puts those colours there). Other characters are spaces. }
procedure DrawText(X, Row, Mode: Integer; const S: String); near;
var
  Dest, RowBase, PX: Integer;
  I: Word;
  Glyph: Pointer;
  Code: Integer;
begin
  EnableAllPlanes;
  if Mode > 0 then
    asm
      mov dx,$3CE
      mov ax,$1803
      out dx,ax
      mov ax,$3F00
      out dx,ax
      mov ax,$F08
      out dx,ax
      mov es,SegA000
      mov di,Mode
      mov al,es:[di+$51]
    end;
  RowBase := PageStart + RowTable[Row];
  PX := X + ViewPixelX and 3;
  for I := 1 to Length(S) do
  begin
    case S[I] of
      'A'..'Z': Code := Ord(S[I]) - $41 + 1;
      'a'..'z': Code := Ord(S[I]) + $1A - $61 + 1;
      '0'..'9': Code := Ord(S[I]) + $34 - $30 + 1;
    else
      Code := 0;
      Inc(PX, CharWidths[0]);
      Continue
    end;
    asm
      and Code,$7F                      { an AND in place, as in the exe; Code is at most $3E here, so it
                                          changes nothing }
    end;
    Glyph := Glyphs[Code];
    if Glyph <> nil then
    begin
      Dest := PX shr 2 + RowBase;
      asm
        push ds
        mov ds,SegA000
        mov si,Dest
        add si,$80
        mov dx,$3C5
        mov cx,PX
        and cx,3
        mov ax,$11
        rol ax,cl
        out dx,al
        call Glyph
        pop ds
      end;
      Inc(PX, CharWidths[Code])
    end
  end;
  if Mode > 0 then
    asm
      mov dx,$3CE
      mov ax,3
      out dx,ax
      mov ax,$FF08
      out dx,ax
    end;
  TextEndX := PX
end;

{ 4:1C0E. Fills a box (X in pixels, four at a time). }
procedure FillBox(Left, Top, Right, Bottom: Word; Color: Byte); near; assembler;
asm
  mov es,SegA000
  mov ax,Top
  shl ax,2
  mov di,ax
  shl ax,2
  add di,ax
  shl ax,2
  add di,ax
  add di,PageStart
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
  mov ax,Left
  shr ax,2
  add di,ax
  mov bx,Right
  sub bx,Left
  shr bx,2
  mov al,Color
  mov dx,Bottom
  sub dx,Top
@row:
  mov cx,bx
  rep stosb
  add di,$54
  sub di,bx
  dec dx
  jne @row
end;

{ 4:1C5C. A box's frame: Light on the left and top, Dark on the right and bottom. }
procedure DrawFrame(Left, Top, Right, Bottom: Word; Light, Dark: Byte); near; assembler;
asm
  mov es,SegA000
  mov ax,Top
  shl ax,2
  mov di,ax
  shl ax,2
  add di,ax
  shl ax,2
  add di,ax
  add di,PageStart
  mov si,di
  mov dx,$3C4
  mov al,2
  out dx,al
  inc dx
  mov cx,Left
  and cx,3
  mov al,1
  shl al,cl
  out dx,al
  mov cx,Bottom
  sub cx,Top
  mov bx,cx
  mov di,si
  mov ax,Left
  shr ax,2
  add di,ax
  mov al,Light
@leftEdge:
  mov byte ptr es:[di],al
  add di,$54
  dec cx
  jne @leftEdge
  mov cx,Right
  and cx,3
  mov al,1
  shl al,cl
  out dx,al
  mov cx,bx
  mov di,si
  mov ax,Right
  shr ax,2
  add di,ax
  mov al,Dark
@rightEdge:
  mov byte ptr es:[di],al
  add di,$54
  dec cx
  jne @rightEdge
  mov di,si
  mov ax,Left
  shr ax,2
  add di,ax
  mov si,Right
  sub si,Left
  inc si
  mov cx,Left
  and cx,3
  mov al,$11
  rol al,cl
  mov bl,Light
  push dx
  mov dl,bl
  sub dl,Dark
  jns @topLine
  out dx,al
  mov byte ptr es:[di],1
  rol al,1
  adc di,0
  dec si
  je @bottomLine
@topLine:
  pop dx
@topPixel:
  out dx,al
  mov byte ptr es:[di],bl
  rol al,1
  adc di,0
  dec si
  jne @topPixel
@bottomLine:
  mov si,Right
  sub si,Left
  inc si
  mov ax,Bottom
  shl ax,2
  mov di,ax
  shl ax,2
  add di,ax
  shl ax,2
  add di,ax
  add di,PageStart
  mov ax,Left
  shr ax,2
  add di,ax
  mov cx,Left
  and cx,3
  mov al,$11
  rol al,cl
  mov bl,Dark
  jmp @bottomPixel
@nextBottom:
  rol al,1
  adc di,0
@bottomPixel:
  out dx,al
  mov byte ptr es:[di],bl
  dec si
  jne @nextBottom
  mov dl,Light
  sub bl,dl
  jns @done
  mov byte ptr es:[di],1
@done:
end;

{ 4:1D61. A box opens from its middle, then gets its double frame. }
procedure OpenBox(Left, Top, Right, Bottom: Integer); near;
var
  Count, L, T, R, B: Integer;
  Shift: Byte;
begin
  Shift := ViewPixelX and 3;
  Inc(Left, Shift);
  Inc(Right, Shift);
  L := (Right - Left) shr 1 + Left;
  T := (Bottom - Top) shr 1 + Top;
  R := L + 1;
  B := T + 1;
  Count := 0;
  repeat
    DrawFrame(L, T, R, B, $1F, $1F);
    if L > Left then
      Dec(L);
    if T > Top then
      Dec(T);
    if R < Right then
      Inc(R);
    if B < Bottom then
      Inc(B);
    Inc(Count);
    if Count and 3 = 0 then
      WaitRetrace
  until (L = Left) and (R = Right) and (T = Top) and (B = Bottom);
  DrawFrame(Left, Top, Right, Bottom, $D, $F);
  DrawFrame(Left + 4, Top + $15, Right - 4, Bottom - 4, $F, $D)
end;

{ 4:1E58. Waits for a menu key or joystick move: 1 or -1 down or up, $B or -$B right or left, $457 fire, Space or
  Enter, -$457 Escape. }
function ReadInput: Integer; near;
var
  Value: Integer;
begin
  Value := 0;
  repeat
    if JoystickOn = 1 then
    begin
      ReadJoystick;
      if (JoyY = 1) and (LastJoyY <> 1) then
      begin
        Value := 1;
        LastJoyY := 1
      end
      else if (JoyY = -1) and (LastJoyY <> -1) then
      begin
        Value := -1;
        LastJoyY := -1
      end
      else if JoyY = 0 then
        LastJoyY := 0;
      if (JoyX = 1) and (LastJoyX <> 1) then
      begin
        Value := $B;
        LastJoyX := 1
      end
      else if (JoyX = -1) and (LastJoyX <> -1) then
      begin
        Value := -$B;
        LastJoyX := -1
      end
      else if JoyX = 0 then
        LastJoyX := 0;
      if JoyButton then
        Value := $457
    end;
    if Keys[$4D] then
    begin
      Value := $B;
      Keys[$4D] := False
    end
    else if Keys[$4B] then
    begin
      Value := -$B;
      Keys[$4B] := False
    end
    else if Keys[$50] then
    begin
      Value := 1;
      Keys[$50] := False
    end
    else if Keys[$48] then
    begin
      Value := -1;
      Keys[$48] := False
    end
    else if Keys[$39] or Keys[$1C] then
    begin
      Value := $457;
      Keys[$39] := False;
      Keys[$1C] := False
    end;
    if Keys[$01] then
    begin
      Value := -$457;
      Keys[$01] := False
    end
  until Value <> 0;
  ReadInput := Value
end;

{ 4:1F90. A volume bar of Length pixels at Dest, copied into the eight rows below. }
procedure DrawBar(Dest, Length: Word); near; assembler;
asm
  push ds
  mov dx,$3CE
  mov ax,$4005
  out dx,ax
  cld
  mov di,Dest
  add di,PageStart
  mov Dest,di
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
  inc dx
  mov cx,4
  mov ax,SegA000
  mov es,ax
  mov ds,ax
  mov ax,$1F1F
  rep stosw
  sub di,8
  mov cl,$10
  mov si,Length
  xor al,al
  and si,si
  jle @copyRows
  mov bl,1
  or al,bl
@nextPixel:
  shl bl,1
  cmp bl,$10
  jne @addPixel
  out dx,al
  xor al,al
  mov bl,1
  mov byte ptr es:[di],cl
  inc di
@addPixel:
  or al,bl
  dec si
  jne @nextPixel
  xor al,bl
  out dx,al
  mov byte ptr es:[di],cl
@copyRows:
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
  mov dx,$3CE
  mov ax,$4105
  out dx,ax
  mov cx,8
  mov si,Dest
  mov di,si
  add di,$54
  rep movsb
  mov dx,7
@copyRow:
  mov cx,8
  sub si,cx
  add di,$4C
  rep movsb
  dec dx
  jne @copyRow
  mov dx,$3CE
  mov ax,$4005
  out dx,ax
  pop ds
end;

{ 4:20A7. The greetings box ('arjan greetz'). }
procedure Greetings;
begin
  OpenBox($14, $1E, $A8, $9C);
  DrawText($1E, $1F, 0, 'arjan greetz:');
  DrawText($1E, $41, 2, 'SILENTS PC    ID');
  DrawText($1E, $4B, 2, 'LORD C   MICHIEL');
  DrawText($1E, $55, 2, 'FC   WITAN   OC');
  DrawText($1E, $5F, 2, 'SP  PU   WREAM');
  DrawText($1E, $69, 2, 'MR BROWN DEATH ');
  DrawText($1E, $73, 2, 'JAMES  LARS DCE');
  DrawText($1E, $7D, 2, 'TRAN  FAKER MRF');
  DrawText($1E, $87, 0, 'SEE YA');
  WaitKey;
  RestoreView
end;

{ 4:21EE. The menu Esc opens during play; returns the line chosen (0 continue, 1 save, 2 load, 7 quit). }
function GameMenu: Integer;
var
  Key, Hi, Sel: Integer;
begin
  NoSound;
  SavedTicks := TicksLeft;
  SavedTime := TimeLeft;
  OpenBox($14, $14, $A8, $92);
  DrawText($1E, $15, 0, 'esc pressed');
  Sel := 0;
  while True do
  begin
    Hi := Byte(Sel = 0);
    DrawText($1E, $2D, Hi, 'CONTINUE GAME');
    Hi := Byte(Sel = 1);
    DrawText($1E, $39, Hi, 'SAVE GAME');
    Hi := Byte(Sel = 2);
    DrawText($1E, $45, Hi, 'LOAD GAME');
    Hi := Byte(Sel = 5);
    if SlowMotion then
    begin
      FillBox($82, $69, $A6, $75, $1F);
      DrawText($1E, $69, Hi, 'SLOW MOTION ON')
    end
    else
    begin
      FillBox($82, $69, $A6, $75, $1F);
      DrawText($1E, $69, Hi, 'SLOW MOTION OFF')
    end;
    Hi := Byte(Sel = 6);
    FillBox($1E, $75, $90, $81, $1F);
    case Detail of
      1: DrawText($1E, $75, Hi, 'MEDIUM DETAIL');
      2: DrawText($1E, $75, Hi, 'HIGH DETAIL');
    else
      Detail := 0;
      DrawText($1E, $75, Hi, 'LOW DETAIL')
    end;
    Hi := Byte(Sel = 7);
    DrawText($1E, $81, Hi, 'QUIT GAME');
    if SpeakerOnly then
    begin
      Hi := Byte(Sel = 3);
      DrawText($1E, $51, Hi, 'MUSIC');
      Hi := Byte(Sel = 4);
      FillBox($6E, $5D, $90, $69, $1F);
      if SpeakerEnabled > 0 then
        DrawText($1E, $5D, Hi, 'SOUND FX ON')
      else
        DrawText($1E, $5D, Hi, 'SOUND FX OFF')
    end
    else if SoundOn then
    begin
      Hi := Byte(Sel = 3);
      DrawText($1E, $51, Hi, 'MUSIC');
      DrawBar($1B08, MusicLevel shr 3);
      Hi := Byte(Sel = 4);
      DrawText($1E, $5D, Hi, 'SOUND FX');
      DrawBar($1EF8, EffectLevel shr 3)
    end
    else
    begin
      Hi := Byte(Sel = 3);
      DrawText($1E, $51, Hi, 'MUSIC OFF');
      DrawBar($1B08, MusicLevel shr 3);
      Hi := Byte(Sel = 4);
      DrawText($1E, $5D, Hi, 'SOUND FX OFF')
    end;
    Key := ReadInput;
    RetraceClick;
    if (Key = $457) and (Sel in [0..2, 7]) then
      Break
    else if Key = -$457 then
    begin
      PlayEffect(10);
      RetraceClick;
      Sel := 0;
      Break
    end
    else if Key <= -$B then
    begin
      if Sel = 5 then
        SlowMotion := SlowMotion = False;
      if Sel = 6 then
        if Detail = 0 then
          Detail := 2
        else
          Dec(Detail);
      if SpeakerOnly and (Sel = 4) then
      begin
        if SpeakerEnabled = 0 then
          SpeakerEnabled := 1
        else
          SpeakerEnabled := 0
      end
      else if SoundOn and not SpeakerOnly and (Sel in [3..4]) then
      begin
        PlayEffect($1B);
        if Sel = 3 then
        begin
          Keys[$0C] := True;
          AdjustVolume;
          AdjustVolume;
          Keys[$0C] := False;
          DrawBar($1B08, MusicLevel shr 3)
        end
        else if Sel = 4 then
        begin
          Keys[$1A] := True;
          AdjustVolume;
          AdjustVolume;
          Keys[$1A] := False;
          DrawBar($1EF8, EffectLevel shr 3)
        end
      end
    end
    else if Key >= $B then
    begin
      if Sel = 5 then
        SlowMotion := SlowMotion = False;
      if Sel = 6 then
      begin
        Inc(Detail);
        if Detail > 2 then
          Detail := 0
      end;
      if SpeakerOnly and (Sel = 4) then
      begin
        if SpeakerEnabled = 0 then
          SpeakerEnabled := 1
        else
          SpeakerEnabled := 0
      end
      else if SoundOn and not SpeakerOnly and (Sel in [3..4]) then
      begin
        PlayEffect($1B);
        if Sel = 3 then
        begin
          Keys[$0D] := True;
          AdjustVolume;
          AdjustVolume;
          Keys[$0D] := False;
          DrawBar($1B08, MusicLevel shr 3)
        end
        else if Sel = 4 then
        begin
          Keys[$1B] := True;
          AdjustVolume;
          AdjustVolume;
          Keys[$1B] := False;
          DrawBar($1EF8, EffectLevel shr 3)
        end
      end
    end
    else
    begin
      PlayEffect($1B);
      RetraceClick;
      Inc(Sel, Key);
      if Sel < 0 then
        Sel := 7
      else if Sel > 7 then
        Sel := 0
    end
  end;
  RestoreView;
  TicksLeft := SavedTicks;
  TimeLeft := SavedTime;
  GameMenu := Sel
end;

{ 4:2769. The save or load menu (Mode 1 saves): the four slots' names from the SAVE.? files; returns the slot
  chosen, or -1. }
function SlotMenu(Mode: Integer): Integer;
var
  J, I, Key, Hi, Sel: Integer;
  Names: array[0..3] of String[20];
  SR: SearchRec;
  F: File;
  S: String;
  Escaped, Done: Boolean;
  Ch: Char;
  Phase, Unused: Integer;

  { 4:2681. The blinking cursor after the name being typed. }
  procedure Cursor; near;
  begin
    WaitRetrace;
    WaitRetrace;
    DrawFrame(4 - Phase + TextEndX, Sel * 12 + $42 + (4 - Phase), TextEndX + 4 + Phase, Sel * 12 + $42 + 5 + Phase,
      $E, $E);
    Phase := (Phase + 1) mod 5;
    DrawFrame(4 - Phase + TextEndX, Sel * 12 + $42 + (4 - Phase), TextEndX + 4 + Phase, Sel * 12 + $42 + 5 + Phase,
      0, 0)
  end;

begin
  NoSound;
  SavedTicks := TicksLeft;
  SavedTime := TimeLeft;
  FindFirst(SavePath + 'SAVE.?', $20, SR);
  for I := 0 to 3 do
    Names[I] := 'EMPTY';
  while DosError = 0 do
  begin
    I := Ord(SR.Name[6]) - $30;
    if I <= 3 then                      { not checked below 0: SAVE.! writes outside Names, as in the exe }
    begin
      Assign(F, SavePath + SR.Name);
      Reset(F, 1);
      BlockRead(F, Names[I][1], 16);
      Names[I][0] := #16;
      BlockRead(F, Ch, 1);                { the name must be followed by $1A and hold only capitals, digits and
                                            spaces }
      Close(F);
      Key := 0;
      if Ch <> #$1A then
        Key := 1
      else
        for J := 1 to 16 do
          if not (Names[I][J] in [' ', '0'..'9', 'A'..'Z']) then
          begin
            Key := 1;
            Break
          end;
      if (IOResult <> 0) or (Key <> 0) then
        Names[I] := 'EMPTY'
      else
        while Names[I][Length(Names[I])] = ' ' do
          Delete(Names[I], Length(Names[I]), 1)
    end;
    FindNext(SR)
  end;
  OpenBox($28, $28, $118, $8C);
  if Mode = 1 then
    DrawText($32, $29, 0, 'save game')
  else
    DrawText($32, $29, 0, 'load game');
  Sel := 0;
  while True do
  begin
    for I := 0 to 3 do
    begin
      Hi := Byte(Sel = I);
      DrawText($3C, I * 12 + $41, Hi, Names[I])
    end;
    if Sel = 4 then
      Hi := 1
    else
      Hi := 0;
    DrawText($32, $76, Hi, 'QUIT BACK TO GAME');
    Key := ReadInput;
    RetraceClick;
    if Key = $457 then
    begin
      if Sel = 4 then
        Break
      else if Mode = 1 then
      begin
        S := Names[Sel];
        if S = 'EMPTY' then
          S := '';
        Done := False;
        Escaped := False;
        Typing := True;
        Phase := 0;
        repeat
          FillBox($34, Sel * 12 + $41, $116, Sel * 12 + $4C, $E);
          DrawText($3C, Sel * 12 + $41, 2, S);
          repeat
            Cursor
          until KeyPressed;
          PlayEffect($1B);
          RetraceClick;
          Ch := ReadKey;
          if (Ch = #0) and KeyPressed then
            Ch := ReadKey
          else
            case Ch of
              ' ', '0'..'9', 'a'..'z', 'A'..'Z':
                if S[0] < #16 then
                  S := S + UpCase(Ch);
              #8:
                if S[0] > #0 then
                  Delete(S, Length(S), 1);
              #13:
                begin
                  Names[Sel] := S;
                  Done := True
                end;
              #27: Escaped := True
            end
        until Done or Escaped;
        PlayEffect(10);
        Typing := False;
        FillBox($34, Sel * 12 + $41, $116, Sel * 12 + $4C, $1F);
        DrawText($3C, Sel * 12 + $41, 1, Names[Sel]);
        if Done then
        begin
          SaveGame(Sel, S);
          Break
        end
      end
      else if Names[Sel] <> 'EMPTY' then
        Break
    end
    else if Key = -$457 then
    begin
      Sel := -1;
      Break
    end
    else
    begin
      Inc(Sel, Key);
      if Sel < 0 then
        Sel := 4
      else if Sel > 4 then
        Sel := 0
    end
  end;
  if Sel = 4 then
    Sel := -1;
  TicksLeft := SavedTicks;
  TimeLeft := SavedTime;
  RestoreView;
  SlotMenu := Sel
end;

{ 4:2BFF. Digit Digit (two bytes by seven rows, kept in video memory after $FF3F) to Dest of the panel. }
procedure DrawDigit(Dest, Digit: Word); near; assembler;
asm
  mov dx,ds
  mov si,Digit
  shl si,4
  add si,$FF3F
  mov di,Dest
  mov ax,SegA000
  mov es,ax
  mov ds,ax
  movsb
  movsb
  add di,$52
  movsb
  movsb
  add di,$52
  movsb
  movsb
  add di,$52
  movsb
  movsb
  add di,$52
  movsb
  movsb
  add di,$52
  movsb
  movsb
  add di,$52
  movsb
  movsb
  add di,$52
  mov ds,dx
end;

{ 4:2C41. Value in Width digits from Dest; blanks show as 0. }
procedure DrawNumber(Dest, Width: Integer; Value: Word);
var
  I: Integer;
  S: String[8];
begin
  Str(Value:Width, S);
  for I := 1 to Width do
  begin
    if S[I] in ['1'..'9'] then
      DrawDigit(Dest, Ord(S[I]) - $30)
    else
      DrawDigit(Dest, 0);
    Inc(Dest, 2)
  end
end;

{ 4:2CAB. As DrawNumber, for the score. }
procedure DrawLong(Dest, Width: Integer; Value: LongInt); near;
var
  I: Integer;
  S: String[8];
begin
  Str(Value:Width, S);
  for I := 1 to Width do
  begin
    if S[I] in ['1'..'9'] then
      DrawDigit(Dest, Ord(S[I]) - $30)
    else
      DrawDigit(Dest, 0);
    Inc(Dest, 2)
  end
end;

{ 4:2D14. Clears two digits' place at Dest with the panel's colour (latched from $A000:51). }
procedure ClearDigits(Dest: Word); near; assembler;
asm
  mov ax,SegA000
  mov es,ax
  mov di,Dest
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
  xor ax,ax
  mov al,byte ptr es:[$51]
  mov word ptr es:[di],ax
  mov word ptr es:[di+$54],ax
  mov word ptr es:[di+$A8],ax
  mov word ptr es:[di+$FC],ax
  mov word ptr es:[di+$150],ax
  mov word ptr es:[di+$1A4],ax
  mov word ptr es:[di+$1F8],ax
end;

{ 4:2D50, 2E6B and 2F79: the health bar for the three difficulties; colour and length follow PlayerHealth, the
  bar (ShownHealth) moves one step a call toward it and is copied into the six rows below. Health is never read. }
procedure HealthBar0; near; assembler;
var
  Unused, Color, Health: Integer;
asm
  mov cx,PlayerHealth
  mov Health,cx
  cmp cx,$20
  jl @tier2
  mov cx,$18
  mov si,$3F
  jmp @step
@tier2:
  cmp cx,$18
  jl @tier3
  mov cx,$11
  mov si,$32
  jmp @step
@tier3:
  cmp cx,$10
  jl @tier4
  mov cx,$50
  mov si,$25
  jmp @step
@tier4:
  cmp cx,8
  jl @flash
  mov cx,$20
  mov si,$14
  jmp @step
@flash:
  cmp cx,0
  js @noHealth
  mov cx,FrameCount
  and cx,$F
  add cx,$20
  mov si,$A
  jmp @step
@noHealth:
  xor si,si
  mov cx,0
@step:
  mov Color,cx
  mov ax,ShownHealth
  cmp ax,si
  jle @atOrBelow
  dec ShownHealth
  mov si,ShownHealth
  jmp @draw
@atOrBelow:
  jl @grow
  cmp si,$A
  je @draw
  jmp @done
@grow:
  inc ShownHealth
  mov si,ShownHealth
@draw:
  push ds
  mov dx,$3CE
  mov ax,$4005
  out dx,ax
  mov di,$695
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
  inc dx
  mov cx,8
  mov ax,SegA000
  mov es,ax
  mov ds,ax
  mov ax,$1F1F
  rep stosw
  sub di,$10
  mov cx,Color
  and si,si
  jle @copyRows
  mov bl,1
  or al,bl
@nextPixel:
  shl bl,1
  cmp bl,$10
  jne @addPixel
  out dx,al
  xor al,al
  mov bl,1
  mov byte ptr es:[di],cl
  inc di
@addPixel:
  or al,bl
  dec si
  jne @nextPixel
  xor al,bl
  out dx,al
  mov byte ptr es:[di],cl
@copyRows:
  mov al,$F
  out dx,al
  mov dx,$3CE
  mov ax,$4105
  out dx,ax
  mov cx,$10
  mov si,$695
  mov di,$6E9
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$73D
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$791
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$7E5
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$839
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$88D
  rep movsb
  mov dx,$3CE
  mov ax,$4005
  out dx,ax
  pop ds
@done:
end;

procedure HealthBar1; near; assembler;
var
  Unused, Color, Health: Integer;
asm
  mov cx,PlayerHealth
  mov Health,cx
  cmp cx,$18
  jl @tier2
  mov cx,$18
  mov si,$3F
  jmp @step
@tier2:
  cmp cx,$10
  jl @tier3
  mov cx,$11
  mov si,$2F
  jmp @step
@tier3:
  cmp cx,8
  jl @flash
  mov cx,$50
  mov si,$1F
  jmp @step
@flash:
  cmp cx,0
  js @noHealth
  mov cx,FrameCount
  and cx,$F
  add cx,$20
  mov si,$F
  jmp @step
@noHealth:
  xor si,si
  mov cx,0
@step:
  mov Color,cx
  mov ax,ShownHealth
  cmp ax,si
  jle @atOrBelow
  dec ShownHealth
  mov si,ShownHealth
  jmp @draw
@atOrBelow:
  jl @grow
  cmp si,$F
  je @draw
  jmp @done
@grow:
  inc ShownHealth
  mov si,ShownHealth
@draw:
  push ds
  mov dx,$3CE
  mov ax,$4005
  out dx,ax
  mov di,$695
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
  inc dx
  mov cx,8
  mov ax,SegA000
  mov es,ax
  mov ds,ax
  mov ax,$1F1F
  rep stosw
  sub di,$10
  mov cx,Color
  and si,si
  jle @copyRows
  mov bl,1
  or al,bl
@nextPixel:
  shl bl,1
  cmp bl,$10
  jne @addPixel
  out dx,al
  xor al,al
  mov bl,1
  mov byte ptr es:[di],cl
  inc di
@addPixel:
  or al,bl
  dec si
  jne @nextPixel
  xor al,bl
  out dx,al
  mov byte ptr es:[di],cl
@copyRows:
  mov al,$F
  out dx,al
  mov dx,$3CE
  mov ax,$4105
  out dx,ax
  mov cx,$10
  mov si,$695
  mov di,$6E9
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$73D
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$791
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$7E5
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$839
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$88D
  rep movsb
  mov dx,$3CE
  mov ax,$4005
  out dx,ax
  pop ds
@done:
end;

procedure HealthBar2; near; assembler;
var
  Unused, Color, Health: Integer;
asm
  mov cx,PlayerHealth
  mov Health,cx
  cmp cx,$10
  jl @tier2
  mov cx,$18
  mov si,$3F
  jmp @step
@tier2:
  cmp cx,8
  jl @flash
  mov cx,$11
  mov si,$2A
  jmp @step
@flash:
  cmp cx,0
  js @noHealth
  mov cx,FrameCount
  and cx,$F
  add cx,$20
  mov si,$15
  jmp @step
@noHealth:
  xor si,si
  mov cx,0
@step:
  mov Color,cx
  mov ax,ShownHealth
  cmp ax,si
  jle @atOrBelow
  dec ShownHealth
  mov si,ShownHealth
  jmp @draw
@atOrBelow:
  jl @grow
  cmp si,$15
  je @draw
  jmp @done
@grow:
  inc ShownHealth
  mov si,ShownHealth
@draw:
  push ds
  mov dx,$3CE
  mov ax,$4005
  out dx,ax
  mov di,$695
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
  inc dx
  mov cx,8
  mov ax,SegA000
  mov es,ax
  mov ds,ax
  mov ax,$1F1F
  rep stosw
  sub di,$10
  mov cx,Color
  and si,si
  jle @copyRows
  mov bl,1
  or al,bl
@nextPixel:
  shl bl,1
  cmp bl,$10
  jne @addPixel
  out dx,al
  xor al,al
  mov bl,1
  mov byte ptr es:[di],cl
  inc di
@addPixel:
  or al,bl
  dec si
  jne @nextPixel
  xor al,bl
  out dx,al
  mov byte ptr es:[di],cl
@copyRows:
  mov al,$F
  out dx,al
  mov dx,$3CE
  mov ax,$4105
  out dx,ax
  mov cx,$10
  mov si,$695
  mov di,$6E9
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$73D
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$791
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$7E5
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$839
  rep movsb
  mov cx,$10
  sub si,cx
  mov di,$88D
  rep movsb
  mov dx,$3CE
  mov ax,$4005
  out dx,ax
  pop ds
@done:
end;

{ 4:307A. The face's static while it changes: patterns from A (planes 0 and 1) and B (planes 2 and 3), XORed with
  the colour latched from video offset $50. }
procedure FillFace(A, B: Word); near; assembler;
var
  Unused: Word;
asm
  push ds
  mov ds,SegA000
  mov dx,$3CE
  mov ax,$4005
  out dx,ax
  mov ax,$1803
  out dx,ax
  mov ax,$3F00
  out dx,ax
  mov ax,$F08
  out dx,ax
  mov di,$13A
  mov cx,$1A
  mov dx,$3C5
  mov al,[$50]
  mov al,3
  out dx,al
  mov ax,A
  add ax,$100
  mov si,ax
@lowPlanesRow:
  mov word ptr [di],ax
  add ax,si
  mov word ptr [di+2],ax
  add ax,si
  mov word ptr [di+4],ax
  add ax,si
  mov word ptr [di+6],ax
  add ax,si
  mov word ptr [di+8],ax
  add ax,si
  mov word ptr [di+$A],ax
  add ax,si
  mov word ptr [di+$C],ax
  add ax,si
  mov word ptr [di+$E],ax
  add di,$54
  rol si,1
  dec cx
  jne @lowPlanesRow
  mov al,$C
  out dx,al
  mov di,$13A
  mov cx,$1A
  mov ax,B
  add ax,$100
  mov si,ax
@highPlanesRow:
  mov word ptr [di],ax
  add ax,si
  mov word ptr [di+2],ax
  add ax,si
  mov word ptr [di+4],ax
  add ax,si
  mov word ptr [di+6],ax
  add ax,si
  mov word ptr [di+8],ax
  add ax,si
  mov word ptr [di+$A],ax
  add ax,si
  mov word ptr [di+$C],ax
  add ax,si
  mov word ptr [di+$E],ax
  add di,$54
  rol si,1
  dec cx
  jne @highPlanesRow
  mov dx,$3CE
  mov ax,3
  out dx,ax
  mov ax,$4005
  out dx,ax
  mov ax,$FF08
  out dx,ax
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
  pop ds
end;

{ 4:3133. Face Face (2048 bytes each at FacePics^) into the panel, four planes of 26 rows. }
procedure ShowFace(Face: Word); assembler;
var
  Source: Word;
asm
  push ds
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
  mov ax,SegA000
  mov es,ax
  mov dx,$3CE
  mov ax,$4005
  out dx,ax
  mov ax,Face
  shl ax,$B
  lds si,FacePics
  add si,ax
  mov Source,si
  mov bx,$13A
  mov cx,$1A
  mov dx,$3C5
@row:
  mov si,Source
  mov al,1
  out dx,al
  mov di,bx
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  inc al
  out dx,al
  mov di,bx
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  shl al,1
  out dx,al
  mov di,bx
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  shl al,1
  out dx,al
  mov di,bx
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  add bx,$54
  add Source,$40
  dec cx
  jne @row
  pop ds
  mov ax,Face
  mov ShownFace,al
end;

{ 4:31CF. One step of face Face sliding down into place: rows 0 to Rows - 1 move down one row, and the face's row
  25 - Rows comes in at the top. }
procedure ScrollFace(Rows, Face: Word); assembler;
var
  Unused: Word;
asm
  push ds
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
  mov ax,SegA000
  mov es,ax
  cmp Rows,0
  je @newRow
  mov ds,ax
  mov dx,$3CE
  mov ax,$5905
  out dx,ax
  mov di,$13A
  mov ax,Rows
  mov cx,$54
  mul cx
  add di,ax
  mov si,di
  sub si,$54
  mov cx,Rows
@moveRow:
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  sub di,$64
  sub si,$64
  dec cx
  jne @moveRow
  pop ds
  push ds
@newRow:
  mov dx,$3CE
  mov ax,$4005
  out dx,ax
  mov ax,Face
  shl ax,$B
  mov cx,$19
  sub cx,Rows
  shl cx,6
  add ax,cx
  lds si,FacePics
  add si,ax
  mov dx,$3C5
  mov al,1
  out dx,al
  mov di,$13A
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  inc al
  out dx,al
  mov di,$13A
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  shl al,1
  out dx,al
  mov di,$13A
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  shl al,1
  out dx,al
  mov di,$13A
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  pop ds
end;

{ 4:329D. Each frame: the time, lives, score (counted toward the real one), ammunition, face and health bar. }
procedure UpdateHud;
var
  Unused1, Unused2, Unused3, Unused4: Integer;
begin
  SetLatchMode;
  EnableAllPlanes;
  if (TallyStage = 0) and (RespawnTime = 0) then
  begin
    if TimeLeft > 0 then                { tenths of a second }
      DrawNumber($21B, 1, TicksLeft div 7);
    if ShownTime <> TimeLeft then
    begin
      if TimeLeft > $257 then
        TimeLeft := $257;
      if TimeLeft < 0 then
      begin
        DrawNumber($213, 1, 0);
        DrawNumber($216, 2, 0)
      end
      else
      begin
        DrawNumber($213, 1, TimeLeft div 60);
        DrawNumber($216, 2, TimeLeft mod 60)
      end;
      ShownTime := TimeLeft
    end
  end;
  if ShownLives <> LivesLeft then
  begin
    if LivesLeft <= 0 then
      DrawNumber($6AB, 2, 0)
    else
      DrawNumber($6AB, 2, LivesLeft);
    ShownLives := LivesLeft
  end;
  if ShownScore > GameScore then
  begin
    if ShownScore + 10 > GameScore then  { always true here: it falls by 10, then counts back up }
      Dec(ShownScore, 10)
    else
      Dec(ShownScore);
    DrawLong($1FD, 7, ShownScore)
  end
  else if OddFrame then
    if ShownScore < GameScore then
    begin
      if ShownScore + 50 < GameScore then
        Inc(ShownScore, 50)
      else
        Inc(ShownScore);
      DrawLong($1FD, 7, ShownScore);
      if SpeakerOnly and (SpeakerEnabled > 0) then
        Sound(100)
    end;
  if ArmedWeapon = 0 then
  begin
    DrawDigit($6C8, 10);
    DrawDigit($6CA, 11);
    ClearDigits($6CC);
    AmmoShown := 0
  end
  else if Ammo[ArmedWeapon] <> AmmoShown then
  begin
    if Ammo[ArmedWeapon] > $3E7 then
      Ammo[ArmedWeapon] := $3E7;
    if Ammo[ArmedWeapon] > AmmoShown then
    begin
      Inc(AmmoShown);
      if Ammo[ArmedWeapon] > AmmoShown then
        Inc(AmmoShown)
    end
    else if Ammo[ArmedWeapon] < AmmoShown then
    begin
      Dec(AmmoShown);
      if Ammo[ArmedWeapon] < AmmoShown then
        Dec(AmmoShown)
    end;
    DrawNumber($6C8, 3, AmmoShown)
  end;
  if ShownFace > $F1 then
  begin
    Dec(ShownFace);
    if (FaceStep < $1A) or (ShownFace <= $F1) then
    begin
      ShowFace(ArmedWeapon);
      ShownFace := ArmedWeapon;
      FaceStep := $1A
    end
    else
      FillFace(Random($3F80), Random($4E20))
  end
  else if FaceStep = -1 then
  begin
    FillFace(Random($3F80), Random($4E20));
    ShownFace := $FF;
    FaceStep := $1E
  end
  else if (ShownFace = ArmedWeapon) and (FaceStep < $1A) then
  begin
    ScrollFace(FaceStep, ArmedWeapon);
    Inc(FaceStep);
    ShownFace := ArmedWeapon
  end
  else if (ArmedWeapon <> ShownFace) and (ShownFace <= $F1) then
  begin
    FaceStep := 0;
    ShownFace := ArmedWeapon
  end;
  if OddFrame then
    case Difficulty of
      0: HealthBar0;
      1: HealthBar1;
    else
      HealthBar2
    end;
  SetNormalMode
end;

{ 4:35FA. The whole panel, once. }
procedure DrawHud;
var
  Unused: Integer;
begin
  Unread3B88 := 0;
  Unread3B86 := 0;
  SetLatchMode;
  EnableAllPlanes;
  if TimeLeft > $257 then
    TimeLeft := $257;
  if TimeLeft < 0 then
  begin
    DrawNumber($213, 1, 0);
    DrawNumber($216, 2, 0)
  end
  else
  begin
    DrawNumber($213, 1, TimeLeft div 60);
    DrawNumber($216, 2, TimeLeft mod 60)
  end;
  ShownTime := TimeLeft;
  if LivesLeft <= 0 then
    DrawNumber($6AB, 2, 0)
  else
    DrawNumber($6AB, 2, LivesLeft);
  ShownLives := LivesLeft;
  DrawLong($1FD, 7, GameScore);
  ShownScore := GameScore;
  if ArmedWeapon = 0 then
  begin
    DrawDigit($6C8, 10);
    DrawDigit($6CA, 11);
    ClearDigits($6CC);
    AmmoShown := 0
  end
  else
  begin
    DrawNumber($6C8, 3, Ammo[ArmedWeapon]);
    AmmoShown := Ammo[ArmedWeapon]
  end;
  DrawNumber($6BA, 2, PlanetNumber);
  DrawNumber($6BF, 1, CurrentLevel + 1);
  ScrollFace(FaceStep, ArmedWeapon);
  Inc(FaceStep);
  ShownHealth := 0;
  case Difficulty of
    0: HealthBar0;
    1: HealthBar1;
  else
    HealthBar2
  end;
  SetNormalMode
end;

{ 4:3892. Puts the frame's sprite of event Kind, and of the events drawn with it, into the sparks. }
procedure PutSprite(Kind, X, Y, Frame: Integer; Mode, Color: Byte);
var
  Index, Count: Word;

  { 4:3756. Event Kind's sprite, then the event drawn with it }
  procedure PutPart; near;
  begin
    if (Kind < 0) or (Kind > $7F) then
      Exit;
    with TSignedEvents(EventData^)[Kind] do
    begin
      if EFrames = 0 then
        Exit;
      Index := Frame mod EFrames;
      with Sparks[SparkCount] do
        if EParts[Index] <> $FF then
        begin
          SKind := EParts[Index];
          SX := EPartX[Index] + X;
          SY := EPartY[Index] + Y;
          SMode := Mode;
          SColor := Color;
          Inc(SparkCount)
        end;
      if (ENext > 0) and (Count < 9) then
      begin
        Inc(Count);
        Kind := ENext;
        Inc(X, ENextX);
        Inc(Y, ENextY);
        PutPart
      end
    end
  end;

begin
  Count := 0;
  PutPart
end;

{ 4:39C5. True when a sprite of event Sprite (frame Frame, at SX, SY, with the events drawn with it) overlaps the
  box of sprite Kind at X, Y. }
function Touches(Sprite, SX, SY, Frame, Kind, X, Y: Integer): Boolean;
var
  Count: Word;
  Hit: Boolean;
  Right, Bottom: Integer;

  { 4:38A3. Event Sprite's sprite, then the event drawn with it }
  procedure TouchPart; near;
  var
    Index, Piece, Left, Top: Integer;
  begin
    if (Sprite < 0) or (Sprite > $80) then
      Exit;
    with TSignedEvents(EventData^)[Sprite] do
    begin
      Index := Frame mod EFrames;        { no check for EFrames = 0 as in PutPart: as in the exe }
      Piece := EParts[Index];
      if Piece <> $FF then
      begin
        Left := EPartX[Index] + SX + 1;
        Top := EPartY[Index] + SY;
        if (Right > Left) and (Left - 1 + Widths[Piece] > X) and (Bottom > Top) and (Heights[Piece] + Top > Y) then
        begin
          Hit := True;
          Exit
        end
      end;
      if (ENext > 0) and (Count < 9) then
      begin
        Inc(Count);
        Sprite := ENext;
        Inc(SX, ENextX);
        Inc(SY, ENextY);
        TouchPart
      end
    end
  end;

begin
  Hit := False;
  Count := 0;
  Right := Widths[Kind] + X;
  Bottom := Heights[Kind] + Y;
  TouchPart;
  Touches := Hit
end;

{ 4:3B1D. As Touches, but a part counts from its full left edge, and the box's right edge need only reach it. }
function Collide(Sprite, SX, SY, Frame, Kind, X, Y: Integer): Boolean;
var
  Count: Word;
  Hit: Boolean;
  Right, Bottom: Integer;

  { 4:3A01. As TouchPart }
  procedure CollidePart; near;
  var
    Index, Piece, Left, Top: Integer;
  begin
    if (Sprite < 0) or (Sprite > $80) then
      Exit;
    with TSignedEvents(EventData^)[Sprite] do
    begin
      Index := Frame mod EFrames;        { no check for EFrames = 0 as in PutPart: as in the exe }
      Piece := EParts[Index];
      if Piece <> $FF then
      begin
        Left := EPartX[Index] + SX;
        Top := EPartY[Index] + SY;
        if (Right >= Left) and (Widths[Piece] + Left > X) and (Bottom > Top) and (Heights[Piece] + Top > Y) then
        begin
          Hit := True;
          Exit
        end
      end;
      if (ENext > 0) and (Count < 9) then
      begin
        Inc(Count);
        Sprite := ENext;
        Inc(SX, ENextX);
        Inc(SY, ENextY);
        CollidePart
      end
    end
  end;

begin
  Hit := False;
  Count := 0;
  Right := Widths[Kind] + X;
  Bottom := Heights[Kind] + Y;
  CollidePart;
  Collide := Hit
end;

{ 4:3B59. The box of the player's part this frame, a pixel in from its left and right. }
procedure PlayerBox;
var
  Index: Word;
begin
  with TSignedEvents(EventData^)[PlayerSprite] do
  begin
    Index := PlayerFrame mod EFrames;    { no check for EFrames = 0 as in PutPart: as in the exe }
    BoxLeft := EPartX[Index] + PlayerX + 1;
    BoxRight := BoxLeft - 2 + Widths[EParts[Index]];
    BoxTop := EPartY[Index] + PlayerY;
    BoxBottom := Heights[EParts[Index]] + BoxTop
  end
end;

{ 4:3CF4. True when a sprite of event Sprite (with the events drawn with it) overlaps the player's box. }
function TouchesPlayer(Sprite, X, Y, Frame: Integer): Boolean;
var
  Count: Byte;
  Hit: Boolean;

  { 4:3BEB. As TouchPart, against the player's box }
  procedure PlayerPart; near;
  var
    Index, Piece, Left, Top: Integer;
  begin
    with TSignedEvents(EventData^)[Sprite] do
    begin
      Index := Frame mod EFrames;        { no check for EFrames = 0 as in PutPart: as in the exe }
      Piece := EParts[Index];
      if Piece <> $FF then
      begin
        Left := EPartX[Index] + X;
        Top := EPartY[Index] + Y;
        if (BoxRight > Left) and (Widths[Piece] + Left > BoxLeft) and (BoxBottom > Top) and
          (Heights[Piece] + Top > BoxTop) then
        begin
          Hit := True;
          Exit
        end
      end;
      if (ENext > 0) and (ENext < $81) and (Count < 9) then
      begin
        Inc(Count);
        Sprite := ENext;
        Inc(X, ENextX);
        Inc(Y, ENextY);
        PlayerPart
      end
    end
  end;

begin
  if (Sprite < 0) or (Sprite > $80) then
    TouchesPlayer := False
  else
  begin
    Count := 0;
    Hit := False;
    PlayerPart;
    TouchesPlayer := Hit
  end
end;

end.
