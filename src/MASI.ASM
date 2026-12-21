; MASI: the sound driver interface of Jazz Jackrabbit 1.3 (JAZZ.EXE, 9:31E9-375E), linked by SndCalls.
; Reconstructed from the executable's code; 386 code, assembled with Turbo Assembler 3.2.
; The three db lines below are this library's own version and copyright text, as the exe has them: these
; routines are Joshua C. Jensen's MASI interface, which the game links in. The game loads the sound card's
; driver (SndCard's Card) and a sequencer, the music player (MDRV000D.MUS, SndCard's Sequencer), into DOS memory
; as modules (SndDrv); the routines here link the two, call the driver's entry with a service number in bx,
; and fill the sequencer's state for a song. This segment cannot be written through cs in protected mode, so
; its variables are written through DataSelector, a writable alias of it. They are read through cs, or
; through ds once it holds the alias (selectDriver, PlaySong); the entries are always called through ds.
; A service whose use the game's code shows has a name; the others are known only by their number (Sound01
; to Sound1C). Each routine's address is given in its comment.
.386
CODE segment byte public use16 'CODE'
assume cs:CODE, ds:CODE
              db 'Generic MASI Interface Routines v1.14a',0
              db 'Copyright 1992,93,94 Joshua C. Jensen',0
              db 'Compiled on: 07/13/94 19:16:02',0
; 9:3255-3274: the variables
Module       dd 0               ; the sequencer's state (SoundState): its header's word at 50h, its data selector
EntryPoint   dd 0               ; the driver's entry: its header's word at 28h, its code selector
Sequencer    dd 0               ; the sequencer's entry: its header's word at 28h, its code selector
Callback     dd 0               ; the sequencer's header word at 2Ch, its code selector; given to the driver
OutputKind   dw 0               ; si from the driver's start (SoundOutput)
OutputInfo   dd 0               ; edi from the driver's start (SoundInfo)
OutputCode   dw 0               ; ax from the driver's start (SoundStatus)
SampleTable  dd 0               ; the sequencer's header word at 58h, its data selector (SoundSample)
SampleStride dw 0               ; the sequencer's header word at 54h: the size of an entry there
DataSelector dw 0               ; the writable alias of this segment (SetSoundSelector)

public SetSoundSelector, DecodeSample
; 9:3275. SetSoundSelector(Selector: LongInt): keeps Selector, the writable alias SndDrv makes of this segment,
; in DataSelector, writing it through the alias itself.
SetSoundSelector proc far
  enter 0,0
  push ds
  mov eax,[bp+6]
  mov ds,ax                     ; the alias, so that the store below can write
  mov DataSelector,ax
  pop ds
  leave
  retf 4
SetSoundSelector endp

; 9:3288. DecodeSample(var Data; Count: LongInt; Step: Word): turns Count bytes of delta-coded sample into the
; samples themselves, in place: each byte is added to the sample before it, from 0. When the offset passes
; 0FFFFh the pointer moves on to the next selector, Step further (SndDrv passes SelectorInc).
DecodeSample proc far
  enter 0,0
  push ds
  push es
  lds si,[bp+12]                ; ds:si and es:di both on Data, so si wraps with di
  les di,[bp+12]
  mov bx,8000h                  ; not read: bx is set again before its first use
  xor ah,ah                     ; ah: the sample before
  mov ecx,[bp+8]                ; Count
nextDelta:
  lodsb
  add al,ah
  mov ah,al
  mov es:[di],al
  add di,1
  jnc short sameBank            ; di (and si) passed 0FFFFh: the next selector
  mov bx,es
  add bx,[bp+6]
  mov ds,bx
  mov es,bx
sameBank:
  dec ecx
  jnz nextDelta
  pop es
  pop ds
  leave
  retf 10
DecodeSample endp

; ds: the writable alias, through which the variables and the entries are read; the caller's ds is
; pushed, and popped by the routine
selectDriver macro
  push ds
  mov ax,cs:DataSelector
  mov ds,ax
endm

; calls the driver's entry with the service number in bx
service macro number
  mov bx,number
  call dword ptr EntryPoint
endm

; a far routine that calls a service with nothing passed
simple macro labelName,number
  public labelName
