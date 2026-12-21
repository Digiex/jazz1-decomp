{ JazzSfx: Jazz Jackrabbit 1.3's music and sound effects, on the sound card or the PC speaker (JAZZ.EXE,
6:2CDD-39EF). Reconstructed from the executable's code. }
unit JazzSfx;
{$F+,G+,S-,R-,I-}
{$C MOVEABLE PRELOAD PERMANENT}
interface

uses SndDrv;

type
  { One PC speaker effect: for Length ticks the tone Base + Sine[Phase and $3FF] shifted right arithmetically by
    Shift, Phase moving on by Step. }
  TSpeakerEffect = record
    Base, Step: Integer;
    Shift: Byte;
    Phase: Word;
    Length: Byte
  end;

const
  { by effect number from 1 (0 plays nothing); an entry with Length 0 leaves the effect already playing }
  SpeakerEffects: array[1..36] of TSpeakerEffect = (
    (Base: 600; Step: 80; Shift: 7; Phase: 0; Length: 60),
    (Base: 60; Step: 10; Shift: 9; Phase: 256; Length: 2),
    (Base: 60; Step: 60; Shift: 10; Phase: 256; Length: 4),
    (Base: 600; Step: 80; Shift: 7; Phase: 0; Length: 0),
    (Base: 600; Step: 100; Shift: 8; Phase: 0; Length: 6),
    (Base: 200; Step: 8; Shift: 8; Phase: 0; Length: 14),
    (Base: 320; Step: 20; Shift: 6; Phase: 150; Length: 19),
    (Base: 700; Step: 40; Shift: 8; Phase: 256; Length: 25),
    (Base: 300; Step: 3; Shift: 7; Phase: 0; Length: 10),
    (Base: 400; Step: 256; Shift: 8; Phase: 0; Length: 16),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Length: 0),
    (Base: 274; Step: 256; Shift: 8; Phase: 0; Length: 10),
    (Base: 18; Step: 512; Shift: 8; Phase: 255; Length: 10),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Length: 0),
    (Base: 100; Step: 64; Shift: 6; Phase: 256; Length: 4),
    (Base: 100; Step: 50; Shift: 8; Phase: 200; Length: 7),
    (Base: 100; Step: 50; Shift: 8; Phase: 200; Length: 3),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Length: 0),
    (Base: 1000; Step: 8; Shift: 4; Phase: 0; Length: 20),
    (Base: 2000; Step: 80; Shift: 8; Phase: 0; Length: 16),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Length: 0),
    (Base: 2000; Step: 80; Shift: 8; Phase: 0; Length: 16),
    (Base: 400; Step: 64; Shift: 5; Phase: 0; Length: 20),
    (Base: 130; Step: 60; Shift: 3; Phase: 0; Length: 12),
    (Base: 2000; Step: 80; Shift: 8; Phase: 0; Length: 16),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Length: 0),
    (Base: 100; Step: 50; Shift: 8; Phase: 200; Length: 1),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Length: 0),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Length: 0),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Length: 0),
    (Base: 40; Step: 80; Shift: 4; Phase: 0; Length: 20),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Length: 0),
    (Base: 300; Step: 3; Shift: 7; Phase: 0; Length: 12),
    (Base: 274; Step: 256; Shift: 8; Phase: 0; Length: 10),
    (Base: 600; Step: 100; Shift: 8; Phase: 0; Length: 6),
    (Base: 100; Step: 10; Shift: 8; Phase: 0; Length: 60));
  MusicVolume: Byte = $A0;
const
  EffectVolume: Byte = $F0;
const
  DriverLoaded: Boolean = False;
const
  SpeakerOnly: Boolean = False;
const
  SoundOn: Boolean = False;
const
  SongLoaded: Boolean = False;
const
  SamplesLoaded: Boolean = False;
const
  JumpLoaded: Boolean = False;

