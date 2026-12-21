{ Keyboard: Jazz Jackrabbit 1.3's keyboard handler and volume keys (JAZZ.EXE, 7:3250-353E); its data also
holds the screenshot's file header and the timer's counts. Reconstructed from the executable's code. }
unit Keyboard;
{$F+,G+,S-,R-,I-}
interface

const
  LbmHeader: array[0..$27] of Byte = ($46, $4F, $52, $4D, $00, $00, $FD, $30, $50, $42, $4D, $20, $42, $4D, $48,
    $44, $00, $00, $00, $14, $01, $40, $00, $C8, $00, $00, $00, $00, $08, $00, $00, $00, $00, $00, $01, $01, $01,
    $40, $00, $C8);                     { SaveScreenshot's header: FORM, PBM, BMHD, 320 by 200, 8 planes }
  KeyHit: Boolean = False;              { a key went down since it was last cleared }
const
  Typing: Boolean = False;              { a name is being typed: the BIOS gets the keys too }
const
  TimerOn: Boolean = False;             { InstallTimer's handler is in }

var
  LastKey: Byte;
  KeyMap: array[0..7] of Byte;          { up, down, left, right, fire, special, jump; [7] saved but never used }
  Keys: array[0..$5F] of Boolean;       { by scan code }
  OldInt9: Pointer;
  TimerTicks: LongInt;                  { counted up by the timer }
  BiosTicks: Word;                      { the BIOS's ticks passed on by the timer (a scene's page delay) }
  TicksLeft: Integer;                   { the timer's ticks left in this second of TimeLeft ($45 each) }
  TimeLeft: Integer;                    { the seconds left on the level's clock }
  SavedTime: Integer;                   { TimeLeft kept while paused; in the bonus stage also the one last seen }
  SavedTicks: Integer;                  { TicksLeft kept while paused }
  TimerAcc: LongInt;                    { 1000 more each tick: the BIOS's handler runs each time it passes TimerStep }
  TimerStep: LongInt;                   { 1000 times the timer's ticks to one of the BIOS's }
  OldTimer: Pointer;

procedure WaitKey;
procedure MacroKeys;
procedure GameKeys;
procedure InstallKeyboard;
procedure RemoveKeyboard;
procedure AdjustVolume;
procedure DefaultKeys;

implementation
uses SndCalls, Dos, JazzData, JazzSfx, Joystick;

{ 7:3250. Waits for a key or a joystick button, then puts the time values back as they were. }
procedure WaitKey;
begin
  FillChar(Keys, $60, 0);
  SavedTicks := TicksLeft;
  SavedTime := TimeLeft;
  KeyHit := False;
  repeat
  until KeyHit or JoyButton;
  FillChar(Keys, $60, 0);
  TicksLeft := SavedTicks;
  TimeLeft := SavedTime
end;

{ 7:329E. Interrupt 9: each key's state into Keys (the BIOS gets the keys while a name is typed).
  Any scan code up to $7F is used as an index: one from $60 writes past Keys into the variables after it
  (OldInt9 first), as in the exe. }
procedure KeyInt; interrupt;
begin
  asm
    cli
    xor ax,ax
    in al,$60
    cmp al,$E0
    jne @notPrefix
    jmp @checkTyping
@notPrefix:
    test al,$80
    jne @keyUp
    mov bx,ax
    mov LastKey,bl
    mov byte ptr Keys[bx],1
    mov KeyHit,1
    jmp @checkTyping
@keyUp:
    and al,$7F
    mov bx,ax
    mov byte ptr Keys[bx],0
@checkTyping:
    cmp Typing,1
    jne @ackInterrupt
    pushf
    call dword ptr OldInt9
    jmp @done
@ackInterrupt:
    sti
    mov al,$20
    out $20,al
@done:
  end
end;

{ 7:32F5. Interrupt 9 while a recorded macro plays: any key ends it (Ending $46, and MacroSlot 0 unless it was
  already ending); the key itself is dropped. }
procedure MacroInt; interrupt;
begin
  asm
    mov ax,MacroSlot
    or ax,ax
    je @setEnding
    mov al,Ending
    and al,al
    jne @setEnding
    mov MacroSlot,0
@setEnding:
    mov Ending,$46
    in al,$60
    mov al,$20
    out $20,al
  end
end;

{ 7:332E. MacroInt for interrupt 9. }
procedure MacroKeys;
begin
  SetIntVec(9, @MacroInt)
end;

{ 7:3342. KeyInt for interrupt 9 again. }
procedure GameKeys;
begin
  SetIntVec(9, @KeyInt);
  FillChar(Keys, $60, 0)
end;

{ 7:3364. Takes interrupt 9 for KeyInt and clears the keys. }
procedure InstallKeyboard;
begin
  if not KeyboardOn then
  begin
    GetIntVec(9, OldInt9);
    SetIntVec(9, @KeyInt);
    KeyboardOn := True;
    FillChar(Keys, $60, 0)
  end
end;

{ 7:339E. Gives interrupt 9 back. }
procedure RemoveKeyboard;
begin
  if KeyboardOn then
  begin
    SetIntVec(9, OldInt9);
    KeyboardOn := False
  end
end;

{ 7:33BE. - and = change the music's volume, [ and ] the effects', M stops and starts the music. }
procedure AdjustVolume;
begin
  if SoundOn and not SpeakerOnly then
  begin
    if Keys[$0C] then
    begin
      if MusicVolume > 3 then
      begin
        Dec(MusicVolume, 4);
        MusicLevel := MusicVolume;
        if MusicVolume <= 1 then
          SetMusicVolume(1)
        else
          SetMusicVolume(MusicLevel)
      end
      else
      begin
        MusicVolume := 0;
        if Byte(SequencerState^) = 0 then
          PauseSound
      end
    end
    else if Keys[$0D] and (MusicVolume < $F0) then
    begin
      if Byte(SequencerState^) <> 0 then
        StartMusic;
      Inc(MusicVolume, 4);
      MusicLevel := MusicVolume;
      if MusicVolume <= 1 then
        SetMusicVolume(1)
      else
        SetMusicVolume(MusicLevel)
    end
    else if Keys[$1A] and (EffectVolume > 3) then
    begin
      Dec(EffectVolume, 4);
      EffectLevel := EffectVolume;
      if EffectVolume <= 0 then
        SetEffectVolume(1)
      else
        SetEffectVolume(EffectLevel)
    end
    else if Keys[$1B] and (EffectVolume < $F0) then
    begin
      Inc(EffectVolume, 4);
      EffectLevel := EffectVolume;
      if EffectVolume <= 0 then
        SetEffectVolume(1)
      else
        SetEffectVolume(EffectLevel)
    end
  end;
  if SoundOn and SongLoaded and Keys[$32] then
  begin
    if Byte(SequencerState^) = 0 then
      PauseSound
    else
      StartMusic;
    Keys[$32] := False
  end
end;

{ 7:3503. The arrows, Space to fire, Ctrl special, Alt to jump, and the right Shift. }
procedure DefaultKeys;
begin
  KeyMap[0] := $48;
  KeyMap[1] := $50;
  KeyMap[2] := $4B;
  KeyMap[3] := $4D;
  KeyMap[4] := $39;
  KeyMap[5] := $1D;
  KeyMap[6] := $38;
  KeyMap[7] := $36
end;

begin
  KeyboardOn := False;
  DefaultKeys
end.
