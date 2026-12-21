{ Joystick: Jazz Jackrabbit 1.3's joystick and recorded macros (JAZZ.EXE, 7:353F-38C5). Reconstructed from the
executable's code. }
unit Joystick;
{$F+,G+,S-,R-,I-}
interface

var
  JoystickOn: Byte;                     { 1: a joystick is there }
  RawX: Integer;                        { the axes' counts at the last reading }
  RawY: Integer;
  JoyX: Integer;                        { -1, 0 or 1 }
  JoyY: Integer;                        { -1, 0 or 1 }
  JoyCount: Integer;                    { the loops the last reading took }
  JoyLeft: Integer;                     { the limits (the setup's) past which JoyX and JoyY are -1 or 1 }
  JoyRight: Integer;
  JoyUp: Integer;
  JoyDown: Integer;
  Buttons: array[0..3] of Boolean;      { each button down at the last JoyButton }
  Macro: array[0..$3FF] of Byte;        { a recorded game: its controls, a byte a frame }
  MacroSlot: Integer;                   { the MACRO.n playing (n), being recorded (-n), or 0 }
  RecordSlot: Integer;                  { from the command line: record MACRO.n (0: just play); -1: none }
  MacroPos: Integer;                    { this frame's place in Macro }

procedure LoadMacro(var Slot: Integer);
procedure SaveMacro(Slot: Integer);
procedure ReadJoystick;
function JoyBit(Mask: Byte): Boolean;
function JoyButton: Boolean;
function DetectJoystick: Byte;

implementation
uses Crt, JazzData;

{ 7:3546. Reads MACRO.n (Slot -1 when it cannot). Two bytes are read into Difficulty and written from it
  (SaveMacro): it has a word's room in the exe, and the code elsewhere uses only its low byte. }
procedure LoadMacro(var Slot: Integer);
var
  F: File;
  Num: String[3];
begin
  Str(Slot, Num);
  Assign(F, 'MACRO.' + Num[1]);
  Reset(F, 1);
  BlockRead(F, BonusLevel, 2);
  BlockRead(F, CurrentLevel, 2);
  BlockRead(F, CurrentWorld, 2);
  BlockRead(F, Difficulty, 2);
  BlockRead(F, Macro, $400);
  Close(F);
  if IOResult <> 0 then
    Slot := -1
  else
  begin
    MacroPos := 0;
    MacroSlot := Slot
  end
end;

{ 7:363D. Writes MACRO.n, beeping meanwhile. }
procedure SaveMacro(Slot: Integer);
var
  F: File;
  Num: String[3];
begin
  Sound($3E8);
  Str(Slot, Num);
  Assign(F, 'MACRO.' + Num[1]);
  Rewrite(F, 1);
  WriteData(F, BonusLevel, 2);
  WriteData(F, CurrentLevel, 2);
  WriteData(F, CurrentWorld, 2);
  WriteData(F, Difficulty, 2);
  WriteData(F, Macro, $400);
  Close(F);
  NoSound
end;

{ 7:3702. Times the joystick's two axes; JoyX and JoyY from the limits. A count that never settles turns the
  joystick off. }
procedure ReadJoystick; assembler;
asm
  push bp
  mov JoyX,0
  mov JoyY,0
  cmp JoystickOn,1
  je @startRead
  jmp @done
@startRead:
  xor bx,bx
  xor bp,bp
  xor cx,cx
  cli
  mov dx,$201
  mov al,$FF
  out dx,al
  in al,dx
  and al,3
  cmp al,0
  je @counted
@countLoop:
  in al,dx
  and ax,1
  add bx,ax
  in al,dx
  and ax,2
  add bp,ax
  inc cx
  js @timedOut
  in al,dx
  and al,3
  cmp al,0
  jne @countLoop
  jmp @counted
@timedOut:
  mov JoystickOn,0
@counted:
  sti
  shr bp,1
  mov RawY,bp
  mov RawX,bx
  mov JoyCount,cx
  mov JoyX,0
  mov JoyY,0
  cmp bx,JoyLeft
  jge @notLeft
  mov JoyX,$FFFF
  jmp @checkY
@notLeft:
  cmp bx,JoyRight
  jle @checkY
  mov JoyX,1
@checkY:
  cmp bp,JoyUp
  jge @notUp
  mov JoyY,$FFFF
  jmp @done
@notUp:
  cmp bp,JoyDown
  jle @done
  mov JoyY,1
@done:
  pop bp
end;

{ 7:379B. Button bit Mask of port $201 is clear: the button is down. }
function JoyBit(Mask: Byte): Boolean; assembler;
asm
  mov dx,$201
  cli
  in al,dx
  sti
  and al,byte ptr Mask
  shr al,4
  cmp al,0
  je @invert
  mov al,1
@invert:
  xor al,1
end;

{ 7:37B6. True when a button has just been pressed. A pressed button's True is stored twice, as in the exe. }
function JoyButton: Boolean;
var
  Pressed: Boolean;
begin
  Pressed := False;
  if JoystickOn = 1 then
  begin
    if JoyBit($10) then
    begin
      if not Buttons[0] then
      begin
        Buttons[0] := True;
        Pressed := True
      end;
      Buttons[0] := True
    end
    else
      Buttons[0] := False;
    if JoyBit($20) then
    begin
      if not Buttons[1] then
      begin
        Buttons[1] := True;
        Pressed := True
      end;
      Buttons[1] := True
    end
    else
      Buttons[1] := False;
    if JoyBit($40) then
    begin
      if not Buttons[2] then
      begin
        Buttons[2] := True;
        Pressed := True
      end;
      Buttons[2] := True
    end
    else
      Buttons[2] := False;
    if JoyBit($80) then
    begin
      if not Buttons[3] then
      begin
        Buttons[3] := True;
        Pressed := True
      end;
      Buttons[3] := True
    end
    else
      Buttons[3] := False
  end;
  JoyButton := Pressed
end;

{ 7:386F. 1 when a joystick answers on both axes. }
function DetectJoystick: Byte;
begin
  JoystickOn := 1;
  ReadJoystick;
  if (RawX > 0) and (RawY > 0) then
    JoystickOn := 1
  else
    JoystickOn := 0;
  DetectJoystick := JoystickOn
end;

begin
  Buttons[0] := False;
  Buttons[1] := False;
  Buttons[2] := False;
  Buttons[3] := False;
  MacroSlot := 0;
  RecordSlot := -1
end.
