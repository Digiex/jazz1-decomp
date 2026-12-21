{ Planet: Jazz Jackrabbit 1.3's sprite compilers and the "now approaching" planet scene (JAZZ.EXE,
4:0002-12CD). Reconstructed from the executable's code. }
unit Planet;
{$F+,G+,S-,R-,I-}
interface

type
  TStars = array[0..$3FF] of Integer;
  PStars = ^TStars;

const
  Speed: Integer = 2;                   { how far the stars come at each step }
var
  StarX: PStars;                        { $200 stars' heads, then their tails (MoveStars) }
  StarY: PStars;
  StarZ: PStars;
  StarLimit: Integer;                   { how many stars the machine's speed allows }
  StarCount: Integer;                   { the stars in play, less one }

procedure ScaleCopy(var Source, Dest; SW, SH: Byte; TW, TH: Word);
function CompileSprite(Index: Integer; DestSeg, DestOfs: Word): Word;
function CompileMasked(Index: Integer; DestSeg, DestOfs: Word): Word;
function CompileBlock(var Source; SW, SH, Key: Byte; Origin, DestSeg: Word): Word;
procedure Approach(Number: Integer);

implementation
uses SaveLoad, Crt, SndCalls, VgaMode, JazzData, JazzSfx, JazzVga, Keyboard, Cutscene;

{ 4:0002. Copies a SW by SH picture at Source to a TW by TH one at Dest, scaled. Source's rows are 320 bytes apart
  from offset 0 of its segment; Dest's are $80 apart, padded with zeros. }
procedure ScaleCopy(var Source, Dest; SW, SH: Byte; TW, TH: Word);
var
  Unused, Pad: Integer;
  StepX, StepY, PosY: LongInt;
begin
  StepX := SW * $10000 div TW;
  StepY := SH * $10000 div TH;
  Pad := $80 - TW;
  PosY := 0;
  asm
    push ds
    les di,Dest
    mov ax,word ptr Source[2]
    mov ds,ax
    dec word ptr StepX[2]               { movsb already moves SI on by one }
@row:
    mov ax,word ptr PosY[2]
    mov si,ax
    shl ax,8
    shl si,6
    add si,ax
    mov cx,word ptr TW
    xor bx,bx
    mov dx,word ptr StepX
    mov ax,word ptr StepX[2]
@pixel:
    movsb
    add bx,dx
    adc si,ax
    loop @pixel
    mov cx,word ptr Pad
    xor ax,ax
    rep stosb
    mov dx,word ptr StepY
    mov bx,word ptr StepY[2]
    add word ptr PosY,dx
    adc word ptr PosY[2],bx
    dec word ptr TH
    jne @row
    pop ds
  end
end;

{ 4:00A9. Turns sprite Index into far code at DestSeg:DestOfs that draws it by latch copies from its copy in video
  memory (at SpriteKinds[Index]); returns the code's size. Each byte of SpritePixels says which of a 4-pixel group's
  planes are drawn; the code goes through the plane masks 1 to 15, setting the map mask (OUT DX,AL) and copying
  (MOVSB) the groups with that mask. Mask is the mask being done and LastMask the one the code last set (in AX);
  DestPos counts the place drawn (DI) and SrcPos the place in video memory copied from (SI). The code expects AX = 1,
  CX = $53 and DX = $3C5. }
function CompileSprite(Index: Integer; DestSeg, DestOfs: Word): Word;
var
  Size: Word;
  LastMask, H, W, Mask: Byte;
  Skip, Count, DestPos, Base, Out, SrcSeg, SrcOfs, SrcPos, LastDestPos, LastSrcPos: Word;
begin
  Base := SpriteKinds[Index];
  SrcSeg := Seg(SpritePixels[Index]^);
  SrcOfs := Ofs(SpritePixels[Index]^);
  H := Heights[Index];
  W := Widths[Index];
  Skip := $54 - W;
  Count := H * W;
  asm
    xor ax,ax
    mov word ptr LastDestPos,ax
    mov word ptr LastSrcPos,ax
    mov word ptr DestPos,ax
    mov word ptr SrcPos,ax
    mov word ptr Size,ax
    inc ax
    mov byte ptr LastMask,al
    mov di,DestOfs
    mov word ptr Out,di
    mov ax,DestSeg
    mov es,ax
    mov al,$BE
    stosb
    mov ax,word ptr Base
    stosw
    mov word ptr SrcPos,ax
    mov word ptr LastSrcPos,ax
    mov word ptr Out,di
    push ds
    mov ax,word ptr SrcSeg
    mov ds,ax
    cld
    mov byte ptr Mask,1
@maskPass:
    xor ax,ax
    mov word ptr DestPos,ax
    mov ax,word ptr Base
    mov word ptr SrcPos,ax
    mov cx,word ptr Count
    mov si,word ptr SrcOfs
    mov ah,byte ptr Mask
@findMask:
    lodsb
    cmp al,ah
    je @maskFound
    loop @findMask
    jmp @nextMask
@maskFound:
    mov di,word ptr Out
    mov al,byte ptr Mask
    sub al,byte ptr LastMask
    je @maskSet
    cmp al,1
    jne @notStep1
    mov al,$40
    stosb
    jmp @maskSet
@notStep1:
    cmp al,2
    jne @maskAddImm
    mov al,$40
    stosb
    stosb
    jmp @maskSet
@maskAddImm:
    mov ah,al
    mov al,5
    stosb
    mov al,ah
    stosb
    xor al,al
    stosb
@maskSet:
    mov al,byte ptr Mask
    mov byte ptr LastMask,al
    mov si,word ptr SrcOfs
    mov ch,byte ptr H
    mov al,$EE
    stosb
@row:
    mov cl,byte ptr W
@group:
    lodsb
    and al,al
    jne @groupDrawn
    jmp @blankGroup
@groupDrawn:
    cmp al,byte ptr Mask
    je @sameMask
    jmp @otherMask
@sameMask:
    mov dx,word ptr DestPos
    sub dx,word ptr LastDestPos
    and dx,dx
    je @srcStep
    cmp dx,$53
    jne @diNot53
    mov ax,$F903
    stosw
    jmp @srcStep
@diNot53:
    cmp dx,1
    jne @diNotOne
    mov al,$47
    stosb
    jmp @srcStep
@diNotOne:
    cmp dx,$7F
    jg @diAddWord
    cmp dx,-$80
    jl @diAddWord
    cmp dl,byte ptr Mask
    je @diAddAx
    mov ax,$C783
    stosw
    mov al,dl
    stosb
    jmp @srcStep
@diAddAx:
    mov ax,$F803
    stosw
    jmp @srcStep
@diAddWord:
    mov ax,$C781
    stosw
    mov ax,dx
    stosw
@srcStep:
    mov dx,word ptr SrcPos
    sub dx,word ptr LastSrcPos
    and dx,dx
    je @emitMovsb
    cmp dx,1
    jne @siNotOne
    mov al,$46
    stosb
    jmp @emitMovsb
@siNotOne:
    cmp dx,$7F
    jg @siAddWord
    cmp dx,-$80
    jl @siAddWord
    cmp dl,byte ptr Mask
    je @siAddAx
    mov ax,$C683
    stosw
    mov al,dl
    stosb
    jmp @emitMovsb
@siAddAx:
    mov ax,$F003
    stosw
    jmp @emitMovsb
@siAddWord:
    mov ax,$C681
    stosw
    mov ax,dx
    stosw
@emitMovsb:
    mov al,$A4
    stosb
    inc word ptr SrcPos
    inc word ptr DestPos
    mov ax,word ptr DestPos
    mov word ptr LastDestPos,ax
    mov ax,word ptr SrcPos
    mov word ptr LastSrcPos,ax
    jmp @nextGroup
@otherMask:
    inc word ptr SrcPos
@blankGroup:
    inc word ptr DestPos
@nextGroup:
    mov word ptr Out,di
    dec cl
    je @rowDone
    jmp @group
@rowDone:
    mov ax,word ptr Skip
    add word ptr DestPos,ax
    dec ch
    je @nextMask
    jmp @row
@nextMask:
    inc byte ptr Mask
    cmp byte ptr Mask,$F
    jg @emitRet
    jmp @maskPass
@emitRet:
    mov al,$CB
    stosb
    sub di,DestOfs
    mov word ptr Size,di
    pop ds
  end;
  CompileSprite := Size
end;

{ 4:0284. Turns sprite Index into far code at DestSeg:DestOfs that stores its pixels as immediates (MOV [SI+n]), a
  plane at a time, leaving out $FE; returns the code's size. SpritePixels holds the four planes one after another.
  Between planes the code rotates AL (the map mask) to the next plane, moving DI on a byte when it wraps, and sets SI
  to DI. Offsets are kept $80 lower (Last starts at $80) so that most fit in a byte; the caller passes SI = DI = the
  place drawn + $80. }
function CompileMasked(Index: Integer; DestSeg, DestOfs: Word): Word;
var
  Size: Word;
  H, W, Plane, Unused: Byte;
  Last, Skip, Count, X, Out, SrcSeg, SrcOfs: Word;
begin
  SrcSeg := Seg(SpritePixels[Index]^);
  SrcOfs := Ofs(SpritePixels[Index]^);
  H := Heights[Index];
  if H = 0 then
    FatalError(4, '');
  W := Widths[Index];
  if W = 0 then
    FatalError(4, '');
  Skip := $54 - W;
  Count := H * W + 1;
  asm
    xor ax,ax
    mov word ptr Size,ax
    mov byte ptr Plane,al
    mov di,DestOfs
    mov word ptr Out,di
    mov ax,DestSeg
    mov es,ax
    push ds
    mov ax,word ptr SrcSeg
    mov ds,ax
    cld
@plane:
    mov word ptr X,0
    mov word ptr Last,$80
    mov si,word ptr SrcOfs
    mov ch,byte ptr H
@row:
    mov cl,byte ptr W
@pixel:
    lodsb
    cmp al,$FE
    je @nextPixel
    mov dx,word ptr X
    sub dx,word ptr Last
    cmp dx,$7F
    jle @offsetFits
    mov bx,ax
    add dx,$80
    mov ax,$C681
    stosw
    mov ax,dx
    stosw
    add word ptr Last,dx
    mov dx,$FF80
    mov ax,bx
@offsetFits:
    cmp cl,1
    je @storeByte
    mov bl,byte ptr [si]
    cmp bl,$FE
    jne @storeWord
@storeByte:
    mov bl,al
    mov ax,$44C6
    stosw
    mov al,dl
    mov ah,bl
    stosw
    jmp @nextPixel
@storeWord:
    mov bh,al
    mov ax,$44C7
    stosw
    mov al,dl
    stosb
    mov ah,bh
    lodsb
    xchg ah,al
    stosw
    dec cl
    inc word ptr X
@nextPixel:
    inc word ptr X
    dec cl
    jne @pixel
    mov ax,word ptr Skip
    add word ptr X,ax
    dec ch
    jne @row
    cmp byte ptr Plane,3
    je @advancePlane
    mov ax,$C0D0
    stosw
    mov ax,$D783
    stosw
    xor ax,ax
    stosb
    mov ax,$F78B
    stosw
    mov al,$EE
    stosb
@advancePlane:
    mov ax,word ptr Count
    add word ptr SrcOfs,ax
    inc byte ptr Plane
    cmp byte ptr Plane,3
    jg @emitRet
    jmp @plane
@emitRet:
    mov al,$CB
    stosb
    sub di,DestOfs
    mov word ptr Size,di
    pop ds
  end;
  CompileMasked := Size
end;

{ 4:03D0. Turns a SW by SH block at Source (rows SW apart) into far code at DestSeg:0 that stores its pixels as
  immediates, a plane (every fourth column) at a time, leaving out colour Key; returns the code's size. Each store is
  at SI plus its place less Origin, the place in the block where SI stands. PlanesSet counts the planes the code has
  moved on so far. }
function CompileBlock(var Source; SW, SH, Key: Byte; Origin, DestSeg: Word): Word; assembler;
var
  Limit, Col, Row, Run, OutX, Plane, PlanesSet, Total: Word;
asm
  push ds
  xor ax,ax
  mov word ptr Col,ax
  mov word ptr Row,ax
  mov word ptr Run,ax
  mov word ptr OutX,ax
  mov word ptr Plane,ax
  mov word ptr PlanesSet,ax
  lds si,Source
  mov ax,word ptr DestSeg
  mov es,ax
  xor di,di
  mov al,byte ptr SW
  xor ah,ah
  mov word ptr Limit,ax
  mov bl,al
  mov al,byte ptr SH
  xor ah,ah
  mul bl
  mov word ptr Total,ax
@pixel:
  mov bx,word ptr Col
  add bx,word ptr Row
  mov al,byte ptr [bx + si]
  cmp al,byte ptr Key
  jne @opaque
  jmp @nextPixel
@opaque:
  mov dx,word ptr PlanesSet
  cmp dx,word ptr Plane
  je @planeReady
@switchPlane:
  mov word ptr es:[di],$C0D0
  add di,2
  mov word ptr es:[di],$D683
  add di,2
  mov byte ptr es:[di],0
  inc di
  inc dx
  cmp dx,word ptr Plane
  jl @switchPlane
  mov byte ptr es:[di],$EE
  inc di
  mov word ptr PlanesSet,dx
@planeReady:
  mov dx,word ptr OutX
  add dx,word ptr Run
  sub dx,word ptr Origin
  add word ptr Col,4
  mov cx,word ptr Col
  cmp cx,word ptr Limit
  jge @storeByte
  inc word ptr Run
  mov ah,byte ptr [bx + si + 4]
  cmp ah,byte ptr Key
  jne @storeWord
@storeByte:
  cmp dx,$7F
  jg @byteFar
  cmp dx,-$80
  jl @byteFar
  mov word ptr es:[di],$44C6
  add di,2
  mov byte ptr es:[di],dl
  inc di
  jmp @byteValue
@byteFar:
  mov word ptr es:[di],$84C6
  add di,2
  mov word ptr es:[di],dx
  add di,2
@byteValue:
  mov byte ptr es:[di],al
  inc di
  jmp @nextPixel
@storeWord:
  cmp dx,$7F
  jg @wordFar
  cmp dx,-$80
  jl @wordFar
  mov word ptr es:[di],$44C7
  add di,2
  mov byte ptr es:[di],dl
  inc di
  jmp @wordValue
@wordFar:
  mov word ptr es:[di],$84C7
  add di,2
  mov word ptr es:[di],dx
  add di,2
@wordValue:
  mov word ptr es:[di],ax
  add di,2
@nextPixel:
  inc word ptr Run
  mov ax,word ptr Col
  add ax,4
  cmp ax,word ptr Limit
  jl @setCol
  mov dx,word ptr OutX
  add dx,$54
  mov cx,word ptr Row
  add cx,word ptr Limit
  cmp cx,word ptr Total
  jl @newRow
  inc word ptr Plane
  mov cx,word ptr Plane
  cmp cx,4
  je @emitRet
  cmp word ptr Limit,4
  jg @firstRow
  cmp cx,word ptr Limit
  jge @emitRet
@firstRow:
  xor cx,cx
  mov dx,cx
@newRow:
  mov word ptr OutX,dx
  mov word ptr Row,cx
  mov word ptr Run,0
  mov ax,word ptr Plane
@setCol:
  mov word ptr Col,ax
  jmp @pixel
@emitRet:
  mov byte ptr es:[di],$CB
  inc di
  mov ax,di
  pop ds
end;

{ 4:0513. The planet (64 by 51 pixels at Src), zoomed to W by H in the middle of the screen. }
procedure DrawZoom(var Src; W, H: Word); near;
var
  Pad: Integer;
  StepX, StepY, PosY: LongInt;
begin
  if (W < 2) or (H < 2) then
    Exit;
  StepX := $400000 div W;
  StepY := $330000 div H;
  W := W shr 1;
  Pad := $140 - W shl 1;
  PosY := 0;
  asm
    push ds
    mov es,SegA000
    mov ds,word ptr Src[2]
    mov ax,word ptr H
    shr ax,1
    mov di,$64
    sub di,ax
    mov ax,di
    shl ax,8
    shl di,6
    add di,ax
    add di,$A0
    sub di,word ptr W
    cld
@row:
    mov bx,word ptr PosY[2]
    shl bx,6
    add bx,word ptr Src
    mov cx,word ptr W
    xor si,si
    mov dx,word ptr StepX
    mov ax,word ptr StepX[2]
    push bp
    mov bp,ax
@pixelPair:
    mov al,byte ptr [bx]
    add si,dx
    adc bx,bp
    add si,dx
    mov ah,byte ptr [bx]
    adc bx,bp
    stosw
    dec cx
    jne @pixelPair
    pop bp
    add di,word ptr Pad
    mov ax,word ptr StepY
    mov bx,word ptr StepY[2]
    add word ptr PosY,ax
    adc word ptr PosY[2],bx
    dec word ptr H
    jne @row
    pop ds
  end
end;

{ 4:05DC. A SW by SH line of text (rows 320 bytes apart) stretched to W by H around row Row, with a line of colour
  $FF (black here) above and below to clear what it drew before. }
procedure DrawStretch(var Src; Row, SW, SH, W, H: Word); near;
var
  Pad: Integer;
  StepX, StepY, PosY: LongInt;
begin
  if (W < 2) or (H < 2) then
    Exit;
  StepX := SW * $10000 div W;
  StepY := SH * $10000 div H;
  W := W shr 1;
  Pad := $140 - W shl 1;
  PosY := 0;
  asm
    push ds
    mov es,SegA000
    mov ds,word ptr Src[2]
    mov ax,word ptr H
    shr ax,1
    mov di,word ptr Row
    sub di,ax
    mov ax,di
    shl ax,8
    shl di,6
    add di,ax
    add di,$A0
    sub di,word ptr W
    mov bx,di
    mov cx,word ptr W
    mov ax,$FFFF
    inc cx
    rep stosw
    mov di,bx
    add di,$140
    cld
@row:
    mov bx,word ptr PosY[2]
    mov cx,bx
    shl cx,8
    shl bx,6
    add bx,cx
    add bx,word ptr Src
    mov cx,word ptr W
    xor si,si
    mov dx,word ptr StepX
    mov ax,word ptr StepX[2]
    push bp
    mov bp,ax
@pixelPair:
    mov al,byte ptr [bx]
    add si,dx
    adc bx,bp
    add si,dx
    mov ah,byte ptr [bx]
    adc bx,bp
    stosw
    dec cx
    jne @pixelPair
    pop bp
    add di,word ptr Pad
    mov ax,word ptr StepY
    mov bx,word ptr StepY[2]
    add word ptr PosY,ax
    adc word ptr PosY[2],bx
    dec word ptr H
    jne @row
    mov cx,word ptr W
    mov ax,$FFFF
    rep stosw
    pop ds
  end
end;

{ 4:06D9. Star I starts again far away, in one of the four quarters (Random(5): the last twice as often). }
procedure NewStar(I: Integer); near;
var
  Unused: Integer;
begin
  case Random(5) of
    0:
      begin
        StarX^[I] := -$20 - Random($FA);
        StarY^[I] := Random($FA) + $20
      end;
    1:
      begin
        StarX^[I] := Random($FA) + $20;
        StarY^[I] := Random($FA) + $20
      end;
    2:
      begin
        StarX^[I] := -$20 - Random($FA);
        StarY^[I] := -$20 - Random($FA)
      end;
  else
    StarX^[I] := Random($FA) + $20;
    StarY^[I] := -$20 - Random($FA)
  end;
  StarZ^[I] := Random($FA) + $96;
  { its tail at I + $200, spelt I + 1 + $1FF as the exe adds the two separately (so in ResetStar and MoveStars) }
  StarX^[I + 1 + $1FF] := StarX^[I];
  StarY^[I + 1 + $1FF] := StarY^[I];
  StarZ^[I + 1 + $1FF] := StarZ^[I]
end;

{ 4:0886. Star I goes back to the far distance. }
procedure ResetStar(I: Integer); near;
begin
  StarZ^[I] := $1F4;
  StarZ^[I + 1 + $1FF] := $1F4
end;

{ 4:08B1. Adds one or two to each of a star's pixels at X, Y whose colour is $80 or more, more pixels the nearer
  it is (Z): it takes a star away. MoveStars uses it at a star's tail, to undo what DrawStar did. }
procedure ClearStar(X, Y, Z: Word); near; assembler;
asm
  mov es,SegA000
  mov ax,word ptr Y
  mov di,ax
  shl di,8
  shl ax,6
  add di,ax
  add di,word ptr X
  mov ax,word ptr Z
  cmp ax,$190
  jb @brightPixel
  mov al,byte ptr es:[di]
  shr al,7
  add byte ptr es:[di],al
  jmp @done
@brightPixel:
  cmp ax,$12C
  jb @square
  mov al,byte ptr es:[di]
  shr al,7
  add al,al
  add byte ptr es:[di],al
  jmp @done
@square:
  cmp ax,$C8
  jb @cross
  mov al,byte ptr es:[di]
  shr al,7
  add al,al
  add byte ptr es:[di],al
  mov al,byte ptr es:[di+1]
  shr al,7
  add byte ptr es:[di+1],al
  mov al,byte ptr es:[di+$140]
  shr al,7
  add byte ptr es:[di+$140],al
  mov al,byte ptr es:[di+$141]
  shr al,7
  add al,al
  add byte ptr es:[di+$141],al
  jmp @done
@cross:
  cmp ax,$64
  jb @bigStar
  sub di,$140
  mov al,byte ptr es:[di]
  shr al,7
  add al,al
  add byte ptr es:[di],al
  mov al,byte ptr es:[di-1]
  shr al,7
  add al,al
  add byte ptr es:[di-1],al
  mov al,byte ptr es:[di+1]
  shr al,7
  add al,al
  add byte ptr es:[di+1],al
  mov al,byte ptr es:[di-$140]
  shr al,7
  add al,al
  add byte ptr es:[di-$140],al
  mov al,byte ptr es:[di+$140]
  shr al,7
  add al,al
  add byte ptr es:[di+$140],al
  jmp @done
@bigStar:
  sub di,$280
  mov al,byte ptr es:[di]
  shr al,7
  add al,al
  add byte ptr es:[di],al
  mov al,byte ptr es:[di-2]
  shr al,7
  add al,al
  add byte ptr es:[di-2],al
  mov al,byte ptr es:[di+2]
  shr al,7
  add al,al
  add byte ptr es:[di+2],al
  mov al,byte ptr es:[di-1]
  shr al,7
  add al,al
  add byte ptr es:[di-1],al
  mov al,byte ptr es:[di+1]
  shr al,7
  add al,al
  add byte ptr es:[di+1],al
  mov al,byte ptr es:[di-$140]
  shr al,7
  add al,al
  add byte ptr es:[di-$140],al
  mov al,byte ptr es:[di-$280]
  shr al,7
  add al,al
  add byte ptr es:[di-$280],al
  mov al,byte ptr es:[di+$140]
  shr al,7
  add al,al
  add byte ptr es:[di+$140],al
  mov al,byte ptr es:[di+$280]
  shr al,7
  add al,al
  add byte ptr es:[di+$280],al
  mov al,byte ptr es:[di-$141]
  shr al,7
  add al,al
  add byte ptr es:[di-$141],al
  mov al,byte ptr es:[di-$13F]
  shr al,7
  add al,al
  add byte ptr es:[di-$13F],al
  mov al,byte ptr es:[di+$13F]
  shr al,7
  add al,al
  add byte ptr es:[di+$13F],al
  mov al,byte ptr es:[di+$141]
  shr al,7
  add al,al
  add byte ptr es:[di+$141],al
@done:
end;

{ 4:0A37. ClearStar's reverse: subtracts the same, which draws the star on the background of colour $FF. MoveStars
  uses it at a star's head. }
procedure DrawStar(X, Y, Z: Word); near; assembler;
asm
  mov es,SegA000
  mov ax,word ptr Y
  mov di,ax
  shl di,8
  shl ax,6
  add di,ax
  add di,word ptr X
  mov ax,word ptr Z
  cmp ax,$190
  jb @brightPixel
  mov al,byte ptr es:[di]
  shr al,7
  sub byte ptr es:[di],al
  jmp @done
@brightPixel:
  cmp ax,$12C
  jb @square
  mov al,byte ptr es:[di]
  shr al,7
  add al,al
  sub byte ptr es:[di],al
  jmp @done
@square:
  cmp ax,$C8
  jb @cross
  mov al,byte ptr es:[di]
  shr al,7
  add al,al
  sub byte ptr es:[di],al
  mov al,byte ptr es:[di+1]
  shr al,7
  sub byte ptr es:[di+1],al
  mov al,byte ptr es:[di+$140]
  shr al,7
  sub byte ptr es:[di+$140],al
  mov al,byte ptr es:[di+$141]
  shr al,7
  add al,al
  sub byte ptr es:[di+$141],al
  jmp @done
@cross:
  cmp ax,$64
  jb @bigStar
  sub di,$140
  mov al,byte ptr es:[di]
  shr al,7
  add al,al
  sub byte ptr es:[di],al
  mov al,byte ptr es:[di-1]
  shr al,7
  add al,al
  sub byte ptr es:[di-1],al
  mov al,byte ptr es:[di+1]
  shr al,7
  add al,al
  sub byte ptr es:[di+1],al
  mov al,byte ptr es:[di-$140]
  shr al,7
  add al,al
  sub byte ptr es:[di-$140],al
  mov al,byte ptr es:[di+$140]
  shr al,7
  add al,al
  sub byte ptr es:[di+$140],al
  jmp @done
@bigStar:
  sub di,$280
  mov al,byte ptr es:[di]
  shr al,7
  add al,al
  sub byte ptr es:[di],al
  mov al,byte ptr es:[di-2]
  shr al,7
  add al,al
  sub byte ptr es:[di-2],al
  mov al,byte ptr es:[di+2]
  shr al,7
  add al,al
  sub byte ptr es:[di+2],al
  mov al,byte ptr es:[di-1]
  shr al,7
  add al,al
  sub byte ptr es:[di-1],al
  mov al,byte ptr es:[di+1]
  shr al,7
  add al,al
  sub byte ptr es:[di+1],al
  mov al,byte ptr es:[di-$140]
  shr al,7
  add al,al
  sub byte ptr es:[di-$140],al
  mov al,byte ptr es:[di-$280]
  shr al,7
  add al,al
  sub byte ptr es:[di-$280],al
  mov al,byte ptr es:[di+$140]
  shr al,7
  add al,al
  sub byte ptr es:[di+$140],al
  mov al,byte ptr es:[di+$280]
  shr al,7
  add al,al
  sub byte ptr es:[di+$280],al
  mov al,byte ptr es:[di-$141]
  shr al,7
  add al,al
  sub byte ptr es:[di-$141],al
  mov al,byte ptr es:[di-$13F]
  shr al,7
  add al,al
  sub byte ptr es:[di-$13F],al
  mov al,byte ptr es:[di+$13F]
  shr al,7
  add al,al
  sub byte ptr es:[di+$13F],al
  mov al,byte ptr es:[di+$141]
  shr al,7
  add al,al
  sub byte ptr es:[di+$141],al
@done:
end;

{ 4:0BBD. One step of the stars: each one's head (I) comes nearer and is drawn; its tail (J, $200 on), once 16
  behind, follows and is taken away. A star whose tail is gone or off the screen starts again far away, or stops when
  there are more than StarLimit. }
procedure MoveStars; near;
var
  Z, Unused, SX, SY, I, J, Left: Integer;
begin
  Left := StarCount;
  for I := 0 to StarCount do
  begin
    Dec(StarZ^[I], Speed);
    Z := StarZ^[I];
    if Z > 0 then
    begin
      SX := StarX^[I] shl 8 div Z + $A0;
      SY := StarY^[I] shl 8 div Z + $64;
      if (SX >= 3) and (SX <= $13C) and (SY >= 2) and (SY <= $C5) then
        DrawStar(SX, SY, Z)
    end;
    J := I + 1 + $1FF;
    if (StarZ^[J] <= -1) or (StarZ^[J] >= Z + $10) then
    begin
      Dec(StarZ^[J], Speed);
      Z := StarZ^[J];
      if Z <= 0 then
      begin
        if Left <= StarLimit then
          ResetStar(I)
        else
        begin
          if Left > 0 then
            Dec(Left);
          StarZ^[I] := -1;
          StarZ^[J] := -1
        end
      end
      else if Z < $1F4 then
      begin
        SX := StarX^[J] shl 8 div Z + $A0;
        SY := StarY^[J] shl 8 div Z + $64;
        if (SX < 3) or (SX > $13C) or (SY < 2) or (SY > $C5) then
        begin
          if Left <= StarLimit then
            ResetStar(I)
          else
          begin
            if Left > 0 then
              Dec(Left);
            StarZ^[I] := -1;
            StarZ^[J] := -1
          end
        end
        else
          ClearStar(SX, SY, Z)
      end
    end
  end
end;

{ 4:0DB1. Moves the two lines of text in DrawScreen up to the bright colours: a pixel C other than 0 becomes
  $C0 + 2C. }
procedure Brighten; near;
begin
  asm
    mov ax,DrawScreen
    mov es,ax
    mov di,$1040
    mov dx,$1D60
    cld
    xor cx,cx
@pixelPair:
    mov cx,word ptr es:[di]
    and cx,cx
    je @nextPair
    and cl,cl
    je @highByte
    add cl,cl
    add cl,$C0
    mov byte ptr es:[di],cl
    and ch,ch
    je @store
@highByte:
    add ch,ch
    add ch,$C0
@store:
    mov word ptr es:[di],cx
@nextPair:
    add di,2
    dec dx
    jne @pixelPair
  end
end;

{ 4:0E0E. Planet Number comes nearer through the stars under "NOW APPROACHING" and its name, until Esc or the
  end. }
procedure Approach(Number: Integer);
var
  I, Zoom: Integer;
  Unused: array[0..3] of Integer;
  Ticks: Integer;
  Num: String[3];
  Pic: Pointer;
  Pal: array[0..$2FF] of Byte;
  Name: String[40];
  Grow: Integer;
  Frame, Accel: Integer;
  F: File;
  PicA, PicB: Pointer;
  TextY, Unused2: Integer;
  WidthA, WidthB, OldRate: Word;
begin
  SetMode13;
  FontBlock := Ptr(PackedSelector, $7D00);
  ClearFont(1);
  LoadFont('FONTMN1', 1);
  CurrentFont := 1;
  Str(Number, Num);
  if Num[0] = #1 then
    Num := '00' + Num
  else if Num[0] = #2 then
    Num := '0' + Num;
  OpenData('PLANET.' + Num, F);
  ReadData(F, I, 2);                    { a word not used }
  ReadData(F, Name, 1);
  ReadData(F, Name[1], Length(Name));
  ReadData(F, Pal, $300);
  ReadData(F, Mem[PackedSelector:$6F40], $DC0);
  Close(F);
  DrawScreen := PackedSelector;
  WidthA := TextWidth(Name);
  FillBytes(@Mem[DrawScreen:$1040], $4B00, 0);
  DrawString(0, $D, Name);
  PicA := Ptr(DrawScreen, $1040);
  Name := 'NOW APPROACHING';
  DrawString(0, $23, Name);
  PicB := Ptr(DrawScreen, $2BC0);
  WidthB := TextWidth(Name);
  Brighten;
  for I := 0 to $1FF do
    NewStar(I);
  FillChar(Pal[$2FD], 3, 0);            { colour $FF, the background, black }
  SetBiosPalette(@Pal);
  Pic := Ptr(PackedSelector, $6F40);
  StarCount := $1F;
  TimerTicks := 0;
  Zoom := 2;
  Frame := -$8C;                        { stars only to -$14, then the text; from 0 the planet, from $15F faster }
  StarLimit := StarCount;
  Grow := 2;
  Accel := 0;
  TextY := $78;
  Unused2 := 4;                         { written, never read }
  if KeyboardOn then
  begin
    FillChar(Keys, $60, 0);
    KeyHit := False
  end;
  if SoundOn and not SpeakerOnly then
  begin
    GameChannels;
    if EffectVolume <= 0 then
      SetEffectVolume(1)
    else
      SetEffectVolume(EffectVolume);
    LastVoice := 0;
    PaletteActive := True;
    OldRate := Samples[9].Rate;
    Samples[9].Rate := $BB8
  end;
  asm                                   { the screen in colour $FF }
    mov es,SegA000
    xor di,di
    mov cx,$7D00
    mov ax,$FFFF
    cld
    rep stosw
  end;
  TimerTicks := 0;
  repeat
    if TimerTicks = 0 then              { a frame inside a tick: wait, and allow more stars; else fewer }
    begin
      repeat
      until TimerTicks <> 0;
      if (StarCount <= StarLimit) and (StarLimit < $1FD) then
        Inc(StarLimit, 2);
      if StarCount < StarLimit then
        Inc(StarCount)
    end
    else if StarLimit > $64 then
      Dec(StarLimit, 3);
    Ticks := TimerTicks + 1;
    TimerTicks := 0;
    if Frame > $15E then
    begin
      { Inc(Frame) below makes it $2BE again, so effect 1 starts every frame, as in the exe }
      if Frame <> $2BD then
      begin
        Frame := $2BD;
        if not SpeakerOnly then
          PlayEffect(1)
      end;
      Inc(Accel, Ticks);
      Inc(Zoom, Accel);
      if Zoom > $C8 then
      begin
        Frame := $384;                  { never read: Break leaves the loop, as in the exe }
        Break
      end;
      DrawZoom(Pic^, Zoom, Zoom * $33 shr 6)
    end
    else if Frame > -$14 then
    begin
      MoveStars;
      if Grow < $40 then
        Inc(Grow);
      Inc(TextY);
      if TextY > $BB then
        TextY := $BB;
      DrawStretch(PicA^, TextY, WidthA, $16, WidthA * Word(Grow) shr 6, Grow * $16 shr 6);
      DrawStretch(PicB^, $4B - Grow, WidthB, $16, WidthB * Word(Grow) shr 6, Grow * $16 shr 6);
      if Frame > 0 then
      begin
        if (Zoom = 8) and not SpeakerOnly then
          PlayEffect(9);
        if Zoom < $40 then
          Inc(Zoom);
        DrawZoom(Pic^, Zoom, Zoom * $33 shr 6)
      end
    end
    else
      MoveStars;
    Inc(Frame)
  until Keys[1] or (Frame > $384);     { Frame never passes $2BE, so only Esc or the Break end it, as in the exe }
  asm                                   { after a retrace the whole palette white, then the screen cleared }
    mov dx,$3DA
@startRetrace:
    in al,dx
    test al,8
    je @startRetrace
@endRetrace:
    in al,dx
    test al,8
    jne @endRetrace
    mov dx,$3C8
    xor al,al
    out dx,al
    inc dx
    cld
    mov cx,$100
@palEntry:
    mov al,$3F
    out dx,al
    mov al,$3F
    out dx,al
    mov al,$3F
    out dx,al
    loop @palEntry
    mov es,SegA000
    xor di,di
    db $66; xor ax,ax
    mov cx,$3E80
    db $66; rep stosw
  end;
  Keys[1] := False;
  if SoundOn and not SpeakerOnly then
    Samples[9].Rate := OldRate;
  NoSound
end;

begin
  GetMem(StarX, $800);
  GetMem(StarY, $800);
  GetMem(StarZ, $800)
end.
