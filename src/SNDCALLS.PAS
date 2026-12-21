{ SndCalls: Jazz Jackrabbit 1.3's calls into the sound card's driver through MASI (JAZZ.EXE, 9:31E9-375E); the
routines are in MASI.ASM. A service whose use the game's code shows has a name; the others are named by their
number (Sound01 to Sound1C), and their parameters A and B, because the game never calls them or never shows what
they do. Reconstructed from the executable's code. }
unit SndCalls;
{$F+,G+,S-,R-}
interface

procedure SetSoundSelector(Selector: LongInt);
procedure DecodeSample(var Data; Count: LongInt; Step: Word);{ delta bytes to samples, in place }
function StartSound(var Options; DriverCode, DriverData, SeqCode, SeqData: Word): Word;
procedure Sound01;
function SoundOutput: Word;
function SoundInfo: LongInt;
function SoundVersion: Word;
function SoundState: Pointer;
function SoundEntry: Pointer;
function SoundSample(Index: Word): Pointer;
function PlaySong(PSM, Name: Pointer): Word;
procedure StopSong;
procedure Sound09(A: Word);
procedure Sound0A;
procedure RegisterSample(var Sample; Data: Pointer);
function PlaySample(Sample: Pointer): Word;         { plays Sample; returns the voice the game keeps for it }
procedure Sound0D(A: Word; B: LongInt);
procedure StopVoice(Voice: Word);                   { stops Voice }
procedure Sound10(A, B: Word);
procedure PanVoice(Voice: Word; Pan: Integer);      { pans Voice, -127 left to 127 right }
function Sound13(A: Word): Word;
procedure Sound14(A, B: Word);
procedure Sound02;
procedure Sound03;
procedure PollSound;
procedure ConfigureSound(Channels, Volume: Word);
procedure SetTempo(Tempo: Word);                    { the song's speed }
procedure Sound15;
function Sound16: LongInt;
function AllocSampleMem(Size: LongInt): LongInt;    { Size bytes of the driver's own memory; -1 when it has none }
procedure FreeSampleMem(Handle, Size: LongInt);     { frees them: AllocSampleMem's result and its Size }
function Sound19: LongInt;
procedure SetMusicVolume(Volume: Word);             { the music's volume }
procedure SetEffectVolume(Volume: Word);            { the effects' volume }
procedure Sound1C;
function SoundStatus: Word;

implementation
{$L MASI.OBJ}
procedure SetSoundSelector; external;
procedure DecodeSample; external;
function StartSound; external;
procedure Sound01; external;
function SoundOutput; external;
function SoundInfo; external;
function SoundVersion; external;
function SoundState; external;
function SoundEntry; external;
function SoundSample; external;
function PlaySong; external;
procedure StopSong; external;
procedure Sound09; external;
procedure Sound0A; external;
procedure RegisterSample; external;
function PlaySample; external;
procedure Sound0D; external;
procedure StopVoice; external;
procedure Sound10; external;
procedure PanVoice; external;
function Sound13; external;
procedure Sound14; external;
procedure Sound02; external;
procedure Sound03; external;
procedure PollSound; external;
procedure ConfigureSound; external;
procedure SetTempo; external;
procedure Sound15; external;
function Sound16; external;
function AllocSampleMem; external;
procedure FreeSampleMem; external;
function Sound19; external;
procedure SetMusicVolume; external;
procedure SetEffectVolume; external;
procedure Sound1C; external;
function SoundStatus; external;
end.