labelName proc far
  selectDriver
  service number
  pop ds
  retf
labelName endp
endm

; a far routine with one Word parameter, passed to the service in ax
oneWord macro labelName,number
  public labelName
labelName proc far
  enter 0,0
  selectDriver
  mov ax,[bp+6]
  service number
  pop ds
  leave
  retf 2
labelName endp
endm

; a far routine with two Word parameters, passed in ax (the first) and cx
twoWords macro labelName,number
  public labelName
labelName proc far
  enter 0,0
  selectDriver
  mov ax,[bp+8]
  mov cx,[bp+6]
  service number
  pop ds
  leave
  retf 4
labelName endp
endm

; a far routine that returns the service's ecx as a LongInt (dx:ax)
queryLong macro labelName,number
  public labelName
labelName proc far
  selectDriver
  service number
  mov ax,cx
  shr ecx,16
  mov dx,cx
  pop ds
  retf
labelName endp
endm

public StartSound
; 9:32BD. StartSound(var Options; DriverCode, DriverData, SeqCode, SeqData: Word): Word. Links the driver and the
; sequencer loaded by SndDrv (each with a code selector and a data selector for the same memory) and starts
; them; returns OutputKind. Each module's header gets its own two selectors at 48h (code) and 4Ch (data), and
; gives the offsets kept in EntryPoint, Sequencer, Callback, Module, SampleStride and SampleTable. The
; sequencer is started first (its service 0), then the driver (service 0), which is given the Callback entry,
; the sequencer's state and Options.
StartSound proc far
  enter 0,0
  selectDriver
  mov ax,[bp+10]                ; DriverData
  mov es,ax
  mov di,es:[28h]               ; the driver's entry
  mov word ptr EntryPoint,di
  mov ax,[bp+12]                ; DriverCode
  mov word ptr EntryPoint+2,ax
  mov es:[48h],ax
  mov ax,[bp+10]
  mov es:[4ch],ax
  mov ax,[bp+8]                 ; SeqCode
  mov bx,[bp+6]                 ; SeqData
  shl eax,16
  shl ebx,16                    ; the selectors into the high words; the offsets follow
  mov Sequencer,eax
  mov Callback,eax
  mov Module,ebx
  mov SampleTable,ebx
  mov ax,[bp+6]
  mov es,ax                     ; the sequencer's header
  mov es:[4ch],ax
  mov ax,[bp+8]
  mov es:[48h],ax
  mov ax,es:[28h]
  mov word ptr Sequencer,ax
  mov ax,es:[2ch]
  mov word ptr Callback,ax
  mov ax,es:[50h]
  mov word ptr Module,ax
  mov ax,es:[54h]
  mov SampleStride,ax
  mov ax,es:[58h]
  mov word ptr SampleTable,ax
  mov bx,0                      ; the sequencer's service 0, given DriverCode in the high word of edx
  mov dx,[bp+12]
  shl edx,16
  call dword ptr Sequencer
  mov eax,Callback
  mov ecx,Module
  mov esi,[bp+14]               ; Options
  service 0
  mov OutputKind,si             ; what the driver returns
  mov OutputInfo,edi
  mov OutputCode,ax
  mov ax,OutputKind
  pop ds
  leave
  retf 12
StartSound endp

simple Sound01,1                ; 9:3370. ReleaseDriver calls it first, before freeing the memory
public SoundOutput, SoundInfo, SoundVersion
; 9:3380, 9:3385, 9:338F: the values StartSound kept, and this library's version
SoundOutput proc far
  mov ax,cs:OutputKind
  retf
SoundOutput endp
SoundInfo proc far
  mov ax,word ptr cs:OutputInfo
  mov dx,word ptr cs:OutputInfo+2
  retf
SoundInfo endp
SoundVersion proc far
  mov ax,114ah                  ; version 1.14a, as in the text at the top
  retf
SoundVersion endp

public SoundState, SoundEntry, SoundSample
; 9:3393, 9:339D, 9:33A7: the pointers StartSound kept; SoundSample(Index) gives entry Index of
; SampleTable. SndDrv and the menus read SoundState; the game calls none of SoundInfo, SoundVersion,
; SoundEntry and SoundSample.
SoundState proc far
  mov ax,word ptr cs:Module
  mov dx,word ptr cs:Module+2
  retf
