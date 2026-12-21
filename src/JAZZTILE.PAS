{ JazzTile: Jazz Jackrabbit 1.3's level drawing and palette cycling (JAZZ.EXE, 6:0002-2221); the edge drawers
are in TILEDRAW.ASM. Reconstructed from the executable's code. }
unit JazzTile;
{$F+,G+,S-,R-,I-}
{$C MOVEABLE PRELOAD PERMANENT}
interface

var
  { CyclePalette's step ($00 to $70 by $10), then the edge drawers' state (TILEDRAW.ASM) }
  CycleStep: Byte;
  TileX: Word;
  MapX: Word;
  TileY: Word;
  MapY: Word;
  Plane: Word;
  DrawStart: Word;
  ShadeRow: Word;
  RowsToWater: Word;                    { rows left above the water line; high byte $80 under water }
  WaterRow: Word;                       { the water line's row in the view (WaterLevel - ViewY) }
  LinesLeft: Byte;

procedure CyclePalette;
procedure DrawView(Cycle: Boolean);
procedure RightEdge1;
procedure LeftEdge1;
procedure TopEdge1;
procedure BottomEdge1;
procedure RightEdge2;
procedure LeftEdge2;
procedure TopEdge2;
procedure BottomEdge2;
procedure RightEdge3;
procedure LeftEdge3;
procedure TopEdge3;
procedure BottomEdge3;
procedure RightEdge4;
procedure LeftEdge4;
procedure TopEdge4;
procedure BottomEdge4;

implementation

uses Cutscene, JazzData, JazzVga;

{ 6:0002. The level's moving colours, into BlendPalette and (unless Fading) the DAC. By LevelKind: 11 darkens
  colours $80 to $EF as the view sinks under the water, 2 sets $9C to $FF from Gradient by the view's height, 8 and
  9 shift colours from $80 with the view, 8 to 10 cycle others. Then on OddFrame the cycle every level has: colours $70
  to $7E, and $F0 to $FE with the water in view. Nothing without AnimateColors, nor at low detail when Test8086
  is 2. }
procedure CyclePalette;
var
  P1, P2: Word;
  B: Byte;
  I, J: Word;
  Y, Light: Integer;
  Unused: Word;
  Src, Dst: Word;
begin
  if not AnimateColors or (Test8086 = 2) and (Detail = 0) then
    Exit;
  if LevelKind = 11 then
  begin
    Light := ViewY - WaterLevel;
    if Light >= 0 then
    begin
      if Light > $1FE then
        Light := 0
      else
        Light := $FF - Light shr 1;
      Src := Ofs(MainPalette[$80]);
      Dst := Ofs(BlendPalette[0][$180]);
      if not Fading then
        asm
          cld
          mov dx,$3C8
          mov al,$80
          out dx,al
          inc dx
          mov di,Src
          mov si,Dst
          mov cx,$150
          xor ah,ah
        @1:
          mov al,[di]
          mul byte ptr Light
          shr ax,8
          mov [si],al
          out dx,al
          inc si
          inc di
          dec cx
          jne @1
          mov dx,$3C8
          mov al,$FF
          out dx,al
          inc dx
          xor ax,ax
          out dx,al
          mov si,Dst
          xor ax,ax
          out dx,al
          mov al,$3F
          mul byte ptr Light
          shr ax,8
          mov [si+$2FF],al        { meant for colour $FF's blue, but si is Dst: $180 bytes past it }
          out dx,al
        end
      else
        asm
          cld
          mov di,Src
          mov si,Dst
          mov cx,$150
          xor ah,ah
        @1:
          mov al,[di]
          mul byte ptr Light
          shr ax,8
          mov [si],al
          inc si
          inc di
          dec cx
          jne @1
          mov al,$3F
          mul byte ptr Light
          shr ax,8
          mov si,Dst
          mov [si+$2FF],al        { $180 bytes past colour $FF's blue, as above }
        end
    end
  end
  else if (ShadeChanged or Fading) and (LevelKind = 2) then
  begin
    Y := ViewY - 10;
    if Y < 0 then
      Y := 0;
    P1 := Ofs(Gradient[Y div 3]);
    B := RowShade[Y];
    { colours B to $FF, then $9C to B - 1: the 100 colours from $9C, 300 bytes }
    I := $300 - B * 2 - B;
    J := 300 - I;
    if not Fading then
      asm
        cld
        mov cx,I
        mov si,P1
        mov dx,$3C8
        mov al,B
        out dx,al
        inc dl
        jcxz @3
        cmp SlowColors,1
        jne @2
      @1:
        lodsb
        out dx,al
        loop @1
        jmp @3
      @2:
        outsb
        loop @2
      @3:
        mov cx,J
        dec dl
        mov al,$9C
        out dx,al
        inc dl
        jcxz @6
        cmp SlowColors,1
        jne @5
      @4:
        lodsb
        out dx,al
        loop @4
        jmp @6
      @5:
        outsb
        loop @5
      @6:
      end;
    CopyBytes(@Mem[DSeg:P1], @BlendPalette[0][B * 3], I);
    CopyBytes(@Mem[DSeg:P1 + I], @BlendPalette[0][$9C * 3], J)
  end
  else
  begin
    if LevelKind = 8 then
    begin
      P1 := Ofs(BlendPalette[0][$180]);
      for I := 0 to 7 do
        for J := 0 to 7 do
          Move(UntintedPalette[I + $80 + J shl 3],
            BlendPalette[0][(((J + ViewY shr 2) and 7) * 8 + ((ViewPixelX shr 2 + I) and 7)) * 3 + $180], 3);
      B := FrameCount and $1F + $C0;
      J := $240;
      for I := 0 to $1F do
      begin
        Move(UntintedPalette[B], BlendPalette[0][J], 3);
        Inc(B);
        Inc(J, 3);
        if B > $DF then
          B := $C0
      end;
      if not Fading then
        asm
          mov si,P1
          mov cx,$120
          mov dx,$3C8
          mov al,$80
          out dx,al
          inc dl
          cmp SlowColors,1
          jne @2
        @1:
          lodsb
          out dx,al
          loop @1
          jmp @3
        @2:
          outsb
          loop @2
        @3:
        end
    end;
    if LevelKind = 9 then
    begin
      P1 := Ofs(BlendPalette[0][$180]);
      for I := 0 to $1F do
        Move(UntintedPalette[I + $80], BlendPalette[0][((ViewPixelX shr 1 + I + ViewY) and $1F) * 3 + $180], 3);
      if not Fading then
        asm
          mov si,P1
          mov cx,$60
          mov dx,$3C8
          mov al,$80
          out dx,al
          inc dl
          cmp SlowColors,1
          jne @2
        @1:
          lodsb
          out dx,al
          loop @1
          jmp @3
        @2:
          outsb
          loop @2
        @3:
        end
    end;
    if LevelKind in [9..10] then
    begin
      P1 := Ofs(BlendPalette[0][$1E0]);
      B := FrameCount and $1F + $C0;
      J := $240;
      for I := 0 to $1F do
      begin
        Move(UntintedPalette[B], BlendPalette[0][J], 3);
        Inc(B);
        Inc(J, 3);
        if B > $DF then
          B := $C0
      end;
      B := FrameCount and $1F + $A0;
      J := $1E0;
      for I := 0 to $1F do
      begin
        Move(UntintedPalette[B], BlendPalette[0][J], 3);
        Inc(B);
        Inc(J, 3);
        if B > $BF then
          B := $A0
      end;
      if not Fading then
        asm
          mov si,P1
          mov cx,$C0
          mov dx,$3C8
          mov al,$A0
          out dx,al
          inc dl
          cmp SlowColors,1
          jne @2
        @1:
          lodsb
          out dx,al
          loop @1
          jmp @3
        @2:
          outsb
          loop @2
        @3:
        end
    end;
    if LevelKind = 10 then
    begin
      P1 := Ofs(BlendPalette[0][$180]);
      B := FrameCount and $1F + $80;
      J := $180;
      for I := 0 to $1F do
      begin
        Move(UntintedPalette[B], BlendPalette[0][J], 3);
        Inc(B);
        Inc(J, 3);
        if B > $9F then
          B := $80
      end;
      if not Fading then
        asm
          mov si,P1
          mov cx,$60
          mov dx,$3C8
          mov al,$80
          out dx,al
          inc dl
          cmp SlowColors,1
          jne @2
        @1:
          lodsb
          out dx,al
          loop @1
          jmp @3
        @2:
          outsb
          loop @2
        @3:
        end
    end
  end;
  if OddFrame then
  begin
    Inc(CycleStep, $10);
    if CycleStep > $70 then
      CycleStep := 0;
    P2 := Ofs(CycleTable[CycleStep]);
    if not Fading then
      asm
        mov dx,$3C8
        mov cx,$2D
        mov si,P2
        mov al,$70
        out dx,al
        inc dx
        cmp SlowColors,1
        jne @2
      @1:
        lodsb
        out dx,al
        loop @1
        jmp @3
      @2:
        outsb
        loop @2
      @3:
      end;
    CopyBytes(@Mem[DSeg:P2], @BlendPalette[0][$150], $2D);
    if ((LevelKind >= 3) and (LevelKind < 8) or (LevelKind = 11)) and (ViewY + $A7 >= WaterLevel) then
    begin
      P2 := Ofs(CycleTable[CycleStep + $80]);
      if not Fading then
        asm
          mov dx,$3C8
          mov cx,$2D
          mov si,P2
          mov al,$F0
          out dx,al
          inc dx
          cmp SlowColors,1
          jne @2
        @1:
          lodsb
          out dx,al
          loop @1
          jmp @3
        @2:
          outsb
          loop @2
        @3:
        end;
      CopyBytes(@Mem[DSeg:P2], @BlendPalette[0][$2D0], $2D)
    end
  end
end;

{ 6:05DD. The whole view into the three video pages, the rows under WaterLevel in the colours $80 up; a tile's
  colour $7F becomes $1F where the map word's high bit is set. Cycle and RowColor are not used. }
procedure DrawViewLow(Cycle: Boolean); near;
var
  I, MapRow, TileRow, MapCol, TileCol, Unused: Word;
  RowColor: Byte;
  SavedOffset: Word;
  Map: Pointer;
  Shade: Byte;
begin
  Unused := TileSelector;               { written, never read }
  SavedOffset := DrawOffset;
  FlipPage(DrawOffset);
  ShadeChanged := True;
  Map := DrawMap;
  for I := 0 to $A6 do
  begin
    TileRow := ((ViewY + I) and $1F) shl 5;
    MapRow := ((ViewY + I) shr 5) shl 1;
    RowColor := RowShade[ViewY + I];
    if WaterLevel <= ViewY + I then
      Shade := $80
    else
      Shade := 0;
    for DrawPlane := 0 to 3 do
    begin
      if DrawPlane = 0 then
        asm
          mov dx,$3C5
          mov al,$0F
          out dx,al
        end
      else
        asm
          mov dx,$3C5
          mov al,1
          mov cx,DrawPlane
          shl al,cl
          out dx,al
        end;
      MapCol := ViewX shr 3;
      TileCol := (ViewX and 7) shl 2;
      asm
        push ds
        mov ax,SegA000
        mov es,ax
        mov di,DrawOffset
        mov ch,Shade
        mov cl,$54
        lds si,Map
        mov ax,MapCol
        shl ax,7
        add ax,MapRow
        add si,ax
        lodsw
        push ds
        xor bh,bh
        mov bl,al
        shl bx,2
        mov dx,SEG TilePtrs
        mov ds,dx
        add bx,offset TilePtrs
        mov dx,[bx+2]
        mov bx,[bx]
        mov ds,dx
        add bx,TileCol
        add bx,TileRow
      @1:
        cmp TileCol,$1C
        jle @2
        mov TileCol,0
        inc MapCol
        pop ds
        lds si,Map
        mov ax,MapCol
        shl ax,7
        add ax,MapRow
        add si,ax
        lodsw
        push ds
        xor bh,bh
        mov bl,al
        shl bx,2
        mov dx,SEG TilePtrs
        mov ds,dx
        add bx,offset TilePtrs
        mov dx,[bx+2]
        mov bx,[bx]
        mov ds,dx
        add bx,TileRow
      @2:
        mov al,[bx]
        cmp al,$FF
        je @3
        cmp al,$7F
        jne @4
        test ah,$80
        je @4
        mov al,$1F
      @4:
        add al,ch
        cmp di,$4590
        jle @5
        sub di,$3ABC
      @5:
        mov es:[di],al
        mov es:[di+$3ABC],al
        mov es:[di+$7578],al
      @3:
        add TileCol,4
        add bx,4
        inc di
        dec cl
        jne @1
        pop ds
        pop ds
      end;
      Inc(TileRow)
    end;
    Inc(DrawOffset, $54)
  end;
  DrawOffset := SavedOffset
end;

{ 6:07B4. The whole view into the three video pages, a tile's colour $7F taken from RowShade ($1F where the map
  word's high bit is set); the palette cycles before when Cycle is set, after when not. }
procedure DrawViewHigh(Cycle: Boolean); near;
var
  I, MapRow, TileRow, MapCol, TileCol, Unused1: Word;
  RowColor: Byte;
  SavedOffset: Word;
  Map: Pointer;
  Unused2: Byte;                        { DrawViewLow's Shade has its place here; never used }
begin
  Map := DrawMap;
  Unused1 := TileSelector;              { written, never read }
  SavedOffset := DrawOffset;
  FlipPage(DrawOffset);
  ShadeChanged := True;
  if Cycle then
    CyclePalette;
  for I := 0 to $A6 do
  begin
    TileRow := ((ViewY + I) and $1F) shl 5;
    MapRow := ((ViewY + I) shr 5) shl 1;
    RowColor := RowShade[ViewY + I];
    for DrawPlane := 0 to 3 do
    begin
      if DrawPlane = 0 then
        asm
          mov dx,$3C5
          mov al,$0F
          out dx,al
        end
      else
        asm
          mov dx,$3C5
          mov al,1
          mov cx,DrawPlane
          shl al,cl
          out dx,al
        end;
      MapCol := ViewX shr 3;
      TileCol := (ViewX and 7) shl 2;
      asm
        push ds
        mov ax,SegA000
        mov es,ax
        mov di,DrawOffset
        mov ch,RowColor
        mov cl,$54
        lds si,Map
        mov ax,MapCol
        shl ax,7
        add ax,MapRow
        add si,ax
        lodsw
        push ds
        xor bh,bh
        mov bl,al
        shl bx,2
        mov dx,SEG TilePtrs
        mov ds,dx
        add bx,offset TilePtrs
        mov dx,[bx+2]
        mov bx,[bx]
        mov ds,dx
        add bx,TileCol
        add bx,TileRow
      @1:
        cmp TileCol,$1C
        jle @2
        mov TileCol,0
        inc MapCol
        pop ds
        lds si,Map
        mov ax,MapCol
        shl ax,7
        add ax,MapRow
        add si,ax
        lodsw
        push ds
        xor bh,bh
        mov bl,al
        shl bx,2
        mov dx,SEG TilePtrs
        mov ds,dx
        add bx,offset TilePtrs
        mov dx,[bx+2]
        mov bx,[bx]
        mov ds,dx
        add bx,TileRow
      @2:
        mov al,[bx]
        cmp al,$FF
        je @3
        cmp al,$7F
        jne @4
        mov al,ch
        test ah,$80
        je @4
        mov al,$1F
      @4:
        cmp di,$4590
        jle @5
        sub di,$3ABC
      @5:
        mov es:[di],al
        mov es:[di+$3ABC],al
        mov es:[di+$7578],al
      @3:
        add TileCol,4
        add bx,4
        inc di
        dec cl
        jne @1
        pop ds
        pop ds
      end;
      Inc(TileRow)
    end;
    Inc(DrawOffset, $54)
  end;
  DrawOffset := SavedOffset;
  if not Cycle then
    CyclePalette
end;

{ 6:0974. DrawViewLow once the whole view is under water (WaterViewY), else DrawViewHigh. }
procedure DrawView(Cycle: Boolean);
begin
  if ViewY >= WaterViewY then
    DrawViewLow(Cycle)
  else
    DrawViewHigh(Cycle)
end;

{$L TILEDRAW.OBJ}
procedure RightEdge1; external;
procedure LeftEdge1; external;
procedure TopEdge1; external;
procedure BottomEdge1; external;
procedure RightEdge2; external;
procedure LeftEdge2; external;
procedure TopEdge2; external;
procedure BottomEdge2; external;
procedure RightEdge3; external;
procedure LeftEdge3; external;
procedure TopEdge3; external;
procedure BottomEdge3; external;
procedure RightEdge4; external;
procedure LeftEdge4; external;
procedure TopEdge4; external;
procedure BottomEdge4; external;

{ 6:0994. The jump steps over 15 bytes of text that the exe keeps in its code here. }
begin
  CycleStep := 0;
  asm
    jmp @1
    db 'fucking rejects'
  @1:
  end
end.