var
  Song: TSong;                          { the song loaded (LoadSong), given to PlaySong }
  SoundOptions: TSoundOptions;          { the sound card's options, from SOUNDCRD.INF }
  SequencerState: Pointer;              { the sequencer's state (SoundState, set in Menus); Keyboard's AdjustVolume
                                          takes its first byte 0 to mean the song is playing }
  SongTitle: String[8];                 { the part of the song to play: always MAINSONG }
  JumpSample: TSample;
  Samples: array[0..32] of TSample;     { 1 to 32 the effects (a level's or a scene's); 0 ORB10S }
  Voices: array[0..32] of Word;         { the driver's voice playing on each channel; $FFFF none }
  LoadError: Integer;
  SongFile: String;                     { a scene's song or sample name }
  Channels: Word;                       { the voices to stop: 8, or 4 }
  LastVoice: Word;                      { the last of the four voices the effects take in turn }
  ScriptMusic: Boolean;                 { a scene's or the menu's own song plays }
  SongName: String;
  SpeakerEnabled: Word;                 { the PC speaker's effects are on (CONFIG.000) }
  { the PC speaker effect playing (StartSpeaker) }
  SpeakerBase: Integer;
  SpeakerStep: Integer;
  SpeakerPhase: Integer;
  SpeakerShift: Integer;
  SpeakerLength: Integer;
  SpeakerTone: Integer;

procedure ShutdownSound;
procedure GameChannels;
procedure MenuChannels;
procedure SpeakerTick;
procedure PlayEffect(Index: Word);
procedure PlayEffectAt(Index: Word; X: Integer);
procedure FreeSamples;
procedure StopMusic;
procedure LoadSong(Name: String);
function LoadSample(Entry: String; var Sample: TSample; ABits, AFlags, AVolume: Byte; ARate: Word): Integer;
procedure LoadSamples;
procedure StartMusic;
procedure PauseSound;
procedure ShutdownAudio;
procedure LoadJumpSamples;
procedure FreeJumpSamples;
procedure PlayJumpSample(Kind: Word);

implementation
uses SndCard, Crt, SndCalls, JazzData;

{ 6:2CDD. Stops the driver and frees it and the two modules, when they were loaded. }
procedure ShutdownSound;
begin
  if DriverLoaded then
  begin
    Sound1C;
    ReleaseDriver;
    ReleaseModules;
    DriverLoaded := False
  end
end;

{ 6:2CFD. Channels and the driver's set-up for play. }
procedure GameChannels;
begin
  if SoundOutput = 2 then
  begin
    Channels := 8;
    ConfigureSound(16, 192)
  end
  else
  begin
    Channels := 4;
    ConfigureSound(8, 192)
  end
end;

{ 6:2D2E. The same for the menu: 12, not 8, unless SoundOutput is 2. }
procedure MenuChannels;
begin
  if SoundOutput = 2 then
  begin
    Channels := 8;
    ConfigureSound(16, 192)
  end
  else
  begin
    Channels := 4;
    ConfigureSound(12, 192)
  end
end;

{ 6:2F30. The sample named Entry from SOUNDS.00n's directory (an offset below zero means SOUNDS.000), or the
  file Entry when it lies under SAMPLES\. Returns ReadSample's code (0 loaded), or -1 when nothing was read. }
function LoadSample(Entry: String; var Sample: TSample; ABits, AFlags, AVolume: Byte; ARate: Word): Integer;
var
  Unused: Pointer;
  Status: Word;
  Digit, FileName: String[12];
  F: File;
  DataSize, FileEnd, DataLen, Offset, DirPos: LongInt;
  DirSize: Word;

  { 6:2D5F. Offset and DataLen from the first directory entry whose first Length(Name) bytes (12 at most) are
    Name in capitals; Offset 0 when there is none. }
  procedure FindEntry(Name: String); near;
  var
    P: Pointer;
    Limit: Word;
    Found, Length: LongInt;
  begin
    P := @Name;
    asm
      push ds
      lds si,P
      lodsb
      xor ah,ah
      mov cx,ax
      jcxz @done
      mov bl,'a'
      mov bh,'z'
    @next:
      lodsb
      cmp al,bl
      jb @keep
      cmp al,bh
      ja @keep
      sub byte ptr [si-1],$20
    @keep:
      loop @next
    @done:
      pop ds
    end;
    Seek(F, DirPos);
    BlockRead(F, Mem[PackedSelector:0], DirSize);   { the sound file's directory: 12 name bytes, offset, size }
    Limit := DirSize;
    asm
      push ds
      mov ax,PackedSelector
      mov es,ax
      xor di,di
      mov dx,Limit
      lds si,P
      lodsb
      xor ah,ah
      mov cx,ax
      mov bx,si
      jmp @test
    @skip:
      add di,18
    @test:
      cmp di,dx
      jae @none
      mov al,[si]
      cmp al,es:[di]
      jne @skip
      cmp cl,1
      je @found
      mov al,[si+1]
      cmp al,es:[di+1]
      jne @skip
      cmp cl,2
      je @found
      mov al,[si+2]
      cmp al,es:[di+2]
      jne @skip
      cmp cl,3
      je @found
      mov al,[si+3]
      cmp al,es:[di+3]
      jne @skip
      cmp cl,4
      je @found
      mov al,[si+4]
      cmp al,es:[di+4]
      jne @skip
      cmp cl,5
      je @found
      mov al,[si+5]
      cmp al,es:[di+5]
      jne @skip
      cmp cl,6
      je @found
      mov al,[si+6]
      cmp al,es:[di+6]
      jne @skip
      cmp cl,7
      je @found
      mov al,[si+7]
      cmp al,es:[di+7]
      jne @skip
      cmp cl,8
      je @found
      mov al,[si+8]
      cmp al,es:[di+8]
      jne @skip
      cmp cl,9
      je @found
      mov al,[si+9]
      cmp al,es:[di+9]
      jne @skip
      cmp cl,10
      je @found
      mov al,[si+10]
      cmp al,es:[di+10]
      jne @skip
      cmp cl,11
      je @found
      mov al,[si+11]
      cmp al,es:[di+11]
      jne @skip
    @found:
      db $66; mov ax,es:[di+12]
      jmp @store
    @none:
      db $66; xor ax,ax
    @store:
      pop ds
      db $66; mov word ptr Found,ax
      db $66; xor bx,bx
      mov bx,es:[di+16]
      db $66; mov word ptr Length,bx
    end;
    Offset := Found;
    DataLen := Length
  end;

begin
  LoadSample := -1;
  if Entry = '' then
    Exit;
  if Pos('SAMPLES\', Entry) = 0 then
  begin
    Str(Episode:1, Digit);
    FileName := 'SOUNDS.00' + Digit[1];
    OpenData(FileName, F);
    FileEnd := FileSize(F) - 4;
    Seek(F, FileEnd);
    BlockRead(F, DirPos, 4);
    Seek(F, DirPos);
    DataSize := FileEnd - DirPos;
    DirSize := DataSize;
    FindEntry(Entry);
    if Offset = 0 then
    begin
      Close(F);
      Exit
    end;
    if Offset < 0 then
    begin
      Close(F);
      FileName := 'SOUNDS.000';
      OpenData(FileName, F);
      Offset := -Offset
    end;
    Seek(F, Offset)
  end
  else
  begin
    Assign(F, Entry);
    Reset(F, 1);
    if IOResult <> 0 then
      Exit;
    DataLen := FileSize(F)
  end;
  Sample.Mark := $FF;
  Sample.Bits := ABits;
  Sample.Size := DataLen;
  Sample.Position := 0;
  Sample.LoopEnd := Sample.Size;
  Status := ReadSample(F, Sample);
  Sample.Flags := AFlags;
  Sample.Volume := AVolume;
  Sample.Rate := ARate;
  Move(Entry, Sample.Name, 13);
  Close(F);
  if (Status <> 0) or (IOResult <> 0) then
  begin
    Sample.Index := $FFFF;
    Sample.Handle := -1
  end;
  LoadSample := Status
end;

{ 6:31C6. Index shares an earlier sample's data. The test compares Name with the earlier name's length byte
  taken as a one-letter string, so a real name never matches; the exe's code does just this. }
function FindShared(Index: Integer; Rate: Word; Name: String): Boolean; near;
var
  J: Integer;
  Other: String[12];
  Found: Boolean;
begin
  Found := False;
  if Index > 1 then
    for J := 1 to Index - 1 do
    begin
      Move(Samples[J].Name, Other, 13);
      if Other[0] = Name then
      begin
        Move(Samples[J], Samples[Index], SizeOf(TSample));
        Samples[Index].Rate := Rate;
        Samples[Index].Name[0] := #$FF;
        Found := True;
        Break
      end
    end;
  FindShared := Found
end;

{ 6:3297. Start effect Index on the PC speaker and sound its first step. }
procedure StartSpeaker(Index: Word); near;
var
  Unused: Word;           { the exe reserves these two bytes too }
begin
  if (Index > 36) or (SpeakerEnabled = 0) then
    Exit;
  with SpeakerEffects[Index] do
    if Length <> 0 then
    begin
      SpeakerLength := Length;
      SpeakerPhase := Phase;
      SpeakerShift := Shift;
      SpeakerBase := Base;
      SpeakerStep := Step
    end;
  if SpeakerLength > 0 then
  begin
    asm
      mov bx,SpeakerPhase
      and bx,$3FF
      add bx,bx
      mov bx,word ptr Sine[bx]
      mov cx,SpeakerShift
      sar bx,cl
      add bx,SpeakerBase
      mov SpeakerTone,bx
    end;
    Sound(SpeakerTone);
    Inc(SpeakerPhase, SpeakerStep)
  end
end;

{ 6:331A. One step of the speaker effect; silence at its end. }
procedure SpeakerTick;
begin
  if SpeakerLength > 0 then
  begin
    Dec(SpeakerLength);
    if SpeakerLength <= 0 then
      NoSound
    else
    begin
      asm
        mov bx,SpeakerPhase
        and bx,$3FF
        add bx,bx
        mov bx,word ptr Sine[bx]
        mov cx,SpeakerShift
        sar bx,cl
        add bx,SpeakerBase
        mov SpeakerTone,bx
      end;
      Sound(SpeakerTone);
      Inc(SpeakerPhase, SpeakerStep)
    end
  end
end;

{ 6:3364. Effect Index on the PC speaker, or on four voices in turn, the one about to be reused stopped first. }
procedure PlayEffect(Index: Word);
var
  Unused: Word;
begin
  if Index = 0 then
    Exit;
  if SpeakerOnly then
    StartSpeaker(Index)
  else if SoundOn and SamplesLoaded and (Index <= 32) then
  begin
    Inc(LastVoice);
    if LastVoice > 3 then
      LastVoice := 0;
    StopVoice(Voices[LastVoice]);
    Voices[LastVoice] := PlaySample(@Samples[Index])
  end
end;

{ 6:33CF. As PlayEffect, panned by X, the screen column (0 to 82, in fours of pixels). }
procedure PlayEffectAt(Index: Word; X: Integer);
var
  Unused: Word;
begin
  if (Index = 0) or (Index > 32) then
    Exit;
  if SpeakerOnly then
    StartSpeaker(Index)
  else if SoundOn and SamplesLoaded then
  begin
    Inc(LastVoice);
    if LastVoice > 3 then
      LastVoice := 0;
    StopVoice(Voices[LastVoice]);
    Voices[LastVoice] := PlaySample(@Samples[Index]);
    if X < 0 then
      PanVoice(Voices[LastVoice], -127)
    else if X > 82 then
      PanVoice(Voices[LastVoice], 127)
    else
      PanVoice(Voices[LastVoice], (X - 41) * 3)
  end
end;

{ 6:3490. Stops the voices and frees samples 1 to 32 (not the shared ones). }
procedure FreeSamples;
var
  I: Integer;
begin
  if SoundOn and SamplesLoaded then
  begin
    for I := 0 to Channels - 1 do
      if Voices[I] <> $FFFF then
        StopVoice(Voices[I]);
    for I := 1 to 32 do
    begin
      if Samples[I].Name[0] <> #$FF then
        FreeSample(Samples[I]);
      Samples[I].Handle := -1
    end;
    FillChar(Voices, SizeOf(Voices), $FF)
  end;
  SamplesLoaded := False
end;

{ 6:352F. Stops the song and frees it. }
procedure StopMusic;
begin
  if SoundOn and SongLoaded then
  begin
    StopSong;
    FreeSong(Song);
    SongLoaded := False
  end
end;

{ 6:3562. A name without an extension gets .PSM; SongName keeps it in capitals. }
procedure LoadSong(Name: String);
var
  Number: String[6];
  I: Integer;
begin
  if not SoundOn or SpeakerOnly then
    Exit;
  if SongLoaded then
    StopMusic;
  SongLoaded := False;
  if Pos('.', Name) = 0 then
    Name := Name + '.PSM';
  LoadError := LoadSongFile(Name, Song, 0);
  SongName := Name;
  for I := 1 to Length(SongName) do
    SongName[I] := UpCase(SongName[I]);
  if LoadError > 0 then
  begin
    Str(LoadError, Number);
    FatalError(11, Number + ' in ' + Name)
  end
  else
    SongLoaded := True
end;

{ 6:3696. The level's effects (SampleNames, SampleRates) into samples 1 to 32. }
procedure LoadSamples;
var
  I: Integer;
begin
  if SoundOn and not SpeakerOnly then
  begin
    if SamplesLoaded then
      FreeSamples;
    for I := 1 to 32 do
    begin
      Samples[I].Flags := 7;
      Samples[I].Index := $FFFF;
      Samples[I].Handle := -1;
      if not FindShared(I, SampleRates[I], SampleNames[I]) then
        LoadError := LoadSample(SampleNames[I], Samples[I], 16, 7, 64, SampleRates[I])
    end;
    SamplesLoaded := True;
    LastVoice := 0;
    FillChar(Voices, SizeOf(Voices), $FF)
  end
  else
    SamplesLoaded := False
end;

{ 6:376B. Channels for the song in SongName (the menu's or the game's), the song played, and the volumes (1 at
  the least). }
procedure StartMusic;
begin
  if SoundOn and not SpeakerOnly then
  begin
    if SongName = 'MENUSNG.PSM' then
      MenuChannels
    else
      GameChannels;
    SongTitle := 'MAINSONG';
    if SongLoaded then
    begin
      PlaySong(@Song, @SongTitle[1]);
      SongTempo := $7D;
      FastTempo := $A0;
      if MusicVolume <= 0 then
        SetMusicVolume(1)
      else
        SetMusicVolume(MusicVolume)
    end;
    if EffectVolume <= 0 then
      SetEffectVolume(1)
    else
      SetEffectVolume(EffectVolume);
    LastVoice := 0
  end
end;

{ 6:380D. Silence for a pause: the speaker off, or the song and every voice stopped. }
procedure PauseSound;
var
  I: Integer;
begin
  if SpeakerOnly then
    NoSound
  else if SoundOn then
  begin
    if SongLoaded then
      StopSong;
    if SamplesLoaded then
      for I := 0 to Channels - 1 do
        if Voices[I] <> $FFFF then
          StopVoice(Voices[I]);
    Sound1C
  end
end;

{ 6:3878. Frees the jump samples, the song and the samples, then shuts the sound down. }
procedure ShutdownAudio;
begin
  if SoundOn then
  begin
    FreeJumpSamples;
    StopMusic;
    FreeSamples;
    ShutdownSound;
    SoundOn := False
  end
end;

{ 6:38AC. JUMPA11 and ORB10S (in Samples[0]), for PlayJumpSample. }
procedure LoadJumpSamples;
begin
  if SoundOn and not JumpLoaded then
  begin
    LoadSample('JUMPA11', JumpSample, 16, 7, 64, 13000);
    LoadSample('ORB10S', Samples[0], 16, 7, 64, 10000);
    JumpLoaded := True;
    LastVoice := 0;
    FillChar(Voices, SizeOf(Voices), $FF)
  end
end;

{ 6:3907. Stops every voice and frees the two jump samples. }
procedure FreeJumpSamples;
var
  I: Integer;
begin
  if SoundOn and JumpLoaded then
  begin
    for I := 0 to Channels - 1 do
      if Voices[I] <> $FFFF then
        StopVoice(Voices[I]);
    Sound1C;
    FreeSample(Samples[0]);
    FreeSample(JumpSample);
    JumpLoaded := False
  end
end;

{ 6:3971. Kind 1 JUMPA11, 2 ORB10S. }
procedure PlayJumpSample(Kind: Word);
begin
  if (Kind <> 1) and (Kind <> 2) then
    Exit;
  if SoundOn and JumpLoaded then
  begin
    Inc(LastVoice);
    if LastVoice > 3 then
      LastVoice := 0;
    if Voices[LastVoice] <> $FFFF then
      StopVoice(Voices[LastVoice]);
    if Kind = 1 then
      Voices[LastVoice] := PlaySample(@JumpSample)
    else
      Voices[LastVoice] := PlaySample(@Samples[0])
  end
end;

end.
