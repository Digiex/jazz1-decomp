{ Menus: Jazz Jackrabbit 1.3's menus, setup, high scores and demos, and a game's order of levels and scenes
(JAZZ.EXE, 2:0002-7ABA). Reconstructed from the executable's code. }
unit Menus;
{$F+,G+,S-,R-,I-,V-}
interface

type
  { A menu: its box, the line lit and the one lit before, its last line, the lines' spacing, its kind (1: the sound
    lines have bars; $FF: the main menu) }
  TMenu = record
    X1, Y1, X2, Y2: Integer;
    Selected, Previous: ShortInt;
    Last, Spacing, Kind: Byte;
    Title: String[39];
    Unread35: array[0..10] of Byte;
    Lines: array[0..15] of String[31];
    Unread240: array[0..4] of Byte
  end;

  THiScore = record
    Name: String[7];
    Score: LongInt
  end;

const
  PlasmaOn: Boolean = True;             { the menu's moving background }
  DemoNum: Word = 1;                    { the demo (MACRO.n) the main menu plays next when it waits }
  EpisodeChars: array[0..10] of Char = '123456ABCXZ'; { the episodes' letters, on the high scores and episode menu;
                                          Z is the bonus levels' }
  HiNames: array[0..9] of String[7] = ('ARJAN', 'CLIFF', 'NICK', 'ROBERT', 'TIM', 'MARK', 'NIGEL', 'MIKE', 'CRAIG',
    'JAMES');                           { the high scores' names at first }
  EpisodeNames: array[0..10] of String[20] = ('TURTLE TERROR', 'BALLISTIC BUNNY', 'RABBITS REVENGE', 'GENE MACHINE',
    'THE CHASE IS ON', 'THE FINAL CLASH', 'OUTTA DIS WORLD', 'TURTLE SOUP', 'WILD WABBIT', 'HOLIDAY HARE',
    'BONUS LEVELS');
  { The episodes' lines on the episode menu }
  EpisodeY: array[0..10] of Integer = ($2F, $3D, $4B, $59, $67, $75, $83, $91, $9F, $AD, $9F);
  EpisodeX: array[0..10] of Integer = (8, 8, 8, 8, 8, 8, 8, 8, 8, 8, $9C);

var
  PlasmaFrame: Integer;                 { the plasma's frames drawn; odd and even ones draw alternate rows }
  PlasmaTime: Integer;                  { TicksLeft at the last plasma frame }
  MainMenuDef: TMenu;                   { the main menu: the item lit (Selected) and the one lit before }
  OptionsMenu: TMenu;                   { the gameplay options menu }
  SubMenu: TMenu;                       { the other menus: joystick, keys, saved games, difficulty }
var
  Unread1D4E: array[1..2] of Byte;      { never used }
  MenuLoad: Boolean;                    { MENU.000 is to be read again }
  MenuKept: Boolean;                    { the menu's screens are in place }
  Unread1D52: Byte;                     { never used }
  EscPressed: Boolean;                  { Esc left a yes-or-no box; read by nothing }
  ColorCycling: Byte;                   { 0 fast, 1 slow, 2 none }
  MenuJoyY: Integer;                    { the joystick's last up or down in a menu }
  Unread1D58: Byte;                     { set to $1F when a menu's lit line moves; read by nothing }
var
  Unread1D5A: Byte;                     { set to $FF when a menu's lit line moves; read by nothing }
  EndingEpisode: Integer;               { an episode chosen by the F10, F11 and F12 keys, plus 255 }
  SceneName: String[5];                 { that episode's ending scene }
  InMainMenu: Boolean;                  { the main menu is up: settled snow goes into its pictures too }
  LastName: String[7];                  { the name last typed for a high score }
  HiScores: array[0..9] of THiScore;
  SnowFrame: Word;                      { counts the snow's frames; read by nothing }
  FlakeX: array[0..$1FF] of Byte;       { where a flake falls across: 5/4 of it is the column its sine swings about }
  FlakeY: array[0..$1FF] of Byte;
  FlakePos: array[0..$1FF] of Word;     { the sine's angle and drift; $4000 and over: settled at that column }
  FlakeUnder: array[0..$1FF] of Byte;   { the pixel a flake covers; $EF none }
  WipeColumn: array[0..24] of Word;     { the text cells under the wipe's line, a row each }

  WipeAt: Word;                         { the wipe's place: its top row's byte offset }
  Index: Integer;                       { one variable for two things: the difficulty menu's loops, and in
                                          MainMenu the saved game chosen }
  Unread281E: array[1..3] of Byte;      { never used }
  SaveMark: Byte;                       { the byte after a saved game's name: $1A }
  MorphSel: array[0..6] of Word;        { the 32 frames of the difficulty pictures' dissolve, five to a buffer }
  Frame: Integer;                       { the dissolve's frame }
  Unread2832: array[1..2] of Byte;      { never used }
  FromCol: Integer;                     { the dissolve's two pixels }
  ToCol: Integer;
  FromColor: Integer;
  ToColor: Integer;
  FromX: Integer;
  ToX: Integer;
  FromY: Integer;
  ToY: Integer;
  FromOfs: Word;
  ToOfs: Word;
  FromEnd: Integer;                     { -1: no pixels left }
  ToEnd: Integer;
  Unread284C: array[1..2] of Byte;      { never used }
  MorphPic: Word;                       { the four pictures' buffer }

procedure MainMenu;

implementation

uses Game, Bonus, Crt, SndCalls, Dos, VgaMode, JazzData, SndDrv, SndCard, JazzSfx, JazzVga, Joystick, Keyboard,
  Cutscene, Level, SaveLoad;

{ 2:0002. A flake anywhere on the screen. }
procedure NewFlake(I: Word); near;
begin
  FlakeY[I] := Random($BE);
  FlakeX[I] := Random($FF);
  FlakePos[I] := Random($1000);
  FlakeUnder[I] := $EF
end;

{ 2:0040. Every flake anywhere on the screen. }
procedure InitSnow; near;
var
  I: Integer;
begin
  SnowFrame := 0;
  for I := 0 to $1FF do
    NewFlake(I)
end;

{ 2:0062. A flake near the top. }
procedure TopFlake(I: Word); near;
begin
  FlakeY[I] := Random($A);
  FlakeX[I] := Random($100);
  FlakePos[I] := Random($1000);
  FlakeUnder[I] := $EF
end;

{ 2:009F. Takes every flake off the screen and starts it again. The variables are MoveSnow's; Drift is worked out
  and not used. }
procedure ClearSnow; near;
var
  I: Integer;
  Pos, P, Angle: Word;
  Drift: Integer;
  Unused1: Word;
  X, X2, W, Y: Integer;
  Unused2, Unused3, Unused4, Unused5: Word;
begin
  if Snowing then
    for I := 0 to $1FF do
    begin
      Y := FlakeY[I];
      Pos := FlakePos[I];
      if (I <= $FF) and (Pos >= $4000) then
      begin
        W := Pos and $3FFF;
        P := Y * $140 + W;
        if (P >= $F8BE) or (Y > $C6) then
        begin
          TopFlake(I);
          Continue
        end;
        if (FlakeUnder[I] <> $EF) and (Mem[SegA000:P] = $F7) then
          Mem[SegA000:P] := FlakeUnder[I];
        NewFlake(I)
      end
      else
      begin
        W := FlakeX[I];
        W := W shr 2 + W;
        Angle := Pos and $3FF;
        Drift := Pos shr $A and $F - 8;
        X := SineScale($10, Angle) + W;
        if X > $13F then
          X := $13F;
        if X < 0 then
          X := 0;
        P := Y * $140 + X;
        if (P < $F9FF) and (FlakeUnder[I] <> $EF) and (Mem[SegA000:P] = $F7) then
          Mem[SegA000:P] := FlakeUnder[I];
        NewFlake(I)
      end
    end
end;

{ 2:022E. Moves every flake: falling ones drift on a sine; the first 256 settle on what is drawn below them. }
procedure MoveSnow; near;
var
  I: Integer;
  Pos, P, Angle: Word;
  Drift: Integer;
  Unused1: Word;
  X, X2, W, Y: Integer;
  Unused2, Unused3, Unused4, Unused5: Word;

  { 2:01E0. A settled flake that can go no further becomes part of the picture. }
  procedure Freeze(P: Word); near;
  begin
    if Mem[SegA000:P] >= $10 then
      Exit;
    if InMainMenu then
    begin
      Mem[BufferSelectors[7]:P] := $F7;
      Mem[BufferSelectors[8]:P] := $F7
    end;
    Mem[SegA000:P] := $F7;
    Mem[BufferSelectors[6]:P] := $F7
  end;

begin
  if Snowing then
  begin
    Inc(SnowFrame);
    for I := 0 to $1FF do
    begin
      Y := FlakeY[I];
      Pos := FlakePos[I];
      if (I <= $FF) and (Pos >= $4000) then
      begin
        W := Pos and $3FFF;
        P := Y * $140 + W;
        if (P >= $F8BE) or (Y > $C6) or (W > $13F) then
        begin
          TopFlake(I);
          Continue
        end;
        if (FlakeUnder[I] <> $EF) and (Mem[SegA000:P] = $F7) then
          Mem[SegA000:P] := FlakeUnder[I];
        if Mem[SegA000:P + $140] < $10 then
          Inc(Y)
        else if (W > 0) and (Mem[SegA000:P + $13F] < $10) then
        begin
          Dec(W);
          Inc(Y)
        end
        else if (W < $13F) and (Mem[SegA000:P + $141] < $10) then
        begin
          Inc(W);
          Inc(Y)
        end
        else
        begin
          Freeze(P);
          TopFlake(I);
          Continue
        end;
        P := Y * $140 + W;
        if Y = $C7 then
        begin
          Freeze(P);
          TopFlake(I);
          Continue
        end;
        FlakeUnder[I] := Mem[SegA000:P];
        Mem[SegA000:P] := $F7;
        FlakePos[I] := W + $4000;
        FlakeY[I] := Y
      end
      else
      begin
        W := FlakeX[I];
        W := W shr 2 + W;
        Angle := Pos and $3FF;
        Drift := Pos shr $A and $F - 8;
        X := SineScale($10, Angle) + W;
        if X > $13F then
          X := $13F;
        if X < 0 then
          X := 0;
        P := Y * $140 + X;
        if (P < $F9FF) and (FlakeUnder[I] <> $EF) and (Mem[SegA000:P] = $F7) then
          Mem[SegA000:P] := FlakeUnder[I];
        FlakePos[I] := (Drift + 8) shl $A + (Angle + Drift) and $3FF;
        X2 := SineScale($10, FlakePos[I] and $3FF) + W;
        if X2 > $13F then
          X2 := $13F;
        if X2 < 0 then
          X2 := 0;
        if I > $FF then
          Inc(Y, 2)
        else
          Inc(Y);
        P := Y * $140 + X2;
        if Y > $C7 then
          TopFlake(I)
        else
        begin
          if P < $F9FF then
            if (I <= $FF) and (Mem[SegA000:P] > $F) then
              FlakePos[I] := X2 + $4000
            else
            begin
              FlakeUnder[I] := Mem[SegA000:P];
              Mem[SegA000:P] := $F7
            end;
          FlakeY[I] := Y
        end
      end
    end
  end
end;

{ 2:0549. Fills the 256 by 256 plasma table at Dest:0 from sines of X, of Y and of the product of their distances
  from the middle; then starts the snow. }
procedure MakePlasma(Dest: Word); near;
var
  Y, X: Integer;
  Dist: Word;
  S: Integer;
  P: Word;
  Dists: array[0..$FF] of Word;

  { 2:051B. Half the square root of N, rounded down: the odd numbers are taken off N in turn and counted, then the
    count halved (386 code). }
  function HalfRoot(N: LongInt): Integer; near; assembler;
  asm
    db $66; xor ax,ax
    db $66; mov bx,1; dw 0
    db $66; mov cx,word ptr N
  @1:
    db $66; sub cx,bx
    js @2
    db $66; add bx,2
    db $66; inc ax
    db $66; sub cx,bx
    js @2
    db $66; add bx,2
    db $66; inc ax
    jmp @1
  @2:
    sar ax,1
  end;

begin
  for X := 0 to $FF do
    Dists[X] := HalfRoot((X - $80) * (X - $80));
  P := Random($80);
  for Y := -$80 to $7F do
  begin
    S := Sine[(Y shl 4 + $100) and $3FF];
    Dist := Dists[Y + $80];
    for X := -$80 to $7F do
    begin
      Mem[Dest:P] := (Sine[(Dists[X + $80] * Dist) and $3FF] + S + Sine[X shl 4 and $3FF]) div $1000;
      Inc(P, $100)
    end;
    Inc(P)
  end;
  PlasmaFrame := 0;
  if Snowing then
    InitSnow
end;

{ 2:0634. After the timer ticks, draws a frame of the plasma into Dest from two moving places in the table, where
  the picture is background; then the snow. }
procedure DrawPlasma(Dest: Word); near;
var
  A, B: Integer;
  Src, Add: Word;
begin
  if TicksLeft = PlasmaTime then
    repeat
    until TicksLeft <> PlasmaTime;
  PlasmaTime := TicksLeft;
  if PlasmaOn then
  begin
    Src := BufferSelectors[5];
    Add := BufferSelectors[6];
    A := Round(Cos(PlasmaFrame / 256) * 48 + 48 + Round(Sin(PlasmaFrame / 192) * 47 + 48) * $100);
    B := Round(Sin(PlasmaFrame / 144) * 48 + 48 + Round(Cos(PlasmaFrame / 128) * 47 + 48) * $100 - A);
    { fs is Add (db $8E,$E0 is mov fs,ax; db $64 an fs: prefix), ds the table. Every other row, odd rows on odd
      frames: 100 rows of 160 pixel pairs, each pair one colour, the sum of the table's bytes at si and bx + si (B
      bytes on) in its low four bits; drawn only where Add's pair is background (at most $0F0F as a word) }
    asm
      mov di,PlasmaFrame
      and di,1
      je @rowChosen
      mov di,$140
@rowChosen:
      mov ax,word ptr Add
      db $8E,$E0
      cld
      mov ax,word ptr Dest
      mov es,ax
      mov ax,word ptr A
      mov bx,word ptr B
      push ds
      mov dx,word ptr Src
      mov ds,dx
      mov si,ax
      push bp
      mov cx,$F0F
      mov dx,$64
@nextRow:
      mov bp,$14
@nextGroup:
      db $64
      mov ax,word ptr [di]
      cmp ax,cx
      ja @pair0Done
      mov al,byte ptr [si]
      add al,byte ptr [bx + si]
      and al,$F
      mov ah,al
      mov word ptr es:[di],ax
@pair0Done:
      add di,2
      db $64
      mov ax,word ptr [di]
      cmp ax,cx
      ja @pair1Done
      mov al,byte ptr [si+1]
      add al,byte ptr [bx + si + 1]
      and al,$F
      mov ah,al
      mov word ptr es:[di],ax
@pair1Done:
      add di,2
      db $64
      mov ax,word ptr [di]
      cmp ax,cx
      ja @pair2Done
      mov al,byte ptr [si+2]
      add al,byte ptr [bx + si + 2]
      and al,$F
      mov ah,al
      mov word ptr es:[di],ax
@pair2Done:
      add di,2
      db $64
      mov ax,word ptr [di]
      cmp ax,cx
      ja @pair3Done
      mov al,byte ptr [si+3]
      add al,byte ptr [bx + si + 3]
      and al,$F
      mov ah,al
      mov word ptr es:[di],ax
@pair3Done:
      add di,2
      db $64
      mov ax,word ptr [di]
      cmp ax,cx
      ja @pair4Done
      mov al,byte ptr [si+4]
      add al,byte ptr [bx + si + 4]
      and al,$F
      mov ah,al
      mov word ptr es:[di],ax
@pair4Done:
      add di,2
      db $64
      mov ax,word ptr [di]
      cmp ax,cx
      ja @pair5Done
      mov al,byte ptr [si+5]
      add al,byte ptr [bx + si + 5]
      and al,$F
      mov ah,al
      mov word ptr es:[di],ax
@pair5Done:
      add di,2
      db $64
      mov ax,word ptr [di]
      cmp ax,cx
      ja @pair6Done
      mov al,byte ptr [si+6]
      add al,byte ptr [bx + si + 6]
      and al,$F
      mov ah,al
      mov word ptr es:[di],ax
@pair6Done:
      add di,2
      db $64
      mov ax,word ptr [di]
      cmp ax,cx
      ja @pair7Done
      mov al,byte ptr [si+7]
      add al,byte ptr [bx + si + 7]
      and al,$F
      mov ah,al
      mov word ptr es:[di],ax
@pair7Done:
      add di,2
      add si,8
      dec bp
      je @groupsDone
      jmp @nextGroup
@groupsDone:
      add si,$60
      add di,$140
      dec dx
      je @rowsDone
      jmp @nextRow
@rowsDone:
      pop bp
      pop ds
    end;
    Inc(PlasmaFrame);
    if Snowing then
      MoveSnow
  end
end;

{ 2:08AA. Clears settled snow ($F7) from the screen and buffer 6: up each column from row $44 until a pixel that is
  not snow, stopping short of row 0. N is set and never counted down. }
procedure ClearSettledSnow; near;
var
  Unused1: Word;
  X: Integer;
  Unused2, Unused3: Word;
  P: Word;
  Unused4: Byte;
  Unused5: Byte;
  N: Integer;
begin
  for X := 0 to $13F do
  begin
    P := X + $5500;
    Unused4 := 0;                       { written, never read: as in the exe }
    N := $44;
    while (N > 0) and (P > $140) and (Mem[SegA000:P] = $F7) do
    begin
      Mem[SegA000:P] := 0;
      Mem[BufferSelectors[6]:P] := 0;
      Dec(P, $140)
    end
  end
end;

{ 2:090D. Waits for a key or a joystick button, drawing the plasma meanwhile. The keys are scanned with JazzData's
  ParticleIndex (the game's particle counter) as the counter here, a plasma frame after each pass. }
procedure WaitMenuKey; near;
begin
  FillChar(Keys, $60, 0);
  ParticleIndex := 0;
  repeat
    Inc(ParticleIndex);
    if ParticleIndex > $58 then
    begin
      DrawPlasma(SegA000);
      ParticleIndex := 0;
      if JoystickOn = 1 then
      begin
        ReadJoystick;
        if JoyButton then
          Break
      end
    end
  until Keys[ParticleIndex];
  FillChar(Keys, $60, 0)
end;

{ 2:096C. The same, for at most Seconds of the level clock: until TimeLeft (a second off every $45 ticks of the
  70-a-second timer) has gone down Seconds + 1 times. }
procedure WaitMenuKeyFor(Seconds: Integer); near;
var
  Limit: LongInt;
begin
  FillChar(Keys, $60, 0);
  Limit := TimeLeft - Seconds;
  ParticleIndex := 0;
  repeat
    Inc(ParticleIndex);
    if ParticleIndex > $58 then
    begin
      DrawPlasma(SegA000);
      ParticleIndex := 0;
      if JoystickOn = 1 then
      begin
        ReadJoystick;
        if JoyButton then
          Break
      end
    end
  until Keys[ParticleIndex] or (TimeLeft < Limit);
  FillChar(Keys, $60, 0)
end;

{ 2:09EB. Sweeps a diagonal line of bright white text once across the text screen, a step a retrace, each step
  putting back the cells the last one changed; a key stops it. }
procedure WipeText; near; assembler;
asm
  mov KeyHit,0
  mov es,SegB800
  xor di,di
  mov si,offset WipeColumn
  mov WipeAt,0
@step:
  mov dx,$3DA
@endRetrace:
  in al,dx
  test al,8
  jne @endRetrace
@startRetrace:
  in al,dx
  test al,8
  je @startRetrace
  cmp WipeAt,0
  je @newCells
  mov di,WipeAt
  sub di,2
  mov cx,$19
  xor bx,bx
@restoreCell:
  mov ax,word ptr [bx + si]
  mov word ptr es:[di],ax
  add bx,2
  add di,$9E
  loop @restoreCell
  mov ah,1
  int $16
  jne @done
@newCells:
  mov di,WipeAt
  cmp di,$B4
  jae @done
  mov cx,$19
  xor bx,bx
  mov dx,di
  shr dx,1
@brightenCell:
  mov ax,word ptr es:[di]
  mov word ptr [bx + si],ax
  cmp dx,0
  js @nextCell
  cmp dx,$50
  jae @nextCell
  and ah,$F0
  add ah,$F
  mov word ptr es:[di],ax
@nextCell:
  dec dx
  add bx,2
  add di,$9E
  loop @brightenCell
  add WipeAt,2
  cmp WipeAt,$B6
  jbe @step
@done:
end;

{ 2:0A90. Quits: fades the sound out, shows ENDING.000's text screen, writes a copy of DOS's prompt under it and
  sweeps the line across it. }
procedure QuitGame; near;
var
  I, J: Word;
  Unused: array[0..2] of Word;
  Prompt, S, Name, Ext: String;
  Y: Integer;
  F: File;
begin
  NoSound;
  if SoundOn and not SpeakerOnly and (MusicVolume > 1) then
    repeat
      WaitRetrace;
      if MusicVolume > 8 then
        Dec(MusicVolume, 8)
      else
        MusicVolume := 1;
      if EffectVolume > 8 then
        Dec(EffectVolume, 8)
      else
        EffectVolume := 1;
      SetMusicVolume(MusicVolume);
      SetEffectVolume(EffectVolume);
      PollSound
    until MusicVolume = 1;
  if SoundOn and not SpeakerOnly then
    Sound1C;
  FreeJumpSamples;
  RestoreText;
  OpenData('ENDING.000', F);
  ReadData(F, Mem[PackedSelector:0], $FA0);
  Close(F);
  { ENDING.000 is scrambled: each byte is less the low byte of the count of bytes left ($FA0 down to 1), then
    xored with it }
  asm
    push ds
    mov es,PackedSelector
    mov ds,SegB800
    xor si,si
    mov cx,$FA0
    cld
    xor al,al
@unscramble:
    mov al,byte ptr es:[si]
    sub al,cl
    xor al,cl
    mov byte ptr [si],al
    inc si
    loop @unscramble
    pop ds
  end;
  { the prompt: when DOS's is $P$G, the folder of the game's exe and '>' are written as the prompt would be }
  Y := $19;
  TextAttr := 7;

  GotoXY(1, Y);
  Prompt := '';
  for I := 1 to EnvCount do
    if Copy(EnvStr(I), 1, 7) = 'PROMPT=' then
    begin
      S := EnvStr(I);
      Delete(S, 1, 7);
      for J := 1 to Length(S) do
        S[J] := UpCase(S[J]);
      if S = '$P$G' then
      begin
        FSplit(ParamStr(0), S, Name, Ext);
        if Length(S) > 0 then
          Prompt := Copy(S, 1, Length(S) - 1) + '>'
      end;
      Break
    end;
  Write(Prompt);
  RemoveKeyboard;
  WipeText;
  GotoXY(1, WhereY - 1);
  Halt(0)
end;

{ 2:0CE6. S's capitals in lower case. }
procedure LowerCase(var S: String); near;
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if S[I] in ['A'..'Z'] then
      S[I] := Chr(Ord(S[I]) + $20)
end;

{ 2:0DF8. The screen while a level loads: 'loading' and the planet and level (Kind 0), the secret level (1), the
  bonus level (2, with 'collect all gems') or 'skipping level' (3), in FONTMN2 on a black screen. }
procedure LoadingScreen(Kind: Integer); near;
var
  N, X: Integer;
  Unused: array[1..2] of Integer;
  Text: String[30];
  Num: String[5];
  Dest, Count: Word;
  F: File;
begin
  SplitScreen;
  Dest := $2760;
  Count := $498;
  Text := 'loading ';
  case Kind of
    0:
      begin
        Str(CurrentWorld, Num);
        if Num[0] = #1 then
          Num := '00' + Num
        else if Num[0] = #2 then
          Num := '0' + Num;
        OpenData('PLANET.' + Num, F);
        SeekData(F, 2);
        ReadData(F, PlanetName, 1);
        ReadData(F, PlanetName[1], Ord(PlanetName[0]));
        Close(F);
        LowerCase(PlanetName);
        if CurrentWorld = $32 then
          if CurrentLevel = 0 then
            Text := Text + PlanetName + ' level one'
          else
            Text := 'secret level'
        else if CurrentWorld = $33 then
          Text := Text + PlanetName + ' level two'
        else if CurrentWorld = $34 then
          Text := Text + PlanetName + ' level three'
        else if Copy(PlanetName, 1, 4) = 'boss' then
          Text := Text + 'boss level'
        else
        begin
          Text := Text + PlanetName + ' level ';
          N := CurrentLevel;
          case N of
            0: Num := 'one';
            1: Num := 'two';
            2: Num := 'three';
            3: Num := 'four';
            4: Num := 'five';
            5: Num := 'six';
            6: Num := 'seven';
          else
            Num := '#'
          end;
          if Num <> '#' then
            Text := Text + Num
        end;
        SplitScreen
      end;
    1:
      begin
        Text := Text + 'secret level';
        SplitScreen
      end;
    2:
      begin
        Text := Text + 'bonus level ';
        Dest := $17A0;
        SetDisplayStart(0);
        Count := $888;
        N := BonusLevel mod 3;
        case N of
          0: Text := Text + 'one';
          1: Text := Text + 'two';
        else
          Text := Text + 'three'
        end
      end;
    3:
      begin
        Text := 'skipping level';
        SplitScreen
      end
  end;
  SetNormalMode;
  { the screen cleared in all four planes; colour 1 black, the text's band filled with it; colours $F0 to $F7 a
    ramp of greys }
  asm
    cld
    mov dx,$3C4
    mov ax,$0F02
    out dx,ax
    mov es,SegA000
    xor di,di
    mov cx,$4590
    xor ax,ax
    rep stosw
    mov dx,$3C8
    mov al,1
    out dx,al
    inc dx
    xor al,al
    out dx,al
    out dx,al
    out dx,al
    mov di,Dest
    sub di,$150
    mov ax,$101
    mov cx,Count
    rep stosw
    mov dx,$3C8
    mov al,$F0
    out dx,al
    inc dx
    mov al,4
    out dx,al
    out dx,al
    out dx,al
    mov al,$C
    out dx,al
    out dx,al
    out dx,al
    mov al,$15
    out dx,al
    out dx,al
    out dx,al
    mov al,$1D
    out dx,al
    out dx,al
    out dx,al
    mov al,$26
    out dx,al
    out dx,al
    out dx,al
    mov al,$2E
    out dx,al
    out dx,al
    out dx,al
    mov al,$37
    out dx,al
    out dx,al
    out dx,al
    mov al,$3F
    out dx,al
    out dx,al
    out dx,al
  end;
  FontBlock := Ptr(BufferSelectors[10], 0);
  ClearFont(0);
  LoadFont('FONTMN2', 0);
  CurrentFont := 0;
  Shadow := False;
  DrawScreen := BufferSelectors[1];
  FillBytes(@Mem[DrawScreen:0], $2580, 1);
  ColorShift := 0;
  AllCaps := False;
  X := $A0 - TextWidth(Text) div 2;
  DrawText(X, 0, Text);
  CopyToPlanes(DrawScreen, 0, 0, $150, $16, Dest);
  if Kind = 2 then
  begin
    FillBytes(@Mem[DrawScreen:0], $2580, 1);
    Text := 'collect all gems';
    X := $A0 - TextWidth(Text) div 2;
    DrawText(X, 0, Text);
    CopyToPlanes(DrawScreen, 0, 0, $150, $16, Dest + $738)
  end
end;

{ 2:13D3. Unless the menu's song plays (ScriptMusic): stops the voices and starts it. }
procedure StartMenuSong; near;
var
  I: Integer;
begin
  if SoundOn and not SpeakerOnly and not ScriptMusic then
  begin
    for I := 0 to Channels - 1 do
      if Voices[I] <> $FFFF then
        StopVoice(Voices[I]);
    PaletteActive := False;
    LoadSong('MENUSNG.PSM');
    StartMusic;
    ScriptMusic := True;
    PaletteActive := True
  end
end;

{ 2:1444. Stops the menu's song if it plays. }
procedure StopMenuSong; near;
begin
  if ScriptMusic and not SpeakerOnly then
  begin
    PaletteActive := False;
    PauseSound;
    ScriptMusic := False;
    StopMusic
  end;
  if SoundOn then
    Sound1C
end;

procedure BonusRounds; near; forward;

{ 2:14C7. A game: the bonus rounds when Episode is 999; the bonus level the debug command line names, after
  which the program ends; or the levels in turn with their scenes, until the player quits, the lives run out or
  the last world is done. }
procedure PlayGame; near;
var
  Unused: array[1..7] of Word;
begin
  if Episode = 999 then
    BonusRounds
  else
  begin
    GraphicsMode;
    LevelExit := 0;
    if StartInBonus <> 0 then
    begin
      LoadingScreen(2);
      PlayBonus;
      if LevelExit = 0 then
      begin
        Inc(LivesLeft);
        Inc(BonusLevel);
        PlayScene('BONUS.0SC', BufferSelectors[4], BufferSelectors[3], BufferSelectors[2]);
        if SceneOK then
          GraphicsMode
      end;
      if SoundOn and SongLoaded then
        SetMusicVolume(0);
      StartInBonus := 0;
      CurrentLevel := 0;
      CurrentWorld := 0;
      Halt
    end;
    Answer := False;
    repeat
      PlayScene(StartScene, BufferSelectors[4], BufferSelectors[3], BufferSelectors[2]);
      if SceneOK then
        GraphicsMode;
      if LevelExit = 5 then
        LoadingScreen(1)
      else if LevelExit = 6 then
        LoadingScreen(3)
      else
        LoadingScreen(0);
      StartLevel;
      LevelLoop;
      if LivesLeft < 0 then
      begin
        if SoundOn and SongLoaded then
          SetMusicVolume(0);
        PlayScene('CONTINUE.0SC', BufferSelectors[4], BufferSelectors[3], BufferSelectors[2]);
        if Answer then
        begin
          NewGame;
          LevelExit := 0;
          Answer := False;
          LoadedLevel := CurrentLevel;
          LoadedWorld := CurrentWorld;
          NextLevel := CurrentLevel;
          NextWorld := CurrentWorld
        end;
        if SceneOK then
          GraphicsMode
      end
      else if LevelExit in [2, 4] then
      begin
        if SoundOn and SongLoaded then
          SetMusicVolume(0);
        LoadedLevel := CurrentLevel;
        LoadedWorld := CurrentWorld;
        CurrentLevel := NextLevel;
        CurrentWorld := NextWorld;
        if LevelExit = 2 then
        begin
          PlayScene(EndScene, BufferSelectors[4], BufferSelectors[3], BufferSelectors[2]);
          if SceneOK then
            GraphicsMode
        end
      end
      else if (LevelExit = 5) or (LevelExit = 6) then
      begin
        if SoundOn and SongLoaded then
          SetMusicVolume(0);
        CurrentLevel := NextLevel;
        CurrentWorld := NextWorld;
        LoadedLevel := CurrentLevel;
        LoadedWorld := CurrentWorld
      end
      else if LevelExit = 9 then
      begin
        if SoundOn and SongLoaded then
          SetMusicVolume(0);
        PlayScene(EndScene, BufferSelectors[4], BufferSelectors[3], BufferSelectors[2]);
        if SceneOK then
          GraphicsMode;
        LoadingScreen(2);
        PlayBonus;
        if LevelExit = 0 then
        begin
          Inc(LivesLeft);
          Inc(BonusLevel);
          PlayScene('BONUS.0SC', BufferSelectors[4], BufferSelectors[3], BufferSelectors[2]);
          if SceneOK then
            GraphicsMode
        end;
        if SoundOn and SongLoaded then
          SetMusicVolume(0);
        LoadedLevel := CurrentLevel;
        LoadedWorld := CurrentWorld;
        CurrentLevel := NextLevel;
        CurrentWorld := NextWorld
      end
    until (LevelExit = 1) or (LivesLeft < 0) or (NextLevel = $63) and (NextWorld = $63);
    if (LevelExit = 2) and (LoadedWorld = $12) and (NextLevel = $63) and (NextWorld = $63) then
    begin
      if Cheated <> 0 then
        PlayScene('CHEAT.0SC', BufferSelectors[4], BufferSelectors[3], BufferSelectors[2]);
      PlayScene('ENDE1', BufferSelectors[4], BufferSelectors[3], BufferSelectors[2]);
      if not DataExists('LEVEL0.004') and not DataExists('LEVEL0.010') then
        PlayScene('ORDER.0SC', BufferSelectors[4], BufferSelectors[3], BufferSelectors[2])
    end
    else if LevelExit <> 1 then
    begin
      if LivesLeft < 0 then
        PlayScene('DEAD.0SC', BufferSelectors[4], BufferSelectors[3], BufferSelectors[2]);
      CurrentLevel := 0;
      CurrentWorld := 0
    end
  end
end;

{ 2:183D. One level from the menu: the level and its loop, or the bonus level BonusLevel names. }
procedure PlayOneLevel(Unused: Integer); near;
begin
  GraphicsMode;
  if BonusLevel = $FFFF then
  begin
    StartLevel;
    StartMusic;
    LevelLoop;
    PauseSound;
    StopMusic
  end
  else
    PlayBonus
end;

{ 2:1870. Fills Width pixels of 12 rows from Dest on DrawScreen's screen with Color (a menu line's bar). }
procedure FillBar(Dest, Width, Color: Word); near; assembler;
asm
  mov ax,DrawScreen
  mov es,ax
  mov di,word ptr Dest
  mov bl,$C
  mov ax,word ptr Color
  mov dx,word ptr Width
@row:
  mov cx,dx
  rep stosb
  mov cx,$140
  sub cx,dx
  add di,cx
  dec bl
  jne @row
end;

{ 2:18CC. The options menu's music and effects lines, OFF at volume 0 unless only the speaker plays. }
procedure SoundLines; near;
var
  Unused1, Unused2: Word;
begin
  if (MusicVolume = 0) and not SpeakerOnly then
    OptionsMenu.Lines[0] := 'MUSIC OFF'
  else
    OptionsMenu.Lines[0] := 'MUSIC VOLUME ';
  if (EffectVolume = 0) and not SpeakerOnly then
    OptionsMenu.Lines[1] := 'SOUND FX OFF'
  else
    OptionsMenu.Lines[1] := 'SOUND FX VOLUME '
end;

{ 2:1957. The options menu's detail line; a Detail out of range becomes 0 (LOW). }
procedure DetailLine; near;
begin
  OptionsMenu.Lines[4] := 'GRAPHICS DETAIL ';
  case Detail of
    1: OptionsMenu.Lines[4] := OptionsMenu.Lines[4] + 'MEDIUM';
    2: OptionsMenu.Lines[4] := OptionsMenu.Lines[4] + 'HIGH';
  else
    Detail := 0;
    OptionsMenu.Lines[4] := OptionsMenu.Lines[4] + 'LOW'
  end
end;

{ 2:1A34. The options menu's colour cycling line, and the two flags ColorCycling stands for. }
procedure ColorLine; near;
begin
  case ColorCycling of
    1:
      begin
        OptionsMenu.Lines[5] := 'SLOW COLOR ANIMATION';
        AnimateColors := True;
        SlowColors := True
      end;
    2:
      begin
        OptionsMenu.Lines[5] := 'NO COLOR ANIMATION';
        AnimateColors := False;
        SlowColors := True
      end;
  else
    ColorCycling := 0;
    OptionsMenu.Lines[5] := '[DEFAULT] FAST COLORS';
    AnimateColors := True;
    SlowColors := False
  end
end;

{ 2:1ACF. The main menu's state and the gameplay options menu's box and lines (the unit's initialization). }
procedure InitOptions; near;
var
  Unused1, Unused2: Word;
begin
  LastName := '';
  MainMenuDef.Selected := 0;
  MainMenuDef.Previous := 0;
  MainMenuDef.Kind := $FF;
  MainMenuDef.Last := 5;
  OptionsMenu.X1 := $32;
  OptionsMenu.Y1 := $46;
  OptionsMenu.X2 := $10E;
  OptionsMenu.Y2 := $C2;
  OptionsMenu.Spacing := $E;
  OptionsMenu.Kind := 1;
  OptionsMenu.Selected := 0;
  OptionsMenu.Previous := 0;
  OptionsMenu.Last := 6;
  OptionsMenu.Title := 'gameplay options';
  SoundLines;
  OptionsMenu.Lines[2] := 'SETUP JOYSTICK';
  OptionsMenu.Lines[3] := 'CHANGE KEYS';
  DetailLine;
  ColorLine;
  OptionsMenu.Lines[6] := 'DONE'
end;

{ 2:1B6C. Copies a 64,000-byte screen (386 code). }
procedure CopyScreen(Source, Dest: Word); near; assembler;
asm
  mov dx,ds
  mov ax,word ptr Dest
  mov es,ax
  xor di,di
  xor si,si
  mov ax,word ptr Source
  mov ds,ax
  mov cx,$3E80
  cld
  db $66; rep movsw
  mov ds,dx
end;

{ 2:1B8C. Clears a 64,000-byte screen to colour 0 (386 code). }
procedure ClearScreen(Dest: Word); near; assembler;
asm
  xor di,di
  mov ax,word ptr Dest
  mov es,ax
  db $66
  xor ax,ax
  mov cx,$3E80
  cld
  db $66; rep stosw
end;

{ 2:1BA4. Keeps the screen being drawn in buffer N + 1. }
procedure SaveScreen(N: Integer); near;
begin
  CopyScreen(DrawScreen, BufferSelectors[N + 1])
end;

{ 2:1BBE. Puts the screen kept in buffer N + 1 back. }
procedure RestoreScreen(N: Integer); near;
begin
  CopyScreen(BufferSelectors[N + 1], DrawScreen)
end;

{ 2:1BD8. A frame of the plasma, shown. }
procedure ShowPlasma; near;
begin
  DrawPlasma(DrawScreen);
  CopyScreen(DrawScreen, SegA000)
end;

{ 2:1BEF. The edges of a box of W by H at X, Y, its inside left alone: the top and left edges Light, the bottom
  and right ones Dark. One corner pixel goes up a colour: the top left when Light >= Dark, else the bottom right. }
procedure DrawBox(X, Y, W, H, Light, Dark: Word); near; assembler;
asm
  mov ax,DrawScreen
  mov es,ax
  mov di,word ptr Y
  mov ax,di
  shl ax,8
  shl di,6
  add di,ax
  add di,word ptr X
  mov dx,word ptr H
  sub dx,2
  mov ax,word ptr Light
  mov ah,al
  mov bx,word ptr W
  mov si,$140
  sub si,bx
  mov cx,bx
  shr cx,1
  rep stosw
  adc cx,cx
  rep stosb
  add di,si
  push dx
  mov dx,word ptr Light
  mov ax,word ptr Dark
  sub dx,ax
  js @topLeftDone
  inc byte ptr es:[di-$140]
@topLeftDone:
  mov dx,word ptr Light
  mov ah,dl
  pop dx
@sides:
  mov byte ptr es:[di],ah
  mov byte ptr es:[bx + di - 1],al
  add di,$140
  dec dx
  jne @sides
  mov ax,word ptr Dark
  mov ah,al
  mov cx,bx
  shr cx,1
  rep stosw
  adc cx,cx
  rep stosb
  mov dx,word ptr Light
  sub dl,al
  jns @done
  inc byte ptr es:[di-1]
@done:
end;

{ 2:1C68. Fills a rectangle with Color and makes it the text's box. }
procedure FillRect(X1, Y1, X2, Y2, Color: Word); near;
var
  Unused1, Unused2: Word;
begin
  Left := X1;
  Right := X2;
  Top := Y1;
  Bottom := Y2;
  asm
    mov ax,DrawScreen
    mov es,ax
    mov di,word ptr Y1
    mov ax,di
    shl ax,8
    shl di,6
    add di,ax
    add di,word ptr X1
    mov bx,word ptr Y2
    sub bx,word ptr Y1
    inc bx
    mov ax,word ptr Color
    mov ah,al
    mov dx,word ptr X2
    sub dx,word ptr X1
    inc dx
    mov si,$140
    sub si,dx
@row:
    mov cx,dx
    shr cx,1
    rep stosw
    adc cx,cx
    rep stosb
    add di,si
    dec bx
    jne @row
  end
end;

{ 2:1CCD. The start of MENU.000: twice a palette and the main menu's two pictures (plain and lit), without snow
  then with; the pair Snowing asks for goes into MainPalette and buffers 7 and 8. Then the difficulty pictures'
  palette and picture, into Gradient and buffer 9. }
procedure LoadMenuData; near;
var
  F: File;
begin
  OpenData('MENU.000', F);
  PackedSelector := BufferSelectors[1];
  if Snowing then
  begin
    SkipPacked(F, $300);
    SkipPacked(F, $FA00);
    SkipPacked(F, $FA00);
    ReadPacked(F, MainPalette, $300);
    ReadPacked(F, Mem[BufferSelectors[7]:0], $FA00);
    ReadPacked(F, Mem[BufferSelectors[8]:0], $FA00)
  end
  else
  begin
    ReadPacked(F, MainPalette, $300);
    ReadPacked(F, Mem[BufferSelectors[7]:0], $FA00);
    ReadPacked(F, Mem[BufferSelectors[8]:0], $FA00);
    SkipPacked(F, $300);
    SkipPacked(F, $FA00);
    SkipPacked(F, $FA00)
  end;
  ReadPacked(F, Gradient, $300);
  ReadPacked(F, Mem[BufferSelectors[9]:0], $FA00);
  Close(F)
end;

{ 2:1DF5. Sets up the menu's screens, palette, font and plasma. }
procedure InitMenu; near;
begin
  if not MenuKept then
  begin
    if MenuLoad then
    begin
      SetMode13;
      LoadMenuData;
      SetBiosPalette(@MainPalette);
      Move(MainPalette, BlendPalette, $300);
      FillChar(MainPalette, $30, $3F);
      MakeShadeTable(@MainPalette, @ShadeTable, $80);
      FillChar(ShadeTable, $10, $22);
      Move(BlendPalette, MainPalette, $300);
      FontBlock := Ptr(BufferSelectors[10], 0);
      ClearFont(0);
      LoadFont('FONTMN2', 0);
      CurrentFont := 0;
      Shadow := False;
      ShadowColor := $10;
      AllCaps := True;
      MakePlasma(BufferSelectors[5]);
      MenuLoad := False
    end;
    CopyScreen(BufferSelectors[7], BufferSelectors[6])
  end;
  DrawScreen := BufferSelectors[6]
end;

{ 2:1EC3. Copies the main menu's item N (0 to 5: its place and size on the picture) from Source to Dest. }
procedure CopyItem(Source, Dest: Word; N: Integer); near;
var
  Unused: Word;
  P, W, H: Word;
begin
  case N of
    0:
      begin
        P := $2C1C;
        H := $16;
        W := $88
      end;
    1:
      begin
        P := $48DA;
        H := $16;
        W := $8E
      end;
    2:
      begin
        P := $6818;
        H := $16;
        W := $90
      end;
    3:
      begin
        P := $8894;
        H := $17;
        W := $98
      end;
    4:
      begin
        P := $AB92;
        H := $1A;
        W := $9C
      end;
    5:
      begin
        P := $CFCE;
        H := $1D;
        W := $A6
      end
  end;
  asm
    push ds
    mov es,word ptr Dest
    mov di,word ptr P
    mov si,di
    mov bx,word ptr H
    mov dx,word ptr W
    mov ax,$140
    sub ax,dx
    shr dx,1
    cld
    mov ds,word ptr Source
@row:
    mov cx,dx
    rep movsw
    add di,ax
    mov si,di
    dec bx
    jne @row
    pop ds
  end
end;

{ 2:1F76. The main menu with its Selected item lit: all of it the first time, else the two items that changed. }
procedure ShowMainMenu; near;
begin
  InMainMenu := True;
  if not MenuKept then
  begin
    InitMenu;
    DrawPlasma(BufferSelectors[6]);
    CopyItem(BufferSelectors[8], BufferSelectors[6], MainMenuDef.Selected);
    DrawPlasma(BufferSelectors[6]);
    CopyScreen(BufferSelectors[6], SegA000);
    MenuKept := True;
    MainMenuDef.Previous := MainMenuDef.Selected
  end
  else if MainMenuDef.Selected <> MainMenuDef.Previous then
  begin
    CopyItem(BufferSelectors[7], SegA000, MainMenuDef.Previous);
    CopyItem(BufferSelectors[8], SegA000, MainMenuDef.Selected);
    CopyItem(BufferSelectors[7], BufferSelectors[6], MainMenuDef.Previous);
    CopyItem(BufferSelectors[8], BufferSelectors[6], MainMenuDef.Selected);
    MainMenuDef.Previous := MainMenuDef.Selected
  end
end;

{ 2:200F. A menu's box from X1, Y1 to X2, Y2: its face, edges and shaded rims, the title's bar on top. }
procedure MenuBox(X1, Y1, X2, Y2: Integer); near;
begin
  FillRect(X1 + 4, Y1 + $15, X2 - 4, Y2 - 4, $10);
  DrawBox(X1 + 4, Y1 + $15, X2 - 4 + 1 - (X1 + 4), Y2 - 4 - (Y1 + $14), $F1, $F2);
  ShadeRect(DrawScreen, X1 + 4, Y2 - 3, X2 - 4, Y2, @ShadeTable);
  ShadeRect(DrawScreen, X1, Y1 + $15, X1 + 3, Y2, @ShadeTable);
  ShadeRect(DrawScreen, X2 - 3, Y1 + $15, X2, Y2, @ShadeTable);
  ShadeRect(DrawScreen, X1, Y1, X2, Y1 + $14, @ShadeTable);
  DrawBox(X1, Y1 - 1, X2 - X1 + 2, Y2 + 2 - Y1, $F2, $F1)
end;

{ 2:211C. Draws menu M whole: box, title and lines, the selected line lit. }
procedure DrawMenu(M: TMenu); near;
var
  Y, I: Integer;
  Unused: array[1..5] of Word;
begin
  InitMenu;
  MenuBox(M.X1, M.Y1, M.X2, M.Y2);
  CurrentFont := 0;
  AllCaps := False;
  Y := M.Y1;
  ColorShift := 0;
  DrawText(M.X1 + $12, Y + 1, M.Title);
  AllCaps := True;
  Inc(Y, $18);
  if M.Kind = 1 then
    for I := 0 to M.Last do
    begin
      if M.Selected = I then
        ColorShift := 8
      else
        ColorShift := 0;
      if I = 0 then
      begin
        DrawText(M.X1 + $14, Y, M.Lines[0]);
        if SpeakerOnly then
          FillBar(Y * $140 + M.X2 - $32, MusicVolume shr 3, $FF)
        else
          FillBar(Y * $140 + M.X2 - $32, MusicVolume shr 3, $90)
      end
      else if I = 1 then
      begin
        DrawText(M.X1 + $14, Y, M.Lines[1]);
        if SpeakerOnly then
          FillBar(Y * $140 + M.X2 - $32, EffectVolume shr 3, $FF)
        else
          FillBar(Y * $140 + M.X2 - $32, EffectVolume shr 3, $90)
      end
      else
        DrawText(M.X1 + $14, Y, M.Lines[I]);
      Inc(Y, M.Spacing)
    end
  else
    for I := 0 to M.Last do
    begin
      if M.Selected = I then
        ColorShift := 8
      else
        ColorShift := 0;
      DrawText(M.X1 + $14, Y, M.Lines[I]);
      Inc(Y, M.Spacing)
    end;
  MenuKept := True
end;

{ 2:2333. Draws menu M's lines again on a cleared face. }
procedure DrawMenuLines(M: TMenu); near;
var
  Y, I: Integer;
  Unused: array[1..5] of Word;
begin
  DrawScreen := BufferSelectors[6];
  FillRect(M.X1 + 5, M.Y1 + $16, M.X2 - 5, M.Y2 - 5, $10);
  Y := M.Y1;
  ColorShift := 0;
  Inc(Y, $18);
  if M.Kind = 1 then
    for I := 0 to M.Last do
    begin
      if M.Selected = I then
        ColorShift := 8
      else
        ColorShift := 0;
      if I = 0 then
      begin
        DrawText(M.X1 + $14, Y, M.Lines[0]);
        if SpeakerOnly then
          FillBar(Y * $140 + M.X2 - $32, MusicVolume shr 3, $FF)
        else
          FillBar(Y * $140 + M.X2 - $32, MusicVolume shr 3, $90)
      end
      else if I = 1 then
      begin
        DrawText(M.X1 + $14, Y, M.Lines[1]);
        if SpeakerOnly then
          FillBar(Y * $140 + M.X2 - $32, EffectVolume shr 3, $FF)
        else
          FillBar(Y * $140 + M.X2 - $32, EffectVolume shr 3, $90)
      end
      else
        DrawText(M.X1 + $14, Y, M.Lines[I]);
      Inc(Y, M.Spacing)
    end
  else
    for I := 0 to M.Last do
    begin
      if M.Selected = I then
        ColorShift := 8
      else
        ColorShift := 0;
      DrawText(M.X1 + $14, Y, M.Lines[I]);
      Inc(Y, M.Spacing)
    end;
  MenuKept := True
end;

{ 2:259B. The bonus levels in turn (BONUSMAP.000 up to 060, missing ones skipped) with Episode 0, until they run
  out or the player quits (LevelExit 8); then their statistics: stages finished, gems and the average time left.
  Episode is left at 999. Times has room for 27 stages only. }
procedure BonusRounds;
var
  S: String[20];
  Times: array[0..26] of Integer;
  Gems, I, Count, Avg: Integer;
begin
  Episode := 0;
  BonusLevel := 0;
  Count := 0;
  Gems := 0;
  GraphicsMode;
  repeat
    Str(BonusLevel, S);
    if S[0] = #1 then
      S := '0' + S;
    S := 'BONUSMAP.0' + S;
    if not DataExists(S) then
      repeat
        Inc(BonusLevel);
        Str(BonusLevel, S);
        if S[0] = #1 then
          S := '0' + S;
        S := 'BONUSMAP.0' + S
      until DataExists(S) or (BonusLevel > $3C);
    if BonusLevel > $3C then
    begin
      LevelExit := 0;
      Break
    end;
    TimeLeft := $78;
    SavedTime := TimeLeft;
    LoadingScreen(2);
    PlayBonus;
    if LevelExit = 0 then
    begin
      Inc(BonusLevel);
      Times[Count] := SavedTime;        { from the 28th stage on, over S beside it: as in the exe }
      Inc(Count);
      Inc(Gems, BonusGems)
    end;
    if SoundOn and SongLoaded then
      SetMusicVolume(0)
  until LevelExit = 8;
  MainMenuDef.Selected := 0;
  MenuLoad := True;
  MenuKept := False;
  PlasmaOn := False;
  InitMenu;
  MenuKept := True;
  ClearScreen(BufferSelectors[6]);
  ClearScreen(BufferSelectors[7]);
  ClearScreen(BufferSelectors[8]);
  MenuBox($28, $28, $118, $A0);
  DrawBox($36, $46, $D4, $3C, $F2, $F1);
  CurrentFont := 0;
  AllCaps := False;
  ColorShift := 0;
  DrawText($3A, $29, 'bonus round statistics');
  AllCaps := True;
  DrawText($48, $4A, 'stages finished');
  Str(Count, S);
  DrawText($DC, $4A, S);
  DrawText($48, $5A, 'total gems');
  Str(Gems, S);
  DrawText($DC, $5A, S);
  Avg := 0;
  if Count > 0 then
  begin
    for I := 0 to Count - 1 do
      Inc(Avg, Times[I]);
    Avg := Avg div Count
  end;
  DrawText($48, $6A, 'avg time');
  S := Chr(Avg div 60 + $30) + ':' + Chr(Avg mod 60 div 10 + $30) + Chr(Avg mod 10 + $30);
  DrawText($DC, $6A, S);
  PlasmaOn := True;
  ColorShift := 8;
  DrawText($38, $8C, 'press any key to continue');
  Episode := 999;
  ShowPlasma;
  CopyScreen(DrawScreen, BufferSelectors[4]);
  WaitMenuKey;
  FadeOut($F)
end;

{ 2:28EB. When M's lit line has moved: the old line plain and the new one lit, on the screen. }
procedure MoveSelection(var M: TMenu); near;
var
  Unused: array[1..3] of Word;
begin
  if M.Selected <> M.Previous then
  begin
    DrawScreen := SegA000;
    ColorShift := 0;
    DrawText(M.X1 + $14, M.Y1 + $18 + M.Previous * M.Spacing, M.Lines[M.Previous]);
    Unread1D5A := $FF;
    Unread1D58 := $1F;
    ColorShift := 8;
    DrawText(M.X1 + $14, M.Y1 + $18 + M.Selected * M.Spacing, M.Lines[M.Selected]);
    M.Previous := M.Selected
  end
end;

{ 2:29A1. Asks Question in a box with YES and NO, the chosen one flashing: 1 yes, 0 no, -1 Esc. Left and right
  choose, Enter or the joystick's button takes the choice; Y, Z (a German keyboard's Y) and N answer at once. }
function AskYesNo(Question: String): Integer; near;
var
  Y, Y1, Y2, X1, X2, Answer, Unused, W: Integer;
  Frame: Word;
begin
  Y := $5A;
  SaveScreen(3);
  DrawScreen := BufferSelectors[6];
  AllCaps := False;
  W := TextWidth(Question);
  W := W + $28;
  if W > $140 then
    W := $140;
  Y1 := Y;
  Y2 := Y + $2E;
  X1 := $A0 - W div 2;
  X2 := W div 2 + $9E;
  MenuBox(X1, Y1, X2, Y2);
  ColorShift := 0;
  DrawText(X1 + $14, Y, Question);
  AllCaps := True;
  ColorShift := 8;
  DrawText(X1 + $14, Y + $18, 'YES');
  DrawText(X2 - $28, Y + $18, 'NO');
  ShowPlasma;
  Answer := 1;
  Frame := 0;
  DrawScreen := SegA000;
  FillBytes(@Keys, $60, 0);
  repeat
    if Answer = 1 then
    begin
      if Frame < 8 then
        ColorShift := 0
      else
        ColorShift := 8;
      DrawText(X1 + $14, Y + $18, 'YES');
      ColorShift := 8;
      DrawText(X2 - $28, Y + $18, 'NO')
    end
    else if Answer = 0 then
    begin
      ColorShift := 8;
      DrawText(X1 + $14, Y + $18, 'YES');
      if Frame < 8 then
        ColorShift := 0
      else
        ColorShift := 8;
      DrawText(X2 - $28, Y + $18, 'NO')
    end;
    Inc(Frame);
    { an AND in place, as in the exe }
    asm
      and Frame,$F
    end;
    if JoystickOn = 1 then
    begin
      ReadJoystick;
      if JoyButton then
        Break
    end
    else
      JoyX := 0;
    if Keys[75] or (JoyX = -1) then
    begin
      Answer := 1;
      Keys[75] := False
    end
    else if Keys[77] or (JoyX = 1) then
    begin
      Answer := 0;
      Keys[77] := False
    end
    else if Keys[1] then
    begin
      EscPressed := True;
      Answer := -1;
      Break
    end
    else if Keys[21] or Keys[44] then
    begin
      Answer := 1;
      Break
    end
    else if Keys[49] then
    begin
      Answer := 0;
      Break
    end
    else if Keys[28] then
      Break;
    DrawPlasma(SegA000)
  until False;
  FillBytes(@Keys, $60, 0);
  DrawScreen := BufferSelectors[6];
  RestoreScreen(3);
  ShowPlasma;
  AskYesNo := Answer
end;

{ 2:2C4B. Waits on menu M for a key (or the joystick), moving its lit line (Home and End too): Key gets $457 for
  Enter, Space or the button, -11 left, 11 right, -111 Esc, and $BBE when the main menu (Kind $FF) has idled for
  700 rounds. }
procedure MenuInput(var M: TMenu; var Key: Integer); near;
var
  Unused: Integer;
  Idle: Word;
begin
  Key := 0;
  Unread1D58 := $1F;
  Unread1D5A := $FF;
  SavedTime := 0;
  if JoystickOn = 1 then
  begin
    ReadJoystick;
    MenuJoyY := JoyY
  end;
  Idle := 0;
  repeat
    DrawPlasma(SegA000);
    if M.Kind = $FF then
      ShowMainMenu
    else
      MoveSelection(M);
    Inc(Idle);
    if JoystickOn = 1 then
      if (TicksLeft and $F) <> (SavedTime and $F) then
      begin
        SavedTime := TicksLeft;
        ReadJoystick;
        if (JoyY = 1) and (MenuJoyY <> 1) then
        begin
          Inc(M.Selected);
          PlayJumpSample(1);
          RetraceClick;
          Idle := 0;
          if M.Selected > M.Last then
            M.Selected := 0;
          MenuJoyY := 1;
          Idle := 0                     { a second time, as in the exe }
        end
        else if (JoyY = -1) and (MenuJoyY <> -1) then
        begin
          Dec(M.Selected);
          PlayJumpSample(1);
          RetraceClick;
          Idle := 0;
          if M.Selected < 0 then
            M.Selected := M.Last;
          MenuJoyY := -1;
          Idle := 0                     { a second time, as in the exe }
        end
        else if JoyY = 0 then
          MenuJoyY := 0;
        if JoyY = 0 then
          if JoyX = -1 then
            Keys[75] := True
          else if JoyX = 1 then
            Keys[77] := True;
        if JoyButton then
          Key := $457
      end;
    if Keys[80] then
    begin
      Inc(M.Selected);
      if M.Selected > M.Last then
        M.Selected := 0;
      PlayJumpSample(1);
      RetraceClick;
      Idle := 0;
      Keys[80] := False
    end
    else if Keys[72] then
    begin
      Dec(M.Selected);
      if M.Selected < 0 then
        M.Selected := M.Last;
      PlayJumpSample(1);
      RetraceClick;
      Idle := 0;
      Keys[72] := False
    end
    else if Keys[75] then
    begin
      Key := -11;
      Keys[75] := False
    end
    else if Keys[77] then
    begin
      Key := 11;
      Keys[77] := False
    end
    else if Keys[71] then
    begin
      Idle := 0;
      M.Selected := 0;
      Keys[71] := False
    end
    else if Keys[79] then
    begin
      Idle := 0;
      M.Selected := M.Last;
      Keys[79] := False
    end
    else if Keys[1] then
    begin
      Key := -111;
      Keys[1] := False
    end
    else if Keys[57] or Keys[28] then
    begin
      Key := $457;
      Keys[57] := False;
      Keys[28] := False
    end;
    if (Idle > $2BC) and (M.Kind = $FF) then
    begin
      M.Selected := 0;
      Key := $BBE
    end
  until Key <> 0;
  if (Key = $457) or (Key = -111) then
    PlayJumpSample(2)
  else
    PlayJumpSample(1);
  RetraceClick;
  if (M.Kind <> $FF) and (M.Selected <> M.Previous) then
  begin
    DrawScreen := SegA000;
    ColorShift := 8;
    DrawText(M.X1 + $14, M.Y1 + $18 + M.Selected * M.Spacing, M.Lines[M.Selected]);
    M.Previous := M.Selected
  end
end;

{ 2:2F58. A box with Title and one or two lines under it, until a key. }
procedure ShowMessage(Title, Line1, Line2: String); near;
var
  Y1, Y2, X1, X2: Integer;
  Unused1, Unused2: Integer;
  W: Integer;
begin
  Y1 := $28;
  SaveScreen(3);
  DrawScreen := BufferSelectors[6];
  W := TextWidth(Title);
  if TextWidth(Line1) > W then
    W := TextWidth(Line1);
  if TextWidth(Line2) > W then
    W := TextWidth(Line2);
  W := W + $28;
  Y2 := Y1 + $2E;
  if Line2[0] <> #0 then
    Inc(Y2, $10);
  X1 := $A0 - W div 2;
  X2 := X1 + W;
  MenuBox(X1, Y1, X2, Y2);
  AllCaps := False;
  ColorShift := 8;
  DrawText(X1 + $14, Y1, Title);
  AllCaps := True;
  ColorShift := 0;
  DrawText(X1 + $14, Y1 + $1C, Line1);
  if Line2[0] <> #0 then
    DrawText(X1 + $14, Y1 + $C + $1C, Line2);
  ShowPlasma;
  WaitMenuKey;
  RestoreScreen(3);
  ShowPlasma
end;

{ 2:31D3. A key's name, by its scan code. }
function KeyName(Code: Byte): String; near;
var
  Name: String[15];
begin
  case Code of
    $02: Name := '1';
    $03: Name := '2';
    $04: Name := '3';
    $05: Name := '4';
    $06: Name := '5';
    $07: Name := '6';
    $08: Name := '7';
    $09: Name := '8';
    $0A: Name := '9';
    $0B: Name := '0';
    $0C: Name := 'MINUS';
    $0D: Name := 'PLUS';
    $0E: Name := 'Backspace';
    $0F: Name := 'TAB';
    $10: Name := 'Q';
    $11: Name := 'W';
    $12: Name := 'E';
    $13: Name := 'R';
    $14: Name := 'T';
    $15: Name := 'Y';
    $16: Name := 'U';
    $17: Name := 'I';
    $18: Name := 'O';
    $19: Name := 'P';
    $1C: Name := 'ENTER';
    $1D: Name := 'CTRL';
    $1E: Name := 'A';
    $1F: Name := 'S';
    $20: Name := 'D';
    $21: Name := 'F';
    $22: Name := 'G';
    $23: Name := 'H';
    $24: Name := 'J';
    $25: Name := 'K';
    $26: Name := 'L';
    $27: Name := ';';
    $2A: Name := 'Left Shift';
    $2B: Name := 'Back Slash';
    $2C: Name := 'Z';
    $2D: Name := 'X';
    $2E: Name := 'C';
    $2F: Name := 'V';
    $30: Name := 'B';
    $31: Name := 'N';
    $32: Name := 'M';
    $33: Name := 'COMMA';
    $34: Name := 'PERIOD';
    $35: Name := 'Slash';
    $36: Name := 'Right Shift';
    $38: Name := 'Alt';
    $39: Name := 'Space';
    $3A: Name := 'CapsLock';
    $47: Name := 'Home';
    $48: Name := 'Cursor Up';
    $49: Name := 'Pg Up';
    $4B: Name := 'Cursor Left';
    $4C: Name := '5';
    $4D: Name := 'Cursor Right';
    $4F: Name := 'End';
    $50: Name := 'Cursor Down';
    $51: Name := 'Pg Dn';
    $52: Name := 'Insert';
    $53: Name := 'Delete';
  else
    Name := 'Unknown'
  end;
  KeyName := Name
end;

{ 2:383A. Reads HISCORES. from SavePath (the current folder unless /PATH= names one), or sets the first table when
  it cannot. }
procedure LoadHiScores; near;
var
  Unused: Integer;
  F: File;

  { 2:37E4. The first table: HiNames with 10000 each. }
  procedure ClearScores; near;
  var
    I: Integer;
  begin
    for I := 0 to 9 do
      with HiScores[I] do
      begin
        Score := 10000;
        Name := HiNames[I]
      end
  end;

begin
  Assign(F, SavePath + 'HISCORES.');
  Reset(F, 1);
  BlockRead(F, HiScores, $78);
  Close(F);
  if IOResult <> 0 then
    ClearScores
end;

{ 2:38D9. Writes HISCORES. to SavePath; says so when the file or disk is write-protected. }
procedure SaveHiScores; near;
var
  F: File;
  Code: Integer;
begin
  Assign(F, SavePath + 'HISCORES.');
  Rewrite(F, 1);
  BlockWrite(F, HiScores, $78);
  Close(F);
  Code := IOResult;
  if (Code = $67) or (Code = $65) or (Code = $96) then
    ShowMessage('error', 'WRITE PROTECTED FILE', 'CANT WRITE HISCORES')
end;

{ 2:398C. The high scores' table, a row an episode: its letter, the name and the score (a point before the last
  three digits; past six, millions to two places and MIL). A negative score becomes HACKED, which the point then
  splits: HAC.KED. }
procedure ShowHiScores; near;
var
  W, I: Integer;
  P: Word;
  S: String;
begin
  SaveScreen(1);
  MenuBox($14, $F, $12C, $BE);
  CurrentFont := 0;
  AllCaps := False;
  ColorShift := 0;
  DrawText($26, $10, 'high scores');
  FillChar(Mem[DrawScreen:$4758], $10E, $F1);
  ColorShift := 8;
  DrawText($5E, $25, 'name');
  DrawText($1C, $25, 'episode');
  DrawText($F5, $25, 'score');
  ColorShift := 0;
  P := $2D00;
  for I := $24 to $BA do
  begin
    Mem[DrawScreen:P + $14 + $48] := $F1;
    Mem[DrawScreen:P + $12C - $66] := $F1;
    Inc(P, $140)
  end;
  AllCaps := True;
  for I := 0 to 9 do
  begin
    S := EpisodeChars[I];
    W := TextWidth(S) div 2;
    DrawText($36 - W, I * $C + $3C, S);
    DrawText($5E, I * $C + $3C, HiScores[I].Name);
    Str(HiScores[I].Score, S);
    if S[1] = '-' then
      S := 'HACKED';
    W := Length(S);
    if W > 6 then
      S := Copy(S, 1, W - 6) + '.' + S[W - 5] + S[W - 4] + ' MIL'
    else if W > 3 then
      S := Copy(S, 1, W - 3) + '.' + S[W - 2] + S[W - 1] + S[W];
    W := TextWidth(S);
    DrawText($124 - W, I * $C + $3C, S)
  end
end;

{ 2:3C3E. The high scores, shown until a key or for 10 seconds of the level clock (WaitMenuKeyFor). }
procedure ShowHiScoresWait; near;
begin
  ShowHiScores;
  ShowPlasma;
  WaitMenuKeyFor(10);
  RestoreScreen(1)
end;

{ Of this unit's routines, only this one has I/O checking on in the exe (it checks after its Write(#7)) }
{$I+}
{ 2:3D6F. After a game: a score better than the row of its episode (Episode) takes it, with a name typed in (the last
  one offered); else the table is shown a while. An Episode out of 0 to 9 only beeps. }
procedure EnterHiScore; near;
var
  Unused: Word;
  Better, Done, Escaped: Boolean;
  Name: String[7];
  CurX, Blink, X, Y: Integer;
  Ch: Char;

  { 2:3C53. S at X, Y on the kept screen and the shown one; CurX after it. }
  procedure PutText(X, Y, Unused: Integer; const S: String); near;
  var
    W: Integer;
    Old: Word;
  begin
    W := TextWidth(S);
    Old := DrawScreen;
    DrawScreen := BufferSelectors[6];
    DrawText(X, Y, S);
    DrawScreen := SegA000;
    DrawText(X, Y, S);
    DrawScreen := Old;
    CurX := X + W
  end;

  { 2:3CAD. A rectangle on the kept screen and the shown one. }
  procedure PutRect(X1, Y1, X2, Y2, Color: Integer); near;
  var
    Old: Word;
  begin
    Old := DrawScreen;
    DrawScreen := BufferSelectors[6];
    FillRect(X1, Y1, X2, Y2, Color);
    DrawScreen := SegA000;
    FillRect(X1, Y1, X2, Y2, Color);
    DrawScreen := Old
  end;

  { 2:3CF1. The blinking cursor, and two frames of the plasma. }
  procedure Cursor; near;
  begin
    Inc(Blink);
    if Blink > 5 then
    begin
      PutRect(CurX + 1, Y, CurX + 9, Y + 9, $10);
      if Blink > 10 then
        Blink := 0
    end
    else
      PutRect(CurX + 1, Y, CurX + 9, Y + 9, $F6);
    DrawPlasma(SegA000);
    DrawPlasma(SegA000);
    WaitRetrace
  end;

begin
  LoadHiScores;
  if (Episode < 0) or (Episode > 9) then
    Write(#7)
  else
  begin
    Better := False;
    if GameScore > HiScores[Episode].Score then
      Better := True;
    if not Better then
      ShowHiScoresWait
    else
    begin
      if LastName[0] > #7 then
        LastName[0] := #7;
      HiScores[Episode].Score := GameScore;
      HiScores[Episode].Name := LastName;
      ShowHiScores;
      ColorShift := 8;
      X := $5E;
      Y := Episode * $C + $3C;
      PutText(X, Y, 2, LastName);
      ShowPlasma;
      DrawScreen := SegA000;
      Name := LastName;
      Done := False;
      Escaped := False;
      Typing := True;
      Blink := 0;
      repeat
        PutRect(X, Y, $C5, Y + 9, $10);
        PutText(X, Y, 2, Name);
        repeat
          Cursor
        until KeyPressed;
        PlayEffect($1B);
        RetraceClick;
        Ch := ReadKey;
        case Ch of
          ' ', '0'..'9', 'a'..'z', 'A'..'Z':
            if Name[0] < #7 then
              Name := Name + UpCase(Ch);
          #8:
            if Name[0] > #0 then
              Delete(Name, Ord(Name[0]), 1);
          #13:
            Done := True;
          #27:
            Escaped := True
        end
      until Done or Escaped;
      Typing := False;
      if Done then
      begin
        LastName := Name;
        HiScores[Episode].Name := LastName;
        SaveHiScores
      end;
      PlayEffect($A);
      ColorShift := 0;
      PutRect(X, Y, $C5, Y + 9, $10);
      PutText(X, Y, 1, LastName);
      WaitMenuKeyFor($1E);
      RestoreScreen(1)
    end;
    MenuKept := False;
    MenuLoad := True
  end
end;
{$I-}

{ 2:428D. Sets the joystick up: its range while it is circled, shown on a 3 by 3 grid, then whether it is a Gravis
  gamepad. }
procedure SetupJoystick; near;
var
  Unused1, Unused2, Unused3, Key, MaxX, MaxY: Integer;

  { 2:3FBD. The joystick's box, title and two lines. }
  procedure ShowSetup; near;
  var
    Y: Integer;
  begin
    DrawScreen := BufferSelectors[6];
    MenuBox(SubMenu.X1, SubMenu.Y1, SubMenu.X2, SubMenu.Y2);
    AllCaps := False;
    Y := SubMenu.Y1;
    ColorShift := 0;
    DrawText(SubMenu.X1 + $12, Y, SubMenu.Title);
    AllCaps := True;
    Y := SubMenu.Y1 + $18;
    ColorShift := 0;
    DrawText(SubMenu.X1 + $14, Y, SubMenu.Lines[0]);
    DrawText(SubMenu.X1 + $14, Y + $E, SubMenu.Lines[1])
  end;

  { 2:4041. A block of W by H in Color on the screen (W even). }
  procedure Block(X, Y, W, H, Color: Word); near; assembler;
  asm
    mov ax,SegA000
    mov es,ax
    mov di,word ptr Y
    mov ax,di
    shl ax,8
    shl di,6
    add di,ax
    add di,word ptr X
    mov bx,word ptr H
    mov ax,word ptr Color
    mov ah,al
    mov dx,word ptr W
    shr dx,1
    mov si,dx
    shl si,1
    neg si
    add si,$140
@row:
    mov cx,dx
    rep stosw
    add di,si
    dec bx
    jne @row
  end;

  { 2:407D. The grid, the cell the joystick points at lit. }
  procedure Grid; near;
  var
    Color, Unused, GX, GY, I, J, X0, Y0, CW, CH: Integer;
  begin
    X0 := SubMenu.X1 + $14;
    Y0 := SubMenu.Y1 + $32;
    CW := (SubMenu.X2 - SubMenu.X1 - $28) div 3;
    CH := (SubMenu.Y2 - SubMenu.Y1 - $3A) div 3;
    if MaxX div 3 > RawX then
      GX := 0
    else if MaxX * 2 div 3 < RawX then
      GX := 2
    else
      GX := 1;
    if MaxY div 3 > RawY then
      GY := 0
    else if MaxY * 2 div 3 < RawY then
      GY := 2
    else
      GY := 1;
    for I := 0 to 2 do
      for J := 0 to 2 do
        if (GX = I) and (GY = J) then
        begin
          Block(CW * I + X0 + 1, CH * J + Y0 + 1, CW - 2, CH - 2, $FF);
          DrawBox(CW * I + X0, CH * J + Y0, CW, CH, $F0, $FD)
        end
        else
        begin
          if (I = 1) and (J = 1) then
            Color := $F6
          else if (I = 1) or (J = 1) then
            Color := $F5
          else
            Color := $F4;
          Block(CW * I + X0, CH * J + Y0, CW, CH, Color)
        end
  end;

begin
  if DetectJoystick = 0 then
  begin
    ShowMessage('error', 'NO JOYSTICK DETECTED !', 'CHECK IF CABLE IS CONNECTED');
    JoystickOn := 0
  end
  else
  begin
    SaveScreen(2);
    SubMenu.X1 := $14;
    SubMenu.Y1 := $3C;
    SubMenu.X2 := $C8;
    SubMenu.Y2 := $C2;
    SubMenu.Kind := 0;
    SubMenu.Spacing := $E;
    SubMenu.Selected := 0;
    SubMenu.Previous := 0;
    SubMenu.Last := 0;
    SubMenu.Title := 'setup joystick';
    SubMenu.Lines[0] := 'CIRCLE JOYSTICK';
    SubMenu.Lines[1] := 'TO CENTER IT';
    Unused3 := 0;                       { written, never read: as in the exe }
    ShowSetup;
    ShowPlasma;
    FillBytes(@Keys, $60, 0);
    KeyHit := False;
    JoystickOn := 1;
    MaxX := 0;
    MaxY := 0;
    Key := 0;
    repeat
      ReadJoystick;
      if JoyCount < 1000 then
      begin
        if RawX > MaxX then
          MaxX := RawX;
        if RawY > MaxY then
          MaxY := RawY
      end;
      Grid;
      if JoyButton then
        Key := $457;
      if KeyHit then
        Key := $457;
      DrawPlasma(SegA000)
    until Key = $457;
    if Keys[1] then
      JoystickOn := 0
    else
    begin
      JoyLeft := MaxX div 3;
      JoyRight := MaxX * 2 div 3;
      JoyUp := MaxY div 3;
      JoyDown := MaxY * 2 div 3;
      RestoreScreen(2);
      Key := AskYesNo('do you have a gravis gamepad ?');
      if Key = 1 then
        Gravis := True
      else
        Gravis := False
    end;
    FillBytes(@Keys, $60, 0);
    KeyHit := False;
    RestoreScreen(2)
  end
end;

{ 2:4473. Reads CONFIG.000 from SavePath: the joystick, the keys, the colour cycling, sound and detail. False, and
  everything as at first, when /CONFIG asked for that or the file is missing, cut short (its last four bytes are
  its length less four) or written on a machine with another processor (Test8086). Name is set and not read. }
function LoadConfig: Boolean; near;
var
  F: File;
  Size: LongInt;
  Machine: Byte;
  Unused1: LongInt;
  Unused2: Integer;
  Name: String;

  { 2:4423. The settings as at first, and the answer False. }
  procedure Defaults; near;
  begin
    LoadConfig := False;
    DefaultKeys;
    MusicVolume := $8C;
    EffectVolume := $B4;
    JoystickOn := 0;
    Gravis := False;
    Detail := 2;
    ColorCycling := 0;
    AnimateColors := False;
    SlowColors := False
  end;

begin
  Name := 'END.0SC';
  if SkipConfig <> 0 then
  begin
    Defaults;
    Exit
  end;
  Assign(F, SavePath + 'CONFIG.000');
  FileMode := 0;
  Reset(F, 1);
  if IOResult = 0 then
  begin
    Seek(F, FileSize(F) - 4);
    BlockRead(F, Size, 4);
    Inc(Size, 4);
    if IOResult <> 0 then
      Size := $0FFFFFFF;
    if FileSize(F) <> Size then
    begin
      Close(F);
      Defaults;
      Exit
    end;
    Seek(F, 0);
    BlockRead(F, JoystickOn, 1);
    BlockRead(F, Gravis, 1);
    if JoystickOn = 1 then
    begin
      Buttons[0] := JoyBit($10);
      Buttons[1] := JoyBit($20);
      Buttons[2] := JoyBit($40);
      Buttons[3] := JoyBit($80)
    end;
    BlockRead(F, KeyMap[2], 1);
    BlockRead(F, KeyMap[3], 1);
    BlockRead(F, KeyMap[0], 1);
    BlockRead(F, KeyMap[1], 1);
    BlockRead(F, KeyMap[6], 1);
    BlockRead(F, KeyMap[4], 1);
    BlockRead(F, KeyMap[5], 1);
    BlockRead(F, KeyMap[7], 1);
    BlockRead(F, JoyLeft, 2);
    BlockRead(F, JoyRight, 2);
    BlockRead(F, JoyUp, 2);
    BlockRead(F, JoyDown, 2);
    BlockRead(F, ColorCycling, 1);
    BlockRead(F, AnimateColors, 1);
    BlockRead(F, SlowColors, 1);
    BlockRead(F, MusicVolume, 1);
    BlockRead(F, EffectVolume, 1);
    BlockRead(F, SpeakerEnabled, 2);
    BlockRead(F, Detail, 2);
    BlockRead(F, Machine, 1);
    if Machine <> Test8086 then
    begin
      Close(F);
      Defaults;
      Exit
    end;
    Close(F);
    if IOResult <> 0 then
    begin
      Defaults;
      Exit
    end
    else
      LoadConfig := True
  end
  else
  begin
    Defaults;
    Exit
  end
end;

{ 2:481D. Writes CONFIG.000, its length last; says so when the disk refuses. }
procedure SaveConfig; near;
var
  F: File;
  Size, Unused: LongInt;
  Err: Integer;
begin
  Assign(F, SavePath + 'CONFIG.000');
  Rewrite(F, 1);
  BlockWrite(F, JoystickOn, 1);
  BlockWrite(F, Gravis, 1);
  BlockWrite(F, KeyMap[2], 1);
  BlockWrite(F, KeyMap[3], 1);
  BlockWrite(F, KeyMap[0], 1);
  BlockWrite(F, KeyMap[1], 1);
  BlockWrite(F, KeyMap[6], 1);
  BlockWrite(F, KeyMap[4], 1);
  BlockWrite(F, KeyMap[5], 1);
  BlockWrite(F, KeyMap[7], 1);
  BlockWrite(F, JoyLeft, 2);
  BlockWrite(F, JoyRight, 2);
  BlockWrite(F, JoyUp, 2);
  BlockWrite(F, JoyDown, 2);
  BlockWrite(F, ColorCycling, 1);
  BlockWrite(F, AnimateColors, 1);
  BlockWrite(F, SlowColors, 1);
  BlockWrite(F, MusicVolume, 1);
  BlockWrite(F, EffectVolume, 1);
  BlockWrite(F, SpeakerEnabled, 2);
  BlockWrite(F, Detail, 2);
  BlockWrite(F, Test8086, 1);
  Size := FilePos(F);
  BlockWrite(F, Size, 4);
  Close(F);
  Err := IOResult;
  if (Err = 103) or (Err = 101) or (Err = 150) then
    ShowMessage('error', 'WRITE PROTECTED FILE', 'CANT WRITE CONFIG')
  else if Err <> 0 then
    ShowMessage('error', 'ERROR WHILE SAVING CONFIGURATION', '')
end;

{ 2:4E2B. The custom key setup: the keys' names beside their lines; a line takes the next key pressed and the lit
  line moves on. DONE or Esc leaves when no two keys are the same. }
procedure KeysMenu; near;
var
  Done: Boolean;
  Unused1: Integer;
  Key: Integer;
  Unused2: array[0..3] of Integer;

  { 2:4A9F. The keys' names beside their lines, the one being set lit. }
  procedure ShowKeys; near;
  var
    Y, Unused: Integer;
  begin
    DrawScreen := BufferSelectors[6];
    Y := SubMenu.Y1 + 4 + $14 + SubMenu.Spacing;
    if (Key = $457) and (SubMenu.Selected = 1) then
      ColorShift := 8
    else
      ColorShift := 0;
    DrawText(SubMenu.X1 + $78, Y, KeyName(KeyMap[2]));
    Inc(Y, SubMenu.Spacing);
    if (Key = $457) and (SubMenu.Selected = 2) then
      ColorShift := 8
    else
      ColorShift := 0;
    DrawText(SubMenu.X1 + $78, Y, KeyName(KeyMap[3]));
    Inc(Y, SubMenu.Spacing);
    if (Key = $457) and (SubMenu.Selected = 3) then
      ColorShift := 8
    else
      ColorShift := 0;
    DrawText(SubMenu.X1 + $78, Y, KeyName(KeyMap[0]));
    Inc(Y, SubMenu.Spacing);
    if (Key = $457) and (SubMenu.Selected = 4) then
      ColorShift := 8
    else
      ColorShift := 0;
    DrawText(SubMenu.X1 + $78, Y, KeyName(KeyMap[1]));
    Inc(Y, SubMenu.Spacing);
    if (Key = $457) and (SubMenu.Selected = 5) then
      ColorShift := 8
    else
      ColorShift := 0;
    DrawText(SubMenu.X1 + $78, Y, KeyName(KeyMap[6]));
    Inc(Y, SubMenu.Spacing);
    if (Key = $457) and (SubMenu.Selected = 6) then
      ColorShift := 8
    else
      ColorShift := 0;
    DrawText(SubMenu.X1 + $78, Y, KeyName(KeyMap[4]));
    Inc(Y, SubMenu.Spacing);
    if (Key = $457) and (SubMenu.Selected = 7) then
      ColorShift := 8
    else
      ColorShift := 0;
    DrawText(SubMenu.X1 + $78, Y, KeyName(KeyMap[5]));
    ShowPlasma;
    MenuKept := True
  end;

  { 2:4C97. The next key pressed (not Left Shift or Esc), the plasma moving meanwhile. }
  function GetKey: Byte; near;
  var
    Code: Integer;
  begin
    DrawMenuLines(SubMenu);
    ShowKeys;
    ShowPlasma;
    Key := 0;
    FillBytes(@Keys, $60, 0);
    Code := 0;
    repeat
      Inc(Code);
      if Code > $58 then
      begin
        DrawPlasma(SegA000);
        Code := 0
      end
    until Keys[Code] and (Code <> $2A) and (Code <> 1);
    Keys[Code] := False;
    GetKey := Code
  end;

  { 2:4D41. Done unless two of the keys are the same. }
  procedure CheckKeys; near;
  var
    K: array[0..6] of Byte;
    I, J: Integer;
    Ok: Boolean;
  begin
    K[0] := KeyMap[2];
    K[1] := KeyMap[3];
    K[2] := KeyMap[0];
    K[3] := KeyMap[1];
    K[4] := KeyMap[6];
    K[5] := KeyMap[4];
    K[6] := KeyMap[5];
    Ok := True;
    for I := 1 to 6 do
      for J := 0 to I - 1 do
        if K[I] = K[J] then
          Ok := False;
    if Ok then
      Done := True
    else
    begin
      ShowMessage('key setup error', 'YOU USED THE SAME KEY TWICE !', 'TRY AGAIN');
      SubMenu.Selected := 0
    end
  end;

begin
  SaveScreen(1);
  SubMenu.X1 := $28;
  SubMenu.Y1 := $2A;
  SubMenu.X2 := $118;
  SubMenu.Y2 := $C3;
  SubMenu.Spacing := $E;
  SubMenu.Kind := 0;
  SubMenu.Selected := 0;
  SubMenu.Previous := 0;
  SubMenu.Last := 8;
  SubMenu.Title := 'custom key setup';
  SubMenu.Lines[0] := 'LOAD DEFAULT KEYS';
  SubMenu.Lines[1] := 'LEFT';
  SubMenu.Lines[2] := 'RIGHT';
  SubMenu.Lines[3] := 'UP';
  SubMenu.Lines[4] := 'DOWN';
  SubMenu.Lines[5] := 'JUMP';
  SubMenu.Lines[6] := 'FIRE';
  SubMenu.Lines[7] := 'SPECIAL';
  SubMenu.Lines[8] := 'DONE';
  DrawMenu(SubMenu);
  ShowKeys;
  ShowPlasma;
  Done := False;
  repeat
    MenuInput(SubMenu, Key);
    DrawMenuLines(SubMenu);
    ShowKeys;
    ShowPlasma;
    if Key = -$6F then
      CheckKeys
    else if Key = $457 then
      case SubMenu.Selected of
        0: DefaultKeys;
        1:
          begin
            KeyMap[2] := GetKey;
            Inc(SubMenu.Selected)
          end;
        2:
          begin
            KeyMap[3] := GetKey;
            Inc(SubMenu.Selected)
          end;
        3:
          begin
            KeyMap[0] := GetKey;
            Inc(SubMenu.Selected)
          end;
        4:
          begin
            KeyMap[1] := GetKey;
            Inc(SubMenu.Selected)
          end;
        5:
          begin
            KeyMap[6] := GetKey;
            Inc(SubMenu.Selected)
          end;
        6:
          begin
            KeyMap[4] := GetKey;
            Inc(SubMenu.Selected)
          end;
        7:
          begin
            KeyMap[5] := GetKey;
            Inc(SubMenu.Selected)
          end;
        8: CheckKeys
      end;
    DrawMenuLines(SubMenu);
    ShowKeys;
    ShowPlasma
  until Done;
  RestoreScreen(1)
end;

{ 2:5035. The saved games (SAVE.0 to SAVE.3, each with its name) to choose one from: its number, or -1. A file
  whose 16-byte name is not capitals, digits and spaces, or not followed by $1A, shows as EMPTY. }
function LoadMenu: Integer; near;
var
  C, I: Integer;
  Names: array[0..3] of String[20];
  S: SearchRec;
  F: File;
  Unused1: array[0..255] of Byte;       { a string's room }
  Key, Unused2: Integer;
  Done: Boolean;
begin
  FindFirst(SavePath + 'SAVE.?', $20, S);
  for I := 0 to 3 do
    Names[I] := 'EMPTY';
  while DosError = 0 do
  begin
    { no check below 0: a SAVE.? whose last character is below '0' writes before Names, as in the exe }
    I := Ord(S.Name[6]) - $30;
    if I <= 3 then
    begin
      Assign(F, SavePath + S.Name);
      Reset(F, 1);
      BlockRead(F, Names[I][1], 16);
      Names[I][0] := #16;
      BlockRead(F, SaveMark, 1);
      Close(F);
      Key := 0;
      if SaveMark <> $1A then
        Key := 1
      else
        for C := 1 to 16 do
          if not (Names[I][C] in [' ', '0'..'9', 'A'..'Z']) then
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
    FindNext(S)
  end;
  SubMenu.Title := 'select game to load';
  SubMenu.X1 := $3C;
  SubMenu.X2 := $118;
  SubMenu.Y1 := $28;
  SubMenu.Y2 := $92;
  SubMenu.Last := 4;
  SubMenu.Kind := 0;
  SubMenu.Spacing := $E;
  SubMenu.Selected := 0;
  SubMenu.Previous := SubMenu.Selected;
  { Names[4] lies past the array; that line is written over next }
  for I := 0 to 4 do
    SubMenu.Lines[I] := Names[I];
  SubMenu.Lines[4] := 'QUIT BACK TO MENU';
  SaveScreen(1);
  DrawMenu(SubMenu);
  ShowPlasma;
  Done := False;
  repeat
    MenuInput(SubMenu, Key);
    DrawMenuLines(SubMenu);
    ShowPlasma;
    if Key = $457 then
    begin
      if SubMenu.Selected = 4 then
        Break
      else if Names[SubMenu.Selected] <> 'EMPTY' then
        Break
    end
    else if Key = -$6F then
    begin
      SubMenu.Selected := 4;
      Break
    end;
    DrawMenuLines(SubMenu);
    ShowPlasma
  until Done;
  RestoreScreen(1);
  if SubMenu.Selected = 4 then
    SubMenu.Selected := -1;
  LoadMenu := SubMenu.Selected
end;

{ 2:52E5. MenuBox for the difficulty and episode screens: the same box in fixed colours, its rims filled ($15)
  rather than shaded, two corner pixels $38. }
procedure FrameBox(X1, Y1, X2, Y2: Integer); near;
begin
  FillRect(X1 + 4, Y1 + $15, X2 - 4, Y2 - 4, $10);
  DrawBox(X1 + 4, Y1 + $15, X2 - 4 + 1 - (X1 + 4), Y2 - 4 - (Y1 + $14), $1C, $24);
  FillRect(X1 + 4, Y2 - 3, X2 - 4, Y2, $15);
  FillRect(X1, Y1 + $15, X1 + 3, Y2, $15);
  FillRect(X2 - 3, Y1 + $15, X2, Y2, $15);
  FillRect(X1, Y1, X2, Y1 + $14, $15);
  DrawBox(X1, Y1 - 1, X2 - X1 + 2, Y2 + 2 - Y1, $24, $1C);
  Mem[DrawScreen:(Y1 - 1) * $140 + X1] := $38;
  Mem[DrawScreen:X2 - 4 + (Y2 - 4) * $140] := $38
end;

{ 2:5BDB. The difficulty menu, a picture for each line (four in buffer 9, in a 2 by 2 grid). A move morphs the shown
  picture into the new one; leaving scatters it to its frame's edges (Esc) or draws it into the middle. Difficulty
  gets 0 to 3, or $FF for Esc; the fourth (turbo) sets FullUnchain. }
procedure DifficultyMenu; near;
var
  Dir, Key, Unused1, Unused2: Integer;
  Done: Boolean;
  Old, Unused3, Unused4, Unused5, A, B, T: Integer;

  { 2:58BF. Animates the picture shown at Dest: the one at From in MorphPic's buffer flies pixel by pixel into the
    one at To (Kind 0), out to the frame's edges (1) or into its middle (2). Each of the 32 frames, kept in
    MorphSel's buffers, starts as the screen behind; every pixel's path is plotted into all of them, and then they
    are shown in turn. }
  procedure Morph(Kind, Dest, From, To_: Word); near;
  var
    Src, Sel, Ofs: Word;
    { 2:53FF. One pixel's way over the 32 frames: from X1, Y1 in colour C1 to X2, Y2 in colour C2, a 32nd of the
      way a frame in 8.8 fixed point. A frame is 128 pixels wide; five to a buffer, $3200 bytes apart. }
    procedure Plot(X1, Y1, C1, X2, Y2, C2: Integer); near; assembler;
    asm
      mov ax,word ptr X2
      sub ax,word ptr X1
      shl ax,8
      sar ax,5
      mov di,ax
      mov dx,word ptr X1
      shl dx,8
      add dx,ax
      mov ax,word ptr Y2
      sub ax,word ptr Y1
      shl ax,8
      sar ax,5
      mov si,ax
      mov cx,word ptr Y1
      shl cx,8
      add cx,ax
      mov ax,word ptr C2
      sub ax,word ptr C1
      shl ax,8
      sar ax,5
      push bp
      mov bp,word ptr C1
      shl bp,8
      add bp,ax
      xchg bp,ax
      mov es,word ptr MorphSel[0]
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx+$3200],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx+$6400],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx-$6A00],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx-$3800],ah
      add cx,si
      add dx,di
      add ax,bp
      mov es,word ptr MorphSel[2]
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx+$3200],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx+$6400],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx-$6A00],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx-$3800],ah
      add cx,si
      add dx,di
      add ax,bp
      mov es,word ptr MorphSel[4]
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx+$3200],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx+$6400],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx-$6A00],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx-$3800],ah
      add cx,si
      add dx,di
      add ax,bp
      mov es,word ptr MorphSel[6]
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx+$3200],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx+$6400],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx-$6A00],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx-$3800],ah
      add cx,si
      add dx,di
      add ax,bp
      mov es,word ptr MorphSel[8]
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx+$3200],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx+$6400],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx-$6A00],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx-$3800],ah
      add cx,si
      add dx,di
      add ax,bp
      mov es,word ptr MorphSel[10]
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx+$3200],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx+$6400],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx-$6A00],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx-$3800],ah
      add cx,si
      add dx,di
      add ax,bp
      mov es,word ptr MorphSel[12]
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx],ah
      add cx,si
      add dx,di
      add ax,bp
      mov bh,ch
      mov bl,dh
      add bl,bl
      shr bx,1
      mov byte ptr es:[bx+$3200],ah
      pop bp
    end;

    { 2:56B1. The next pixel of the old picture, in order. }
    procedure StepFrom; near;
    begin
      Inc(FromX);
      if FromX > $7F then
      begin
        Inc(FromY);
        if FromY >= $63 then
          FromEnd := -1
        else
          Inc(FromOfs, $140);
        FromX := 0
      end
    end;

    { 2:56E1. The old picture's next pixel that is not clear, row by row, its column taken from ShadeTable2's
      shuffle at X + Y; once the rows are done, pixels again from rows the table's second half picks (Kind 0 goes
      on until both pictures are done). }
    procedure NextFrom(Pic: Word); near; assembler;
    asm
      mov ax,MorphPic
      mov es,ax
      mov di,FromOfs
      mov cx,FromX
      mov dx,FromY
      mov bx,cx
      add bx,dx
      and bx,$7F
      mov bl,byte ptr ShadeTable2[bx]
      mov ax,FromEnd
      cmp ax,$FFFF
      je @pickedNext
@nextPixel:
      inc cx
      cmp cx,$7F
      jle @testPixel
      xor cx,cx
      inc dx
      cmp dx,$63
      jb @nextRow
      mov FromEnd,$FFFF
      jmp @pickedNext
@nextRow:
      add di,$140
@testPixel:
      mov bx,cx
      add bx,dx
      and bx,$7F
      mov bl,byte ptr ShadeTable2[bx]
      cmp byte ptr es:[bx + di],0
      je @nextPixel
      jmp @found
@pickedNext:
      inc cx
      cmp cx,$7F
      jle @pickedTest
      xor cx,cx
      inc dx
@pickedTest:
      mov si,cx
      add si,dx
      and si,$7F
      add si,offset ShadeTable2
      mov dl,byte ptr [si+$80]
      mov ax,dx
      mov di,ax
      shl di,6
      shl ax,8
      add di,ax
      add di,word ptr Pic
      mov bx,cx
      add bx,dx
      and bx,$7F
      mov bl,byte ptr ShadeTable2[bx]
      cmp byte ptr es:[bx + di],0
      je @pickedNext
@found:
      mov al,byte ptr es:[bx + di]
      xor ah,ah
      mov FromColor,ax
      mov FromOfs,di
      mov FromCol,bx
      mov FromX,cx
      mov FromY,dx
    end;

    { 2:578D. The same for the new picture, its shuffle taken $40 further on. }
    procedure NextTo(Pic: Word); near; assembler;
    asm
      mov ax,MorphPic
      mov es,ax
      mov di,ToOfs
      mov cx,ToX
      mov dx,ToY
      mov bx,cx
      add bx,dx
      add bx,$40
      and bx,$7F
      mov bl,byte ptr ShadeTable2[bx]
      mov ax,ToEnd
      cmp ax,$FFFF
      je @pickedNext
@nextPixel:
      inc cx
      cmp cx,$7F
      jle @testPixel
      xor cx,cx
      inc dx
      cmp dx,$63
      jb @nextRow
      mov ToEnd,$FFFF
      jmp @pickedNext
@nextRow:
      add di,$140
@testPixel:
      mov bx,cx
      add bx,dx
      add bx,$40
      and bx,$7F
      mov bl,byte ptr ShadeTable2[bx]
      cmp byte ptr es:[bx + di],0
      je @nextPixel
      jmp @found
@pickedNext:
      inc cx
      cmp cx,$7F
      jle @pickedTest
      xor cx,cx
      inc dx
@pickedTest:
      mov si,cx
      add si,dx
      and si,$7F
      add si,offset ShadeTable2
      mov dl,byte ptr [si+$80]
      mov ax,dx
      mov di,ax
      shl di,6
      shl ax,8
      add di,ax
      add di,word ptr Pic
      mov bx,cx
      add bx,dx
      add bx,$40
      and bx,$7F
      mov bl,byte ptr ShadeTable2[bx]
      cmp byte ptr es:[bx + di],0
      je @pickedNext
@found:
      mov al,byte ptr es:[bx + di]
      xor ah,ah
      mov ToColor,ax
      mov ToOfs,di
      mov ToCol,bx
      mov ToX,cx
      mov ToY,dx
    end;

    { 2:5842. Steps on one pixel of the old picture, clear or not, as StepFrom does (but once past the last row, to
      a row from ShadeTable2's second half); also sets FromCol, which Kind 1 and 2 do not use. }
    procedure NextPixel; near; assembler;
    asm
      inc FromX
      mov ax,FromEnd
      cmp ax,$FFFF
      je @pickedRow
      mov ax,FromX
      cmp ax,$7F
      jle @setColumn
      mov FromX,0
      inc FromY
      mov ax,FromY
      cmp ax,$63
      jb @nextRow
      mov FromEnd,$FFFF
      jmp @pickedRow
@nextRow:
      add FromOfs,$140
      jmp @setColumn
@pickedRow:
      mov di,FromY
      add di,FromX
      and di,$7F
      mov bx,offset ShadeTable2
      mov bl,byte ptr [bx + di + $80]
      xor bh,bh
      mov FromY,bx
      mov di,bx
      shl di,8
      shl bx,6
      add di,bx
      add di,word ptr From
      mov FromOfs,di
@setColumn:
      mov di,FromY
      add di,FromX
      and di,$7F
      mov bx,offset ShadeTable2
      mov al,byte ptr [bx + di]
      xor ah,ah
      mov FromCol,ax
    end;

  begin
    for Frame := 0 to $1F do
    begin
      Sel := MorphSel[Frame div 5];
      Ofs := Frame mod 5 * $3200 + 2 + $80;
      Src := BufferSelectors[6];
      { the frame starts as the screen behind Dest, from buffer 6: 98 rows of 128 }
      asm
        mov dx,ds
        mov es,word ptr Sel
        mov di,word ptr Ofs
        mov si,word ptr Dest
        mov ds,word ptr Src
        mov bx,$62
        cld
@copyRow:
        mov cx,$20
        db $66; rep movsw
        add si,$C0
        dec bx
        jne @copyRow
        mov ds,dx
      end
    end;
    FromX := 0;
    FromY := 0;
    FromOfs := From;
    ToX := 0;
    ToY := 0;
    ToOfs := To_;
    MorphPic := BufferSelectors[9];
    if Kind = 0 then
    begin
      FromEnd := 1;
      ToEnd := 1;
      repeat
        NextFrom(From);
        NextTo(To_);
        Plot(FromCol, FromY, FromColor, ToCol, ToY, ToColor)
      until (FromEnd = -1) and (ToEnd = -1)
    end
    else if Kind = 1 then
    begin
      FromEnd := 1;
      repeat
        while (FromY < $63) and (Mem[MorphPic:FromX + FromOfs] = 0) do
          StepFrom;
        FromColor := Mem[MorphPic:FromX + FromOfs];
        if Random(2) = 0 then
        begin
          if Random(2) = 0 then
            ToX := $7F
          else
            ToX := 0;
          ToY := Random($64)
        end
        else
        begin
          ToX := Random($80);
          ToY := Random(2) * $63
        end;
        Plot(FromX, FromY, FromColor, ToX, ToY, FromColor);
        NextPixel
      until FromEnd = -1
    end
    else
    begin
      FromEnd := 1;
      repeat
        while (FromY < $63) and (Mem[MorphPic:FromX + FromOfs] = 0) do
          StepFrom;
        FromColor := Mem[MorphPic:FromX + FromOfs];
        Plot(FromX, FromY, FromColor, $40, $32, FromColor);
        NextPixel
      until FromEnd = -1
    end;
    Sel := BufferSelectors[6];
    { 80 rows of 32 pixels from buffer 6 onto the screen, from 32 rows below Dest and 32 pixels left of it: the
      difficulty lines' left ends, as buffer 6 has them, the new line lit and the old one plain }
    asm
      mov dx,ds
      cld
      mov es,SegA000
      mov di,word ptr Dest
      add di,$27E0
      mov si,di
      mov ds,word ptr Sel
      mov bx,$50
@restoreRow:
      mov cx,$10
      rep movsw
      add di,$120
      add si,$120
      dec bx
      jne @restoreRow
      mov ds,dx
    end;
    for Frame := 0 to $1F do
    begin
      Sel := MorphSel[Frame div 5];
      Ofs := Frame mod 5 * $3200 + 2 + $80;
      { the frame's 98 rows of 112 onto the screen at Dest, a retrace apart }
      asm
        mov dx,ds
        mov es,SegA000
        mov di,word ptr Dest
        mov si,word ptr Ofs
        mov ds,word ptr Sel
        mov bx,$62
        cld
@showRow:
        mov cx,$1C
        db $66; rep movsw
        add di,$D0
        add si,$10
        dec bx
        jne @showRow
        mov ds,dx
      end;
      WaitRetrace
    end
  end;

  { 2:5B72. A picture of 112 by 98 from Sel:Ofs onto the screen at Dest, its clear pixels left out. }
  procedure ShowPicture(Dest, Sel, Ofs: Word); near; assembler;
  asm
    mov dx,ds
    mov es,SegA000
    mov di,word ptr Dest
    mov si,word ptr Ofs
    mov ds,word ptr Sel
    mov bx,$62
    cld
@row:
    mov cx,$38
@pixelPair:
    lodsw
    or al,al
    je @lowDone
    mov byte ptr es:[di],al
@lowDone:
    or ah,ah
    je @highDone
    mov byte ptr es:[di+1],ah
@highDone:
    add di,2
    dec cx
    jne @pixelPair
    add di,$D0
    add si,$D0
    dec bx
    jne @row
    mov ds,dx
  end;

begin
  InMainMenu := False;
  SubMenu.Title := 'select difficulty';
  SubMenu.X1 := $50;
  SubMenu.X2 := $F2;
  SubMenu.Y1 := $3C;
  SubMenu.Y2 := $B4;
  SubMenu.Last := 3;
  SubMenu.Kind := $F0;
  SubMenu.Spacing := $E;
  SubMenu.Selected := 1;
  SubMenu.Previous := SubMenu.Selected;
  SubMenu.Lines[0] := 'EASY';
  SubMenu.Lines[1] := 'MEDIUM';
  SubMenu.Lines[2] := 'HARD';
  SubMenu.Lines[3] := 'TURBO';
  { ShadeTable2 as the dissolve's order: the columns 0 to 127 shuffled, then in its second half rows 0 to 98
    (128 of them, some twice) shuffled }
  for Index := 0 to $7F do
    ShadeTable2[Index] := Index and $7F;
  for Index := 0 to $FF do
  begin
    A := Random($80);
    B := Random($80);
    T := ShadeTable2[A];
    ShadeTable2[A] := ShadeTable2[B];
    ShadeTable2[B] := T
  end;
  for Index := 0 to $7F do
    ShadeTable2[Index + $80] := Index mod $63;
  for Index := 0 to $FF do
  begin
    A := Random($80);
    B := Random($80);
    T := ShadeTable2[A + $80];
    ShadeTable2[A + $80] := ShadeTable2[B + $80];
    ShadeTable2[B + $80] := T
  end;
  MorphSel[0] := BufferSelectors[1];
  MorphSel[1] := BufferSelectors[2];
  MorphSel[2] := BufferSelectors[3];
  MorphSel[3] := BufferSelectors[14];
  MorphSel[4] := BufferSelectors[11];
  MorphSel[5] := BufferSelectors[12];
  MorphSel[6] := BufferSelectors[13];
  FadeOut($F);
  ClearScreen(SegA000);
  Move(MainPalette, Gradient, $30);
  Move(MainPalette[$F0], Gradient[$F0], $30);
  DrawScreen := BufferSelectors[6];
  ClearScreen(DrawScreen);
  Done := False;
  Difficulty := 1;
  Dir := 0;
  FrameBox(SubMenu.X1, SubMenu.Y1, SubMenu.X2, SubMenu.Y2);
  CurrentFont := 0;
  AllCaps := False;
  ColorShift := 0;
  DrawText(SubMenu.X1 + 8, SubMenu.Y1, SubMenu.Title);
  AllCaps := True;
  DrawBox(SubMenu.X1 + $10, SubMenu.Y1 + $2A, $3C, $3B, $F2, $F1);
  for Index := 0 to 3 do
    DrawText(SubMenu.X1 + $14, SubMenu.Y1 + $2D + Index * $E, SubMenu.Lines[Index]);
  ShowPlasma;
  CopyScreen(DrawScreen, BufferSelectors[4]);
  ColorShift := 8;
  DrawText(SubMenu.X1 + $14, SubMenu.Y1 + $2D + Difficulty * $E, SubMenu.Lines[Difficulty]);
  DrawScreen := SegA000;
  DrawText(SubMenu.X1 + $14, SubMenu.Y1 + $2D + Difficulty * $E, SubMenu.Lines[Difficulty]);
  ColorShift := 0;
  ShowPicture(SubMenu.X2 - $72 + (SubMenu.Y1 + $A) * $140, BufferSelectors[9],
    (Difficulty and 1) * $A0 + $14 + (Difficulty and 3) shr 1 * $64 * $140);
  ClearSnow;
  Old := Difficulty;
  FadeIn(@Gradient, $1F);
  repeat
    Key := 0;
    repeat
      DrawPlasma(SegA000);
      if JoystickOn = 1 then
      begin
        if TicksLeft and $F <> SavedTime and $F then
        begin
          SavedTime := TicksLeft;
          ReadJoystick;
          if (JoyY = 1) and (MenuJoyY <> 1) then
          begin
            Dir := 1;
            MenuJoyY := 1
          end
          else if (JoyY = -1) and (MenuJoyY <> -1) then
          begin
            Dir := -1;
            MenuJoyY := -1
          end
          else if JoyY = 0 then
            MenuJoyY := 0;
          if JoyY = 0 then
            if JoyX = -1 then
              Keys[75] := True
            else if JoyX = 1 then
              Keys[77] := True
        end;
        if JoyButton then
        begin
          Done := True;
          Key := $457
        end
      end;
      if Keys[80] or Keys[77] then
      begin
        Dir := 1;
        Keys[80] := False;
        Keys[77] := False
      end
      else if Keys[72] or Keys[75] then
      begin
        Dir := -1;
        Keys[72] := False;
        Keys[75] := False
      end
      else if Keys[1] then
      begin
        Done := True;
        Difficulty := $FF;
        Dir := 0;
        Key := -$6F;
        Keys[1] := False
      end
      else if Keys[57] or Keys[28] then
      begin
        Key := $457;
        Done := True;
        Keys[57] := False;
        Keys[28] := False
      end
    until (Dir <> 0) or (Key <> 0);
    if Dir <> 0 then
    begin
      PlayJumpSample(1);
      RetraceClick;
      Old := Difficulty and 3;
      if Dir = -1 then
        if Difficulty > 0 then
          Dec(Difficulty)
        else
          Difficulty := 3;
      if Dir = 1 then
        if Difficulty < 3 then
          Inc(Difficulty)
        else
          Difficulty := 0;
      Dir := 0;
      DrawScreen := BufferSelectors[6];
      CopyScreen(BufferSelectors[4], DrawScreen);
      ColorShift := 8;
      DrawText(SubMenu.X1 + $14, SubMenu.Y1 + $2D + Difficulty * $E, SubMenu.Lines[Difficulty]);
      ColorShift := 0;
      Morph(0, SubMenu.X2 - $72 + (SubMenu.Y1 + $A) * $140, (Old and 1) * $A0 + $14 + (Old and 3) shr 1 * $64 * $140,
        (Difficulty and 1) * $A0 + $14 + (Difficulty and 3) shr 1 * $64 * $140);
      ClearSnow;
      Old := Difficulty
    end
  until Done;
  PlayJumpSample(2);
  RetraceClick;
  if Difficulty = 3 then
    FullUnchain := True
  else
    FullUnchain := False;
  if Difficulty = $FF then
  begin
    Morph(1, SubMenu.X2 - $72 + (SubMenu.Y1 + $A) * $140, (Old and 1) * $A0 + $14 + (Old and 3) shr 1 * $64 * $140, 0);
    ClearScreen(SegA000);
    SetBiosPalette(@MainPalette)
  end
  else
    Morph(2, SubMenu.X2 - $72 + (SubMenu.Y1 + $A) * $140, (Old and 1) * $A0 + $14 + (Old and 3) shr 1 * $64 * $140, 0);
  FadeOut($F);
  MenuLoad := True;
  MenuKept := False
end;

{ 2:624F. The setup menu: music and effects volume, the joystick, the keys, detail and colour cycling. }
procedure SetupMenu; near;
var
  Done: Boolean;
  Unused1, Key: Integer;
  Unused2: array[0..6] of Integer;
begin
  SoundLines;
  ColorLine;
  DetailLine;
  DrawMenu(OptionsMenu);
  DrawMenuLines(OptionsMenu);
  ShowPlasma;
  Done := False;
  repeat
    MenuInput(OptionsMenu, Key);
    DrawMenuLines(OptionsMenu);
    ShowPlasma;
    if Key = -$6F then
      Done := True
    else
      case OptionsMenu.Selected of
        0:
          if SoundOn and not SpeakerOnly then
          begin
            if Key < 0 then
              if MusicVolume <= 8 then
                MusicVolume := 0
              else
                Dec(MusicVolume, 8)
            else if Key > 0 then
            begin
              Inc(MusicVolume, 8);
              if MusicVolume > $F0 then
                MusicVolume := $F0
            end;
            SoundLines;
            if ScriptMusic then
              if MusicVolume <= 0 then
                SetMusicVolume(1)
              else
                SetMusicVolume(MusicVolume)
          end;
        1:
          if SoundOn and not SpeakerOnly then
          begin
            if Key < 0 then
              if EffectVolume <= 8 then
                EffectVolume := 1
              else
                Dec(EffectVolume, 8)
            else if Key > 0 then
            begin
              Inc(EffectVolume, 8);
              if EffectVolume > $F0 then
                EffectVolume := $F0
            end;
            SoundLines;
            if EffectVolume <= 0 then
              SetEffectVolume(1)
            else
              SetEffectVolume(EffectVolume)
          end;
        2:
          if Key = $457 then
            SetupJoystick;
        3:
          if Key = $457 then
            KeysMenu;
        4:
          begin
            if Key < 0 then
              if Detail = 0 then
                Detail := 2
              else
                Dec(Detail)
            else if Key > 0 then
              if Detail = 2 then
                Detail := 0
              else
                Inc(Detail);
            DetailLine
          end;
        5:
          begin
            if Key < 0 then
              if ColorCycling = 0 then
                ColorCycling := 2
              else
                Dec(ColorCycling)
            else if Key > 0 then
              if ColorCycling = 2 then
                ColorCycling := 0
              else
                Inc(ColorCycling);
            ColorLine
          end;
        6:
          if Key = $457 then
            Done := True
      end;
    if not Done then
    begin
      DrawMenuLines(OptionsMenu);
      ShowPlasma
    end
  until Done;
  MenuKept := False;
  ShowMainMenu
end;

{ 2:6438. The menu's screens made ready before there is a configuration (colour cycling fast). }
procedure FirstMenu; near;
begin
  ColorCycling := 0;
  ColorLine;
  MainMenuDef.Selected := 0;
  MenuLoad := True;
  MenuKept := False;
  PlasmaOn := False;
  InitMenu;
  MenuKept := True;
  ClearScreen(BufferSelectors[6]);
  ClearScreen(BufferSelectors[7]);
  ClearScreen(BufferSelectors[8])
end;

{ 2:64E4. Starts the sound card SOUNDCRD.INF names: none, the PC speaker or a card with its samples. }
procedure InitSound; near;

  { 2:64AA. Asks for SETUP to be run, and ends the program. }
  procedure NoSetup; near;
  begin
    FirstMenu;
    ShowMessage('setup', 'PLEASE RUN SETUP TO', 'CONFIGURE YOUR SOUND CARD');
    SoundOn := False;
    Halt
  end;

begin
  SoundOn := True;
  if (LoadCardInfo(SoundOptions) <> 0) or (LoadSequencer <> 0) then
    NoSetup;
  if StartDriver(Sequencer^, Card^, SoundOptions) = -1 then { the sequencer (MDRV000D.MUS), then the card's driver }
  begin
    ReleaseModules;
    NoSetup
  end;
  if SoundOn then
  begin
    DriverLoaded := True;
    SequencerState := SoundState;
    if CardName = 'NOSNDCRD' then
    begin
      SoundOn := False;
      SpeakerOnly := False;
      SpeakerEnabled := 0;
      MusicVolume := 0;
      EffectVolume := 0
    end
    else if CardName = 'PCSPEAKR' then
    begin
      SoundOn := True;
      SpeakerOnly := True;
      SpeakerEnabled := 1;
      MusicVolume := 0;
      EffectVolume := 0
    end
    else
    begin
      SpeakerOnly := False;
      SpeakerEnabled := 0;
      SoundOn := True;
      LoadJumpSamples
    end
  end
end;

{ 2:65B5. The configuration, or the setup menu the first time; then the sound. }
procedure StartSetup; near;
var
  Unused: Integer;
begin
  if not LoadConfig then
  begin
    FirstMenu;
    InitSound;
    StartMenuSong;
    SetupMenu;
    SaveConfig
  end
  else
    InitSound;
  PlasmaOn := True
end;

{ 2:6C21. The episodes: their names, and the chosen one's picture, which on a move fades in, in greys, as the last
  one slides off. Episode is set (999 for the bonus levels); Difficulty $FF for Esc; an episode that is
  not there is refused with a box. F10, F11 and F12 together choose the episode's ending scene instead
  (EndingEpisode). }
procedure EpisodeMenu; near;
var
  F: File;
  Unused1: LongInt;
  I: Integer;
  Unused2: Byte;
  Done: Boolean;
  Prev, X, Key, Dir: Integer;          { Dir: the move, -1 or 1, or for a letter key the episode chosen + 1 }
  P: Pointer;
  Shades: array[0..255] of Byte;
  Greys: array[0..255] of Byte;
  Avail: array[0..10] of Boolean;

  { 2:65DB. Mixes two pictures onto the screen's picture box (136 by 110 at $3F24 + NewOfs), in greys from colour $10
    up: NewSeg's at NewOfs by A and OldSeg's at OldOfs by B, out of 128 (386 code: fs is OldSeg, gs NewSeg) }
  procedure Blend(OldSeg, NewSeg, NewOfs, OldOfs: Word; A, B: Byte); near;
  var
    Unused, I: Integer;
  begin
    for I := 0 to $FF do
    begin
      ShadeTable[I] := Greys[I] * A shr 7 + $10;
      ShadeTable2[I] := Greys[I] * B shr 7
    end;
    asm
      mov es,SegA000
      mov ax,word ptr OldSeg
      db $8E,$E0                        { mov fs,ax }
      mov ax,word ptr NewSeg
      db $8E,$E8                        { mov gs,ax }
      xor bh,bh
      cld
      mov di,$3F24
      add di,word ptr NewOfs
      mov si,$3F24
      add si,word ptr OldOfs
      push bp
      mov bp,$6E
@row:
      mov cx,$22
@fourPixels:
      db $65,$66                        { gs: and the 32-bit prefix: mov edx,gs:[di] }
      mov dx,word ptr [di]
      db $66
      rol dx,$10
      mov bl,dl
      mov al,byte ptr ShadeTable[bx]
      db $64
      mov bl,byte ptr [si+2]
      add al,byte ptr ShadeTable2[bx]
      mov bl,dh
      mov ah,byte ptr ShadeTable[bx]
      db $64
      mov bl,byte ptr [si+3]
      add ah,byte ptr ShadeTable2[bx]
      db $66
      rol dx,$10
      db $66
      shl ax,$10
      mov bl,dl
      mov al,byte ptr ShadeTable[bx]
      db $64
      mov bl,byte ptr [si]
      add al,byte ptr ShadeTable2[bx]
      mov bl,dh
      mov ah,byte ptr ShadeTable[bx]
      db $64
      mov bl,byte ptr [si+1]
      add ah,byte ptr ShadeTable2[bx]
      db $66
      stosw
      add si,4
      loop @fourPixels
      add di,$B8
      add si,$B8
      dec bp
      jne @row
      pop bp
    end
  end;

  { 2:66B9. A picture of 134 by 110 from Src into the picture box on the screen Dest. }
  procedure PutPicture(var Src; Dest: Word); near; assembler;
  asm
    push ds
    mov es,word ptr Dest
    mov di,$3F24
    lds si,Src
    cld
    xor ax,ax
    mov dx,$6E
@row:
    mov cx,$43
    rep movsw
    add di,$BA
    dec dx
    jne @row
    pop ds
  end;

  { 2:66DD. A box with Title and three lines, until a key. }
  procedure ShowBox(const Title, Line1, Line2, Line3: String); near;
  var
    Y, Top, Bottom, X1, X2, Unused, Widest, W, Saved: Integer;
  begin
    CopyScreen(BufferSelectors[6], BufferSelectors[7]);
    CopyScreen(SegA000, BufferSelectors[6]);
    CopyScreen(BufferSelectors[6], BufferSelectors[1]);
    Saved := DrawScreen;
    Y := $46;
    DrawScreen := BufferSelectors[6];
    AllCaps := False;
    W := TextWidth(Title);
    Widest := TextWidth(Line1);
    Top := TextWidth(Line2);
    Bottom := TextWidth(Line3);
    if Bottom > Top then
      Top := Bottom;
    if Top > Widest then
      Widest := Top;
    if Widest > W then
      W := Widest;
    W := W + $28;
    if W > $140 then
      W := $140;
    Top := $46;
    Bottom := $90;
    X1 := $A0 - W div 2;
    X2 := X1 + W;
    FillRect(X1, Top, X2, Bottom, $10);
    DrawBox(X1 + 4, Top + $15, X2 - 4 + 1 - (X1 + 4), Bottom - 4 - (Top + $14), $F0, $F1);
    DrawBox(X1, Top - 1, X2 - X1 + 2, Bottom + 2 - Top, $F1, $F0);
    ColorShift := 8;
    DrawText(X1 + $14, Y, Title);
    AllCaps := True;
    ColorShift := 0;
    DrawText(X1 + $14, Y + $18, Line1);
    DrawText(X1 + $14, Y + $26, Line2);
    DrawText(X1 + $14, Y + $26 + $E, Line3);
    CopyScreen(DrawScreen, SegA000);
    WaitMenuKey;
    CopyScreen(BufferSelectors[7], BufferSelectors[6]);
    DrawPlasma(BufferSelectors[1]);
    DrawPlasma(BufferSelectors[1]);
    CopyScreen(BufferSelectors[1], SegA000);
    DrawScreen := Saved
  end;

  { 2:68E0. Whether Episode's first level and sprites are there; sets its first world (CurrentWorld) and
    its first bonus stage (BonusLevel). An Episode out of 0 to 9 wraps round first. }
  function LevelExists: Boolean; near;
  var
    S: String[3];
  begin
    if Episode < 0 then
      Episode := 9
    else if Episode > 9 then
      Episode := 0;
    case Episode of
      0:
        begin
          CurrentWorld := 0;
          BonusLevel := CurrentWorld
        end;
      1:
        begin
          CurrentWorld := 3;
          BonusLevel := CurrentWorld
        end;
      2:
        begin
          CurrentWorld := 6;
          BonusLevel := CurrentWorld
        end;
      3:
        begin
          CurrentWorld := 9;
          BonusLevel := CurrentWorld
        end;
      4:
        begin
          CurrentWorld := $C;
          BonusLevel := CurrentWorld
        end;
      5:
        begin
          CurrentWorld := $F;
          BonusLevel := $F
        end;
      6:
        begin
          CurrentWorld := $1E;
          BonusLevel := $12
        end;
      7:
        begin
          CurrentWorld := $21;
          BonusLevel := $15
        end;
      8:
        begin
          CurrentWorld := $24;
          BonusLevel := $18
        end;
      9:
        begin
          CurrentWorld := $32;
          BonusLevel := $1B
        end
    else
      CurrentWorld := -1
    end;
    PlanetNumber := 0;
    Str(CurrentWorld, S);
    if Length(S) = 1 then
      S := '00' + S
    else if Length(S) = 2 then
      S := '0' + S;
    if DataExists('LEVEL0.' + S) and DataExists('SPRITES.' + S) then
      LevelExists := True
    else
      LevelExists := False
  end;

  { 2:6A92. Fades the episodes' colours 80 to 239 to grey. }
  procedure GreyPalette; near;
  var
    I: Integer;
    Grey: Byte;
  begin
    Move(Gradient3, BlendPalette, $300);
    Move(Gradient3, EpisodePalette, $300);
    for I := $50 to $EF do
      with EpisodePalette[I] do
      begin
        Grey := (R * 30 + G * 59 + B * 11) div 100;
        R := Grey;
        G := Grey;
        B := Grey
      end;
    ApproachPalette(@EpisodePalette, $10)
  end;

  { 2:6B29. Fades the episodes' colours back from grey. }
  procedure RestorePalette; near;
  begin
    CopyBytes(@Gradient3, @EpisodePalette, $300);
    ApproachPalette(@EpisodePalette, $10)
  end;

  { 2:6B4E. Episode N's line lit: 15 rows of 146 pixels, each pixel Shade less its low three bits. }
  procedure ShadeLine(N: Integer; Shade: ShortInt); near; assembler;
  asm
    mov es,DrawScreen
    mov bx,word ptr N
    add bx,bx
    mov ax,word ptr EpisodeY[bx]
    add ax,2
    mov bx,ax
    shl ax,8
    shl bx,6
    add ax,bx
    mov di,6
    add di,ax
    mov bx,word ptr N
    add bx,bx
    add di,word ptr EpisodeX[bx]
    mov dl,byte ptr Shade
    mov bx,$F
    cld
@row:
    mov cx,$92
@pixel:
    mov al,byte ptr es:[di]
    and al,7
    mov ah,dl
    sub ah,al
    mov byte ptr es:[di],ah
    inc di
    dec cx
    jne @pixel
    add di,$AE
    dec bx
    jne @row
  end;

begin
  InMainMenu := False;
  ClearScreen(SegA000);
  OpenData('MENU.000', F);
  PackedSelector := BufferSelectors[1];
  SkipPacked(F, $300);
  SkipPacked(F, $FA00);
  SkipPacked(F, $FA00);
  SkipPacked(F, $300);
  SkipPacked(F, $FA00);
  SkipPacked(F, $FA00);
  SkipPacked(F, $300);
  SkipPacked(F, $FA00);
  ReadPacked(F, EpisodePalette, $300);
  { the rest of MENU.000: the episodes' palette and their 11 pictures, four to a buffer from buffer 2; each is read
    as 134 by 108 ($3888 bytes) but drawn as 134 by 110, its last two rows what lies after it, as in the exe }
  for I := 0 to $A do
    ReadPacked(F, Mem[BufferSelectors[I div 4 + 2]:(I and 3) * $3E80], $3888);
  Close(F);
  Move(EpisodePalette, BlendPalette, $300);
  FillChar(EpisodePalette, $30, $3F);
  EpisodePalette[0].R := 7;
  EpisodePalette[0].G := 7;
  EpisodePalette[0].B := $F;
  MakeShadeTable(@EpisodePalette, @Shades, $64);
  FillChar(Shades, $12, $12);
  Move(BlendPalette, EpisodePalette, $300);
  for I := 0 to $FF do
    Greys[I] := (EpisodePalette[I].R * 30 + EpisodePalette[I].G * 59 + EpisodePalette[I].B * 11) div 100;
  ClearScreen(BufferSelectors[8]);
  ClearScreen(BufferSelectors[9]);
  DrawScreen := BufferSelectors[6];
  ClearScreen(DrawScreen);
  DrawPlasma(DrawScreen);
  DrawPlasma(DrawScreen);
  Move(MainPalette, EpisodePalette, $30);
  Move(MainPalette[$F0], EpisodePalette[$F0], $30);
  Move(EpisodePalette, Gradient3, $300);
  FrameBox(8, $10, $138, $C4);
  CurrentFont := 0;
  AllCaps := False;
  ColorShift := 0;
  X := $A0 - TextWidth('episodes') div 2;
  DrawText(X, $10, 'episodes');
  AllCaps := True;
  for Episode := 0 to 9 do
    Avail[Episode] := LevelExists;
  Episode := 0;
  if (Avail[0] = False) and (Avail[9] = True) then
    Episode := 9;
  if DataExists('BONUS.000') then
    Avail[10] := True;
  ClearSnow;
  P := Ptr(BufferSelectors[Episode div 4 + 2], (Episode and 3) * $3E80);
  PutPicture(P^, DrawScreen);
  DrawBox($A3, $31, $88, $70, $F2, $F1);
  Prev := -1;
  for I := 0 to $A do
  begin
    if Prev = I then
      FillRect(EpisodeX[I] + 5, EpisodeY[I] + 2, EpisodeX[I] + $97, EpisodeY[I] + $10, $10);
    if Avail[I] then
      ColorShift := 0
    else
      ColorShift := 8;
    DrawText(EpisodeX[I] + 6, EpisodeY[I] + 4, EpisodeChars[I]);
    DrawText(EpisodeX[I] + $18, EpisodeY[I] + 4, EpisodeNames[I]);
    if Episode = I then
      if Avail[I] then
        ShadeLine(Episode, -9)
      else
        ShadeLine(Episode, -1)
  end;
  Prev := Episode;
  ColorShift := 0;
  DrawPlasma(DrawScreen);
  DrawPlasma(DrawScreen);
  CopyScreen(DrawScreen, SegA000);
  CopyScreen(DrawScreen, BufferSelectors[7]);
  DrawScreen := SegA000;
  EndingEpisode := 0;
  FadeIn(@EpisodePalette, $1F);
  Done := False;
  repeat
    Dir := 0;
    Key := 0;
    repeat
      DrawPlasma(SegA000);
      if JoystickOn = 1 then
      begin
        if TicksLeft and $F <> SavedTime and $F then
        begin
          SavedTime := TicksLeft;
          ReadJoystick;
          if (JoyY = 1) and (MenuJoyY <> 1) then
          begin
            Dir := 1;
            MenuJoyY := 1
          end
          else if (JoyY = -1) and (MenuJoyY <> -1) then
          begin
            Dir := -1;
            MenuJoyY := -1
          end
          else if JoyY = 0 then
            MenuJoyY := 0;
          if JoyY = 0 then
            if JoyX = -1 then
              Keys[75] := True
            else if JoyX = 1 then
              Keys[77] := True
        end;
        if JoyButton then
        begin
          Done := True;
          Key := $457
        end
      end;
      if Keys[80] or Keys[77] then
      begin
        Dir := 1;
        Keys[80] := False;
        Keys[77] := False
      end
      else if Keys[72] or Keys[75] then
      begin
        Dir := -1;
        Keys[72] := False;
        Keys[75] := False
      end
      else if Keys[1] then
      begin
        Dir := 0;
        Difficulty := $FF;
        Done := True;
        Key := -$6F;
        Keys[1] := False
      end
      else if Keys[57] or Keys[28] then
      begin
        Key := $457;
        Done := True;
        Keys[57] := False;
        Keys[28] := False
      end
      { 1 to 6, A, B, C, X and Z (and Home, End): that episode at once, its index + 1 in Dir }
      else if Keys[2] or Keys[71] then

      begin
        Key := $AF;
        Dir := 1;
        Keys[2] := False;
        Keys[71] := False
      end
      else if Keys[3] then
      begin
        Key := $AF;
        Dir := 2;
        Keys[3] := False
      end
      else if Keys[4] then
      begin
        Key := $AF;
        Dir := 3;
        Keys[4] := False
      end
      else if Keys[5] then
      begin
        Key := $AF;
        Dir := 4;
        Keys[5] := False
      end
      else if Keys[6] then
      begin
        Key := $AF;
        Dir := 5;
        Keys[6] := False
      end
      else if Keys[7] then
      begin
        Key := $AF;
        Dir := 6;
        Keys[7] := False
      end
      else if Keys[30] then
      begin
        Key := $AF;
        Dir := 7;
        Keys[30] := False
      end
      else if Keys[48] then
      begin
        Key := $AF;
        Dir := 8;
        Keys[48] := False
      end
      else if Keys[45] then
      begin
        Key := $AF;
        Dir := $A;
        Keys[45] := False
      end
      else if Keys[44] then
      begin
        Key := $AF;
        Dir := $B;
        Keys[11] := False                 { 11, not 44, as in the exe: Z stays down }
      end
      else if Keys[46] or Keys[79] then
      begin
        Key := $AF;
        Dir := 9;
        Keys[46] := False;
        Keys[79] := False
      end
      else if Keys[88] and Keys[87] and Keys[68] then
      begin
        { F12, F11 and F10 together }

        Write(#7);
        Key := $457;
        if Avail[Episode] then
          EndingEpisode := Episode + $FF;
        Keys[88] := False;
        Keys[87] := False;
        Keys[68] := False
      end
    until (Dir <> 0) or (Key <> 0);
    if EndingEpisode > 0 then
    begin
      FadeOut($F);
      Exit
    end;
    KeyHit := False;
    if Dir <> 0 then
    begin
      PlayJumpSample(1);
      RetraceClick;
      P := Ptr(BufferSelectors[Episode div 4 + 2], (Episode and 3) * $3E80);
      PutPicture(P^, BufferSelectors[8]);
      if Key <> $AF then
      begin
        Inc(Episode, Dir);
        if Episode > $A then
          Episode := 0
        else if Episode < 0 then
          Episode := $A
      end
      else
        Episode := Dir - 1;
      P := Ptr(BufferSelectors[Episode div 4 + 2], (Episode and 3) * $3E80);
      PutPicture(P^, BufferSelectors[9]);
      ClearSnow;
      for I := 0 to $A do
      begin
        if Prev = I then
          FillRect(EpisodeX[I] + 5, EpisodeY[I] + 2, EpisodeX[I] + $97, EpisodeY[I] + $10, $10);
        if Avail[I] then
          ColorShift := 0
        else
          ColorShift := 8;
        DrawText(EpisodeX[I] + 6, EpisodeY[I] + 4, EpisodeChars[I]);
        DrawText(EpisodeX[I] + $18, EpisodeY[I] + 4, EpisodeNames[I]);
        if Episode = I then
          if Avail[I] then
            ShadeLine(Episode, -9)
          else
            ShadeLine(Episode, -1)
      end;
      Prev := Episode;
      ColorShift := 0;
      DrawPlasma(SegA000);
      GreyPalette;
      I := 0;
      TimerTicks := 0;
      X := 0;
      repeat
        if Dir > 0 then
          Blend(BufferSelectors[8], BufferSelectors[9], 0, X, I + I, $80 - I - I)
        else
          Blend(BufferSelectors[8], BufferSelectors[9], 0, -X, I + I, $80 - I - I);
        if TimerTicks = 0 then
          repeat
          until TimerTicks <> 0;
        Inc(X, 2);
        Inc(I, TimerTicks);
        TimerTicks := 0
      until (I > $3F) or KeyHit or JoyButton;
      PutPicture(P^, SegA000);
      if I > $3F then
        RestorePalette
      else
      begin
        CopyBytes(@Gradient3, @EpisodePalette, $300);
        ApproachPalette(@EpisodePalette, 4)
      end;
      ClearSnow
    end;
    if (Difficulty <> $FF) and Done then
      if Episode = $A then
        Episode := 999
      else if not LevelExists then
      begin
        PlayJumpSample(2);
        RetraceClick;
        Done := False;
        ShowBox('episode not available', 'READ THE ORDER INFO TO FIND OUT', 'HOW TO PURCHASE THIS EPISODE FROM',
          'EPIC MEGAGAMES')
      end
  until Done;
  PlayJumpSample(2);
  RetraceClick;
  CurrentLevel := 0;
  FadeOut($1F);
  MenuLoad := True;
  MenuKept := False
end;

{ 2:76C4. The menus. First, when the debug command line names a MACRO slot (RecordSlot), a game recorded into it
  after the difficulty menu, or for slot 0 just played. Then the opening scene and the main menu until Quit; when
  it idles, the demos MACRO.1 to MACRO.4 in turn (the high scores shown before the second and fourth), then the
  opening scene again. Last the closing scene, and back to DOS. }
procedure MainMenu;
var
  SavedJoystick, Key: Integer;
  Quit: Boolean;
begin
  PaletteActive := False;
  ScriptMusic := False;
  StartSetup;
  if RecordSlot >= 0 then
  begin
    if RecordSlot > 0 then
    begin
      MenuKept := False;
      MenuLoad := True;
      ShowMainMenu;
      DifficultyMenu
    end
    else
    begin
      Difficulty := 1;
      FullUnchain := False
    end;
    if Difficulty <> $FF then
    begin
      MacroSlot := -RecordSlot;
      MacroPos := 0;
      PlayGame;
      MenuLoad := True;
      MenuKept := False
    end
  end;
  StartMenuSong;
  if not Debug then
  begin
    PlayScene('STARTUP.0SC', BufferSelectors[4], BufferSelectors[3], BufferSelectors[2]);
    MenuKept := False;
    MenuLoad := True
  end;
  StartMenuSong;
  Quit := False;
  MainMenuDef.Selected := 0;
  MenuLoad := True;
  MenuKept := False;
  ShowMainMenu;
  DemoNum := 1;
  repeat
    MenuInput(MainMenuDef, Key);
    ShowMainMenu;
    if Key = $BBE then
    begin
      if DemoNum > 4 then
      begin
        DemoNum := 0;
        FadeOut($F);
        PlayScene('STARTUP.0SC', BufferSelectors[4], BufferSelectors[3], BufferSelectors[2]);
        MenuKept := False;
        MenuLoad := True
      end
      else
      begin
        if (DemoNum = 2) or (DemoNum = 4) then
        begin
          Episode := 0;
          GameScore := 0;
          EnterHiScore
        end;
        MacroSlot := DemoNum;
        LoadMacro(MacroSlot);
        if MacroSlot <> -1 then
        begin
          FadeOut($F);
          StopMenuSong;
          SavedJoystick := JoystickOn;
          JoystickOn := 1;
          MacroKeys;
          NewGame;
          Difficulty := 1;
          FullUnchain := False;
          PlayOneLevel(1);
          GameKeys;
          JoystickOn := SavedJoystick;
          MenuLoad := True;
          MenuKept := False;
          StartMenuSong
        end
      end;
      Inc(DemoNum)
    end
    else if Key = -$6F then
      Quit := True
    else if Key = $457 then
      case MainMenuDef.Selected of
        0:
          begin
            if not Debug then
            begin
              CurrentLevel := 0;
              CurrentWorld := 0
            end;
            DifficultyMenu;
            if (Difficulty <> $FF) and not Debug then
            begin
              EpisodeMenu;
              if EndingEpisode > 0 then
              begin
                if EndingEpisode - $FF = 9 then
                  SceneName := 'ENDEX'
                else if EndingEpisode - $FF = $A then
                  SceneName := 'BONUS'
                else
                begin
                  Str(EndingEpisode - $FE, SceneName);
                  SceneName := 'ENDE' + SceneName
                end;
                StopMenuSong;
                PlayScene(SceneName, BufferSelectors[4], BufferSelectors[3], BufferSelectors[2]);
                StartMenuSong;
                MenuKept := False;
                MenuLoad := True;
                EndingEpisode := 0;
                Continue
              end
            end;
            Ending := 0;
            Unread1486 := 0;
            NewGame;
            if Difficulty = $FF then
              MenuKept := False
            else
            begin
              if PaletteActive and SoundOn then
              begin
                StopMenuSong;
                PlayGame;
                StartMenuSong
              end
              else
                PlayGame;
              MenuLoad := True;
              if (LevelExit <> 1) and (Episode <> 999) then
              begin
                MenuKept := False;
                ShowMainMenu;
                GameScore := GameScore * 10;    { the game keeps it in tens }

                EnterHiScore
              end
              else
                MenuKept := False
            end
          end;
        1:
          begin
            NewGame;
            Index := LoadMenu;
            if Index >= 0 then
              if LoadGame(Index) = 0 then
              begin
                if SoundOn and not SpeakerOnly then
                  PaletteActive := True;
                if PaletteActive and SoundOn then
                begin
                  StopMenuSong;
                  PlayGame;
                  StartMenuSong
                end
                else
                  PlayGame;
                MenuLoad := True
              end;
            MenuKept := False
          end;
        2:
          begin
            PlayScene('INSTRUCT.0SC', BufferSelectors[4], BufferSelectors[3], BufferSelectors[2]);
            MenuKept := False;
            MenuLoad := True
          end;
        3:
          begin
            SetupMenu;
            SaveConfig;
            if Snowing then
              ClearSettledSnow
          end;
        4:
          begin
            PlayScene('ORDER.0SC', BufferSelectors[4], BufferSelectors[3], BufferSelectors[2]);
            MenuKept := False;
            MenuLoad := True
          end
      else
        Quit := True
      end;
    if not MenuKept then
      ShowMainMenu
  until Quit;
  if not Debug then
  begin
    FadeOut($1F);
    PlayScene('END.0SC', BufferSelectors[4], BufferSelectors[3], BufferSelectors[2])
  end;
  QuitGame
end;

begin
  InitOptions
end.
