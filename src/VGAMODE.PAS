{ VgaMode: Jazz Jackrabbit 1.3's video mode switches (JAZZ.EXE, 7:38C6-3A77), assembler procedures
without frames. Reconstructed from the executable's code. }
unit VgaMode;
{$F+,G+,S-,R-,I-}
interface

procedure RestoreText;
procedure SetMode13;
procedure QuickUnchain;
procedure TweakMode;
procedure Unchain;
procedure GraphicsMode;

implementation
uses Crt, JazzData;

{ 7:38C6. Unless text mode is on already: blanks the palette and the video memory, then text mode 3 with a clear
  screen in grey on black. }
procedure RestoreText; assembler;
asm
  cmp TextActive,1
  je @done
  mov dx,$3C8
  xor al,al
  out dx,al
  inc dx
  mov cx,256
@blankEntry:
  out dx,al
  out dx,al
  out dx,al
  loop @blankEntry
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
  mov es,SegA000
  xor di,di
  mov cx,$7FFF
  cld
  xor ax,ax
  rep stosw
  mov ax,3
  int $10
  mov TextActive,1
  mov VideoMode,0
  mov DirectVideo,1
  mov es,SegB800
  xor di,di
  mov cx,2000
  cld
  mov ax,$700
  rep stosw
  mov TextAttr,ah
@done:
end;

{ 7:3919. Mode 13h with the palette blanked before and after, two lines to a pixel. }
procedure SetMode13; assembler;
asm
  mov VideoMode,1
  mov DirectVideo,0
  mov dx,$3C8
  xor al,al
  out dx,al
  inc dx
  mov cx,256
@blankBefore:
  out dx,al
  out dx,al
  out dx,al
  loop @blankBefore
  mov ax,$13
  int $10
  mov dx,$3C8
  xor al,al
  out dx,al
  inc dx
  mov cx,256
@blankAfter:
  out dx,al
  out dx,al
  out dx,al
  loop @blankAfter
  mov dx,$3D4
  mov ax,$4109
  out dx,ax
  mov TextActive,0
end;

{ 7:3953. Unchains mode 13h by writing whole registers. }
procedure QuickUnchain; assembler;
asm
  mov dx,$3C4
  mov ax,$604
  out dx,ax
  mov dx,$3CE
  mov ax,$4005
  out dx,ax
  mov dx,$3D4
  mov ax,$014
  out dx,ax
  mov ax,$E317
  out dx,ax
  mov ax,$8D12                          { the display ends a row early: mode 13h has $8F }
  out dx,ax
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
end;

{ 7:3978. The unchained mode with the CRT controller's vertical timing written out: a 527-line frame (a vertical
  total of $20D), as the 240-line tweaked modes have, showing 199 rows. The line rate stays mode 13h's 31.47 kHz (the
  clock is not touched), so the screen shows about 60 frames a second instead of mode 13h's 70 (449 lines). With
  QuickModeX, QuickUnchain instead. The sequencer reset changes nothing between its two writes. }
procedure TweakMode; assembler;
asm
  mov VideoMode,2
  cmp QuickModeX,0
  je @writeTimings
  call QuickUnchain
  jmp @done
@writeTimings:
  mov dx,$3C4
  mov ax,$604
  out dx,ax
  mov ax,$100
  out dx,ax
  mov dx,$3C4
  mov ax,$300
  out dx,ax
  mov dx,$3D4
  mov al,$11
  out dx,al
  inc dx
  in al,dx
  and al,$7F
  out dx,al
  dec dx
  mov ax,$D06
  out dx,ax
  mov ax,$3E07
  out dx,ax
  mov ax,$4109
  out dx,ax
  mov ax,$CA10
  out dx,ax
  mov ax,$AC11
  out dx,ax
  mov ax,$8D12
  out dx,ax
  mov ax,$014
  out dx,ax
  mov ax,$C715
  out dx,ax
  mov ax,$616
  out dx,ax
  mov ax,$E317
  out dx,ax
@done:
  mov TextActive,0
end;

{ 7:39D7. Unchains mode 13h by changing single bits of the registers (QuickUnchain with QuickModeX); unlike
  TweakMode it leaves VideoMode as it is. }
procedure Unchain; assembler;
asm
  cmp QuickModeX,0
  je @changeBits
  call QuickUnchain
  jmp @done
@changeBits:
  mov dx,$3C4
  mov al,4
  out dx,al
  mov dx,$3C5
  in al,dx
  and al,$F7
  or al,4
  out dx,al
  mov dx,$3CE
  mov al,5
  out dx,al
  inc dx
  in al,dx
  and al,$EF
  out dx,al
  dec dx
  mov al,6
  out dx,al
  inc dx
  in al,dx
  and al,$FD
  out dx,al
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
  mov dx,$3D4
  mov al,$14
  out dx,al
  inc dx
  in al,dx
  and al,$BF
  out dx,al
  dec dx
  mov al,$17
  out dx,al
  inc dx
  in al,dx
  or al,$40
  out dx,al
  mov dx,$3D4
  mov ax,$8D12
  out dx,ax
@done:
end;

{ 7:3A2B. The game's graphics mode (unless it is on already), with a clear video memory. After Unchain VideoMode
  stays 1, so the next call switches again. }
procedure GraphicsMode; assembler;
asm
  cmp VideoMode,2
  je @alreadyOn
  call SetMode13
  cmp QuickModeX,0
  je @notQuick
  call QuickUnchain
  mov VideoMode,2
  jmp @clearMemory
@notQuick:
  cmp FullUnchain,0
  je @tweak
  call Unchain
  jmp @clearMemory
@tweak:
  call TweakMode
@clearMemory:
  mov dx,$3C4
  mov ax,$F02
  out dx,ax
  mov es,SegA000
  xor di,di
  xor ax,ax
  mov cx,$8000
  cld
  rep stosw
@alreadyOn:
  mov TextActive,0
end;

end.