SoundState endp
SoundEntry proc far
  mov ax,word ptr cs:EntryPoint
  mov dx,word ptr cs:EntryPoint+2
  retf
SoundEntry endp
SoundSample proc far
  enter 0,0
  mov ax,cs:SampleStride
  mul word ptr [bp+6]
  mov bx,word ptr cs:SampleTable
  add bx,ax
  mov ax,bx
  mov dx,word ptr cs:SampleTable+2
  leave
  retf 2
SoundSample endp

; 9:33C8 (FirstSong at 9:33C4). FindSong: es:di is the first of a song file's parts, a list in which each
; block starts with a far link to the next (0 at the end); eax and ecx hold the eight bytes of a part's name.
; Returns the part with that name, or the first when none has it, past its link (a TSongPart): in es:di and
; as a far pointer in eax. FirstSong is written and read through ds, PlaySong's alias.
FirstSong dd 0                  ; the list's head, for when no name matches
FindSong proc near
  mov word ptr FirstSong,di
  mov word ptr FirstSong+2,es
testName:
  cmp eax,es:[di+4]
  jne short nextSong
  cmp ecx,es:[di+8]
  jne short nextSong
foundSong:
  add di,4
  mov ax,es
  shl eax,16
  mov ax,di
  ret
nextSong:
  cmp dword ptr es:[di],0
  jne short chained
  les di,FirstSong
  jmp short foundSong
chained:
  les di,es:[di]
  jmp short testName
FindSong endp

public PlaySong
; 9:33FC. PlaySong(PSM, Name: Pointer): Word. Stops the song playing, finds the part named by the eight bytes at Name
; in the song PSM (a TSong, from LoadSongFile), fills the sequencer's state (Module) for it, has the
; sequencer take it (its services 1 and 4) and calls the driver's service 7. Returns 0.
PlaySong proc far
  enter 0,0
  push ds
  push es
  mov ax,cs:DataSelector
  mov ds,ax
  service 8                     ; as StopSong
  les di,[bp+6]                 ; Name
  mov eax,es:[di]
  mov ecx,es:[di+4]
  les di,[bp+10]                ; PSM
  les di,es:[di+18h]            ; its parts (TSong.Parts)
  call FindSong
  mov dx,es:[di+10h]            ; the part's ForDriver and Spare (TSongPart, 10h)
  mov ebx,es:[di+16h]           ; its Opl pointer
  les di,es:[di+16h]
  add di,4
  mov cx,es:[di]                ; cx is not read again
  les di,cs:Module              ; es:di: the sequencer's state
  mov es:[di+8],eax             ; the part
  mov es:[di+18h],ebx
  mov es:[di+4],dx
  mov dword ptr es:[di+48h],0
  lds si,[bp+10]                ; PSM: its Samples, Buffer and Patterns pointers
  mov eax,[si+20h]
  mov es:[di+10h],eax
  mov eax,[si+24h]
  mov es:[di+14h],eax
  mov eax,[si+1ch]
  mov es:[di+0ch],eax
  mov byte ptr es:[di+2ah],1    ; then fields set to start values
  mov byte ptr es:[di+29h],0
  mov dword ptr es:[di+20h],-1
  mov dword ptr es:[di+24h],0
  mov byte ptr es:[di+34h],0
  mov byte ptr es:[di+35h],0
  mov dword ptr es:[di+3ch],0
  mov byte ptr es:[di+36h],0
  mov dword ptr es:[di+40h],0
  mov byte ptr es:[di+37h],0
  mov byte ptr es:[di+38h],0
  mov dword ptr es:[di+44h],0
  mov ax,cs:DataSelector
  mov ds,ax                     ; ds back on the alias, for Sequencer
  mov eax,es:[di+8]
  mov ecx,es:[di+54h]           ; the pointer SndDrv keeps at 54h (Workspace)
  mov bx,1
  call dword ptr Sequencer
  mov es:[di+4ch],eax
  mov bx,4
  call dword ptr Sequencer
  mov ax,cs:DataSelector
  mov ds,ax
  service 7
  xor ax,ax
  pop es
  pop ds
  leave
  retf 8
; not reached: a failure return the exe has after the normal one
  mov ax,1
  pop es
  pop ds
  leave
  retf 8
PlaySong endp

simple StopSong,8               ; 9:3503. Service 8, which PlaySong also calls first
; Sound09 (9:3513) and Sound0A (9:352D) are not called by the game.
oneWord Sound09,9
simple Sound0A,0ah
; 9:353D. RegisterSample(var Sample; Data): hands a loaded sample to the driver (ReadSample). 9:355C.
; PlaySample(Sample): Word starts a sample and returns the driver's al: the game keeps it as the sample's
; voice (JazzSfx's Voices) and later passes it to StopVoice(Voice) and PanVoice(Voice, Pan), Pan -127 to 127
; by the sound's place across the screen. Sound0D (9:357F), Sound10 and Sound13 (9:35F1) are not called by the
; game.
public RegisterSample, PlaySample, Sound0D, Sound13
RegisterSample proc far
  enter 0,0
  selectDriver
  mov eax,[bp+6]
  mov ecx,[bp+10]
  service 12h
  pop ds
  leave
  retf 8
RegisterSample endp
PlaySample proc far
  enter 0,0
  selectDriver
  xor eax,eax
  mov ecx,[bp+6]
  mov dx,1
  service 0ch
  xor ah,ah                     ; a byte
  pop ds
  leave
  retf 4
PlaySample endp
Sound0D proc far
  enter 0,0
  selectDriver
  mov ax,[bp+10]
  mov ecx,[bp+6]
  service 0dh
  pop ds
  leave
  retf 6
Sound0D endp
oneWord StopVoice,0fh           ; 9:359D
twoWords Sound10,10h            ; 9:35B7
twoWords PanVoice,11h           ; 9:35D4
Sound13 proc far
  enter 0,0
  selectDriver
  mov ax,[bp+6]
  service 13h
  xor ah,ah                     ; a byte
  pop ds
  leave
  retf 2
Sound13 endp

; Sound14, Sound02, Sound03 and Sound16 are not called by the game.
twoWords Sound14,14h            ; 9:360D
simple Sound02,2                ; 9:362A
simple Sound03,3                ; 9:363A
; 9:364A. PollSound: service 4, keeping every 32-bit register; the game calls it in its loops while sound is
; on. 9:365E. ConfigureSound(Channels, Volume): service 5. 9:367B. SetTempo(Tempo) is given the song's speed
; (SongTempo, FastTempo). 9:3695. Sound15: StartDriver calls it last.
public PollSound
PollSound proc far
  selectDriver
  pushad
  service 4
  popad
  pop ds
  retf
PollSound endp
twoWords ConfigureSound,5
oneWord SetTempo,6
simple Sound15,15h
queryLong Sound16,16h           ; 9:36A5
; 9:36BD. AllocSampleMem(Size): LongInt: room in the driver for a sample of Size bytes, -1 when there is
; none (ReadSample, when OutputKind is 2). 9:36DF. FreeSampleMem(Handle, Size) gives it back (FreeSample).
public AllocSampleMem, FreeSampleMem
AllocSampleMem proc far
  enter 0,0
  selectDriver
  mov ecx,[bp+6]
  service 17h
  mov edx,eax
  shr edx,16
  pop ds
  leave
  retf 4
AllocSampleMem endp
FreeSampleMem proc far
  enter 0,0
  selectDriver
  mov ecx,[bp+6]                ; Size
  mov eax,[bp+10]               ; Handle
  service 18h
  pop ds
  leave
  retf 8
FreeSampleMem endp
; Sound19 is not called by the game. SetMusicVolume(Volume) and SetEffectVolume(Volume) are given the
; music's and the effects' volume; Sound1C is called once the music and the voices are stopped.
queryLong Sound19,19h           ; 9:36FE
oneWord SetMusicVolume,1ah      ; 9:3716
oneWord SetEffectVolume,1bh     ; 9:3730
simple Sound1C,1ch              ; 9:374A
; 9:375A. SoundStatus: OutputCode, not called by the game
public SoundStatus
SoundStatus proc far
  mov ax,cs:OutputCode
  retf
SoundStatus endp

CODE ends
end
