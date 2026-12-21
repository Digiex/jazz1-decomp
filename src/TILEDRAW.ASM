; TileDraw: the edge drawers of Jazz Jackrabbit 1.3's scrolling view (JAZZ.EXE, 6:09AF-2221), linked by
; JazzTile. Reconstructed from the executable's code; 386 code, assembled with Turbo Assembler 3.2.
;
; When the view scrolls, Scroll calls one of the far routines here (through ScrollLeft..ScrollDown) to draw
; what came into view: a column one byte (four pixels) wide and 167 lines high (RightEdge, LeftEdge), or a
; line 81 bytes wide (TopEdge, BottomEdge). Each works out where that is in the level and in video memory and
; calls its near drawer (DrawColumn, DrawRow). LevelLoop chooses one of four variants by LevelKind:
;   1 (LevelKind 1): colour 7Fh is drawn as 1Fh in tiles flagged 80h in the map;
;   2 (the other levels): the tiles as they are;
;   3 (LevelKind 2): colour 7Fh in tiles not flagged takes the line's shade from RowShade;
;   4 (LevelKind 3 to 7 and 11): colours under the water line (WaterLevel) are moved up by 80h.
; Variants 3 and 4 also draw 7Fh as 1Fh in flagged tiles. In all four, colour 0FFh is transparent: the byte in
; video memory is left as it is.
;
; ViewX counts bytes of a line (four pixels each), ViewY lines. The level map (DrawMap) is stored by columns
; of 64 words: the low byte a tile number, bit 7 of the high byte the flag. A tile (TilePtrs) is 32 rows of
; 32 bytes, a byte a pixel. The view is in unchained VGA memory, 84 (54h) bytes a line, kept three times over
; at 3ABCh bytes apart; an offset past 4590h wraps back by 3ABCh, as DrawOffset does in Scroll.
;
; A drawer makes four passes, one for each pixel of a group of four (PlaneMasks), and in each draws the strip
; in parts: First, the part of the first tile in view; Mid, each whole tile after it; Last, the rest. Each
; part has a loop for plain tiles and one for flagged tiles (Flag), and of each a straight loop (Pixel), used
; when the part cannot pass 4590h, and one that tests for the wrap at every step (Wrap). Put labels the store,
; Step the move to the next pixel, Done the place where a part's loops meet.
; In the drawers: es:di is the place in video memory, gs:si the map word, fs:bx the tile's pixel, cl the
; pixels left in the part, al the colour, ah the tile's flags and dx the VGA sequencer's data port; in variant 3,
; ch is the shade, and ah in DrawColumn3 the shade's step pattern once the tile is known to be plain.
.386
DATA segment word public use16
  extrn SegA000:word, DrawMap:dword
  extrn TileX:word, MapX:word, TileY:word, MapY:word, Plane:word, DrawStart:word
  extrn ShadeRow:word, RowsToWater:word, WaterRow:word, LinesLeft:byte
  extrn ViewX:word, ViewY:word, DrawOffset:word, WaterLevel:word
  extrn RowShade:byte, TilePtrs:dword
DATA ends

CODE segment byte public use16 'CODE'
assume cs:CODE, ds:DATA

; The map mask for each pass, by Plane (4 down to 1): pass 4 writes the first pixel of each group of four
; into all four planes, then passes 3, 2 and 1 write the second, third and fourth into planes 1, 2 and 3 alone.
; Entry 0 is not used.
PlaneMasks db 0, 8, 4, 2, 0Fh

public RightEdge1, LeftEdge1, TopEdge1, BottomEdge1, RightEdge2, LeftEdge2, TopEdge2, BottomEdge2
public RightEdge3, LeftEdge3, TopEdge3, BottomEdge3, RightEdge4, LeftEdge4, TopEdge4, BottomEdge4

; 6:09B4. Draws one byte's column (four pixels wide) of the view, 167 lines from the top down, into all three
; pages: variant 1, where colour 7Fh is drawn as 1Fh in tiles flagged 80h in the map.
; In: es = SegA000; di = the column's top in the first page, at most 4590h; MapX, MapY: the map column and
; the top tile's row times 2; TileX: the column's first pixel in the tile's row (0 to 28); TileY: the top
; line's row in the tile, times 32. Uses DrawStart, Plane and LinesLeft; leaves TileX 4 higher.
DrawColumn1 proc near
  mov word ptr DrawStart,di             ; di: the column's top in the first page
  mov dx,3C5h                           ; VGA sequencer data: the map mask (index 2 is taken as selected)
  mov word ptr Plane,4                  ; four passes, Plane 4 down to 1
DrawColumn1_PlaneLoop:
  mov di,word ptr DrawStart             ; each pass starts at the top
  mov bx,word ptr Plane
  mov al,byte ptr cs:PlaneMasks[bx]
  out dx,al                             ; the planes this pass writes
  lgs si,DrawMap
  mov ax,word ptr MapX
  shl ax,7
  add ax,word ptr MapY
  add si,ax                             ; gs:si: the top tile's word in the map (128 bytes a map column)
  mov byte ptr LinesLeft,0A7h           ; 167 lines
  mov ax,word ptr gs:[si]               ; al: the tile's number, ah: its flags
  add si,2                              ; si: the tile below
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]                  ; fs:bx: the tile, 32 rows of 32 bytes
  add bx,word ptr TileX                 ; the pass's pixel in the row
  add bx,word ptr TileY                 ; the row of the column's top line
  mov cx,400h
  sub cx,word ptr TileY
  shr cx,5                              ; cl: the top tile's lines in view, 1 to 32
  sub byte ptr LinesLeft,cl             ; LinesLeft: the lines below it
  test ah,80h                           ; flagged: 7Fh is drawn as 1Fh
  jne short DrawColumn1_FirstFlag
  cmp di,3B10h                          ; 32 lines (0A80h) from here stay within 4590h: no wrap test
  jbe short DrawColumn1_FirstPixel
DrawColumn1_FirstWrap:
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short DrawColumn1_FirstWrapPixel
  sub di,3ABCh                          ; and on in the loop without the test
DrawColumn1_FirstPixel:
  mov al,byte ptr fs:[bx]               ; al: the pixel
  cmp al,0FFh                           ; 0FFh: transparent, left as it is
  je short DrawColumn1_FirstStep
  mov byte ptr es:[di],al               ; the same in all three pages
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn1_FirstStep:
  add bx,20h                            ; the tile's next row
  add di,54h                            ; the next line, 84 bytes on
  dec cl
  jne short DrawColumn1_FirstPixel
  jmp short DrawColumn1_FirstDone
DrawColumn1_FirstWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn1_FirstWrapStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn1_FirstWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn1_FirstWrap       ; the wrap test at every line
DrawColumn1_FirstDone:
  jmp short DrawColumn1_NextTile
; the top tile, flagged: the same loops with 7Fh drawn as 1Fh
DrawColumn1_FirstFlag:
  cmp di,3B10h
  jbe short DrawColumn1_FirstFlagPixel
DrawColumn1_FirstFlagWrap:
  cmp di,4590h
  jbe short DrawColumn1_FirstFlagWrapPixel
  sub di,3ABCh
DrawColumn1_FirstFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn1_FirstFlagStep
  cmp al,7Fh
  jne short DrawColumn1_FirstFlagPut
  mov al,1Fh
DrawColumn1_FirstFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn1_FirstFlagStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn1_FirstFlagPixel
  jmp short DrawColumn1_NextTile
DrawColumn1_FirstFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn1_FirstFlagWrapStep
  cmp al,7Fh
  jne short DrawColumn1_FirstFlagWrapPut
  mov al,1Fh
DrawColumn1_FirstFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn1_FirstFlagWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn1_FirstFlagWrap
; each tile below: whole tiles while more than 32 lines are left, then the last
DrawColumn1_NextTile:
  mov ax,word ptr gs:[si]
  add si,2
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]
  add bx,word ptr TileX                 ; the pass's pixel in the tile's top row
  mov cl,byte ptr LinesLeft
  cmp cl,20h                            ; 32 or fewer left: the last tile
  jbe near ptr DrawColumn1_LastTile
  mov cl,20h                            ; a whole tile
  sub byte ptr LinesLeft,cl
  test ah,80h
  jne short DrawColumn1_MidFlag
  cmp di,3B10h
  jbe short DrawColumn1_MidPixel
DrawColumn1_MidWrap:
  cmp di,4590h
  jbe short DrawColumn1_MidWrapPixel
  sub di,3ABCh
DrawColumn1_MidPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn1_MidStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn1_MidStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn1_MidPixel
  jmp short DrawColumn1_MidDone
DrawColumn1_MidWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn1_MidWrapStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn1_MidWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn1_MidWrap
DrawColumn1_MidDone:
  jmp short DrawColumn1_NextTile
; a whole tile, flagged
DrawColumn1_MidFlag:
  cmp di,3B10h
  jbe short DrawColumn1_MidFlagPixel
DrawColumn1_MidFlagWrap:
  cmp di,4590h
  jbe short DrawColumn1_MidFlagWrapPixel
  sub di,3ABCh
DrawColumn1_MidFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn1_MidFlagStep
  cmp al,7Fh
  jne short DrawColumn1_MidFlagPut
  mov al,1Fh
DrawColumn1_MidFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn1_MidFlagStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn1_MidFlagPixel
  jmp short DrawColumn1_MidFlagDone
DrawColumn1_MidFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn1_MidFlagWrapStep
  cmp al,7Fh
  jne short DrawColumn1_MidFlagWrapPut
  mov al,1Fh
DrawColumn1_MidFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn1_MidFlagWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn1_MidFlagWrap
DrawColumn1_MidFlagDone:
  jmp near ptr DrawColumn1_NextTile
; the last tile: cl lines
DrawColumn1_LastTile:
  test ah,80h
  jne short DrawColumn1_LastFlag
  cmp di,3B10h
  jbe short DrawColumn1_LastPixel
DrawColumn1_LastWrap:
  cmp di,4590h
  jbe short DrawColumn1_LastWrapPixel
  sub di,3ABCh
DrawColumn1_LastPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn1_LastStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn1_LastStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn1_LastPixel
  jmp short DrawColumn1_LastDone
DrawColumn1_LastWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn1_LastWrapStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn1_LastWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn1_LastWrap
DrawColumn1_LastDone:
  jmp short DrawColumn1_PlaneDone
; the last tile, flagged
DrawColumn1_LastFlag:
  cmp di,3B10h
  jbe short DrawColumn1_LastFlagPixel
DrawColumn1_LastFlagWrap:
  cmp di,4590h
  jbe short DrawColumn1_LastFlagWrapPixel
  sub di,3ABCh
DrawColumn1_LastFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn1_LastFlagStep
  cmp al,7Fh
  jne short DrawColumn1_LastFlagPut
  mov al,1Fh
DrawColumn1_LastFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn1_LastFlagStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn1_LastFlagPixel
  jmp short DrawColumn1_PlaneDone
DrawColumn1_LastFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn1_LastFlagWrapStep
  cmp al,7Fh
  jne short DrawColumn1_LastFlagWrapPut
  mov al,1Fh
DrawColumn1_LastFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn1_LastFlagWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn1_LastFlagWrap
DrawColumn1_PlaneDone:
  inc word ptr TileX                    ; the next pass draws the next pixel of each group of four
  dec word ptr Plane
  jne near ptr DrawColumn1_PlaneLoop
  ret
DrawColumn1 endp

; 6:0C59. The column that comes into view on the right, drawn by DrawColumn1. Scroll calls it before it
; adds 1 to ViewX (DrawOffset is already moved), so the column is the old ViewX + 51h, byte 50h of the
; view.
RightEdge1 proc far
  mov ax,word ptr ViewX
  add ax,51h                            ; the new column: the old ViewX + 51h
  mov bx,ax
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: its first pixel in the tile's row
  shr bx,3
  mov word ptr MapX,bx                  ; MapX: its map column
  mov ax,word ptr ViewY
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: the top tile's row in the map, times 2
  mov ax,word ptr ViewY
  and ax,1Fh
  shl ax,5
  mov word ptr TileY,ax                 ; TileY: the top line's row in that tile, times 32
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset
  add di,50h                            ; byte 50h of the view's top line
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short RightEdge1_Draw
  sub di,3ABCh
RightEdge1_Draw:
  call DrawColumn1
  retf
RightEdge1 endp

; 6:0CA1. The column that comes into view on the left, drawn by DrawColumn1. Scroll has already taken 1
; from ViewX: the column is byte 0 of the view.
LeftEdge1 proc far
  mov ax,word ptr ViewX
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: the column's first pixel in the tile's row
  mov ax,word ptr ViewX
  shr ax,3
  mov word ptr MapX,ax                  ; MapX: its map column
  mov ax,word ptr ViewY
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: the top tile's row in the map, times 2
  mov ax,word ptr ViewY
  and ax,1Fh
  shl ax,5
  mov word ptr TileY,ax                 ; TileY: the top line's row in that tile, times 32
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset            ; byte 0 of the view's top line
  call DrawColumn1
  retf
LeftEdge1 endp

; 6:0CD9. Draws one line of the view, 81 bytes (324 pixels) from the left, into all three pages: variant 1, where
; colour 7Fh is drawn as 1Fh in tiles flagged 80h in the map.
; In: es = SegA000; di = the row's left end in the first page, at most 4590h; MapX, MapY: the left tile's
; map column and its row times 2; TileX: the view's first pixel in the tile's row (0 to 28); TileY: the
; line's row in the tile, times 32. Uses DrawStart, Plane and LinesLeft; leaves TileY 4 higher.
DrawRow1 proc near
  mov word ptr DrawStart,di             ; di: the row's left end in the first page
  mov dx,3C5h                           ; VGA sequencer data: the map mask (index 2 is taken as selected)
  mov word ptr Plane,4                  ; four passes, Plane 4 down to 1
DrawRow1_PlaneLoop:
  mov di,word ptr DrawStart             ; each pass starts at the left end
  mov bx,word ptr Plane
  mov al,byte ptr cs:PlaneMasks[bx]
  out dx,al                             ; the planes this pass writes
  lgs si,DrawMap
  mov ax,word ptr MapX
  shl ax,7
  add ax,word ptr MapY
  add si,ax                             ; gs:si: the left tile's word in the map
  mov byte ptr LinesLeft,51h            ; 81 bytes: LinesLeft counts bytes in the row drawers
  mov ax,word ptr gs:[si]               ; al: the tile's number, ah: its flags
  add si,80h                            ; si: the tile to the right, one map column on
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]                  ; fs:bx: the tile, 32 rows of 32 bytes
  add bx,word ptr TileX                 ; the view's first pixel in the row
  add bx,word ptr TileY                 ; the row, plus the pass's pixel
  mov cx,20h
  sub cx,word ptr TileX
  shr cx,2                              ; cl: the left tile's bytes in view, 1 to 8
  sub byte ptr LinesLeft,cl             ; LinesLeft: the bytes after it
  test ah,80h                           ; flagged: 7Fh is drawn as 1Fh
  jne short DrawRow1_FirstFlag
  cmp di,4588h                          ; 8 bytes from here stay within 4590h: no wrap test
  jbe short DrawRow1_FirstPixel
DrawRow1_FirstWrap:
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short DrawRow1_FirstWrapPixel
  sub di,3ABCh                          ; and on in the loop without the test
DrawRow1_FirstPixel:
  mov al,byte ptr fs:[bx]               ; al: the pixel
  cmp al,0FFh                           ; 0FFh: transparent, left as it is
  je short DrawRow1_FirstStep
  mov byte ptr es:[di],al               ; the same in all three pages
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow1_FirstStep:
  add bx,4                              ; the same plane's pixel in the next group of four
  inc di                                ; the next byte of the line
  dec cl
  jne short DrawRow1_FirstPixel
  jmp short DrawRow1_FirstDone
DrawRow1_FirstWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow1_FirstWrapStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow1_FirstWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow1_FirstWrap          ; the wrap test at every byte
DrawRow1_FirstDone:
  jmp short DrawRow1_NextTile
; the left tile, flagged: the same loops with 7Fh drawn as 1Fh
DrawRow1_FirstFlag:
  cmp di,4588h
  jbe short DrawRow1_FirstFlagPixel
DrawRow1_FirstFlagWrap:
  cmp di,4590h
  jbe short DrawRow1_FirstFlagWrapPixel
  sub di,3ABCh
DrawRow1_FirstFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow1_FirstFlagStep
  cmp al,7Fh
  jne short DrawRow1_FirstFlagPut
  mov al,1Fh
DrawRow1_FirstFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow1_FirstFlagStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow1_FirstFlagPixel
  jmp short DrawRow1_NextTile
DrawRow1_FirstFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow1_FirstFlagWrapStep
  cmp al,7Fh
  jne short DrawRow1_FirstFlagWrapPut
  mov al,1Fh
DrawRow1_FirstFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow1_FirstFlagWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow1_FirstFlagWrap
; each tile to the right: whole tiles while more than 8 bytes are left, then the last
DrawRow1_NextTile:
  mov ax,word ptr gs:[si]
  add si,80h
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]
  add bx,word ptr TileY                 ; the row, plus the pass's pixel
  mov cl,byte ptr LinesLeft
  cmp cl,8                              ; 8 or fewer left: the last tile
  jle near ptr DrawRow1_LastTile        ; signed (the columns use jbe): no difference for these counts
  mov cl,8                              ; a whole tile
  sub byte ptr LinesLeft,cl
  test ah,80h
  jne short DrawRow1_MidFlag
  cmp di,4588h
  jbe short DrawRow1_MidPixel
DrawRow1_MidWrap:
  cmp di,4590h
  jbe short DrawRow1_MidWrapPixel
  sub di,3ABCh
DrawRow1_MidPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow1_MidStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow1_MidStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow1_MidPixel
  jmp short DrawRow1_MidDone
DrawRow1_MidWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow1_MidWrapStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow1_MidWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow1_MidWrap
DrawRow1_MidDone:
  jmp short DrawRow1_NextTile
; a whole tile, flagged
DrawRow1_MidFlag:
  cmp di,4588h
  jbe short DrawRow1_MidFlagPixel
DrawRow1_MidFlagWrap:
  cmp di,4590h
  jbe short DrawRow1_MidFlagWrapPixel
  sub di,3ABCh
DrawRow1_MidFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow1_MidFlagStep
  cmp al,7Fh
  jne short DrawRow1_MidFlagPut
  mov al,1Fh
DrawRow1_MidFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow1_MidFlagStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow1_MidFlagPixel
  jmp short DrawRow1_MidFlagDone
DrawRow1_MidFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow1_MidFlagWrapStep
  cmp al,7Fh
  jne short DrawRow1_MidFlagWrapPut
  mov al,1Fh
DrawRow1_MidFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow1_MidFlagWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow1_MidFlagWrap
DrawRow1_MidFlagDone:
  jmp near ptr DrawRow1_NextTile
; the last tile: cl bytes
DrawRow1_LastTile:
  test ah,80h
  jne short DrawRow1_LastFlag
  cmp di,4588h
  jbe short DrawRow1_LastPixel
DrawRow1_LastWrap:
  cmp di,4590h
  jbe short DrawRow1_LastWrapPixel
  sub di,3ABCh
DrawRow1_LastPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow1_LastStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow1_LastStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow1_LastPixel
  jmp short DrawRow1_LastDone
DrawRow1_LastWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow1_LastWrapStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow1_LastWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow1_LastWrap
DrawRow1_LastDone:
  jmp short DrawRow1_PlaneDone
; the last tile, flagged
DrawRow1_LastFlag:
  cmp di,4588h
  jbe short DrawRow1_LastFlagPixel
DrawRow1_LastFlagWrap:
  cmp di,4590h
  jbe short DrawRow1_LastFlagWrapPixel
  sub di,3ABCh
DrawRow1_LastFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow1_LastFlagStep
  cmp al,7Fh
  jne short DrawRow1_LastFlagPut
  mov al,1Fh
DrawRow1_LastFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow1_LastFlagStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow1_LastFlagPixel
  jmp short DrawRow1_PlaneDone
DrawRow1_LastFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow1_LastFlagWrapStep
  cmp al,7Fh
  jne short DrawRow1_LastFlagWrapPut
  mov al,1Fh
DrawRow1_LastFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow1_LastFlagWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow1_LastFlagWrap
DrawRow1_PlaneDone:
  inc word ptr TileY                    ; the next pass draws the next pixel of each group of four
  dec word ptr Plane
  jne near ptr DrawRow1_PlaneLoop
  ret
DrawRow1 endp

; 6:0F68. The line that comes into view at the top, drawn by DrawRow1. Scroll has already taken 1 from
; ViewY: the line is the view's first.
TopEdge1 proc far
  mov ax,word ptr ViewX
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: the row's first pixel in the tile's row
  mov ax,word ptr ViewX
  shr ax,3
  mov word ptr MapX,ax                  ; MapX: the left tile's map column
  mov ax,word ptr ViewY
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: the row's tile row in the map, times 2
  mov ax,word ptr ViewY
  and ax,1Fh
  shl ax,5
  mov word ptr TileY,ax                 ; TileY: the line's row in the tile, times 32
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset            ; the view's top line
  call DrawRow1
  retf
TopEdge1 endp

; 6:0FA0. The line that comes into view at the bottom, drawn by DrawRow1. Scroll has already added 1
; to ViewY: the line is the view's last, line 166 (0A6h).
BottomEdge1 proc far
  mov ax,word ptr ViewX
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: the row's first pixel in the tile's row
  mov ax,word ptr ViewX
  shr ax,3
  mov word ptr MapX,ax                  ; MapX: the left tile's map column
  mov ax,word ptr ViewY
  add ax,0A6h                           ; the view's line 166, its last
  mov bx,ax
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: its tile row in the map, times 2
  and bx,1Fh
  shl bx,5
  mov word ptr TileY,bx                 ; TileY: its row in the tile, times 32
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset
  add di,3678h                          ; 166 lines of 54h on
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short BottomEdge1_Draw
  sub di,3ABCh
BottomEdge1_Draw:
  call DrawRow1
  retf
BottomEdge1 endp

; 6:0FE9. As DrawColumn1, for variant 2: the tiles as they are. The flag is not read, so there are no Flag loops.
DrawColumn2 proc near
  mov word ptr DrawStart,di             ; di: the column's top in the first page
  mov dx,3C5h                           ; VGA sequencer data: the map mask (index 2 is taken as selected)
  mov word ptr Plane,4                  ; four passes, Plane 4 down to 1
DrawColumn2_PlaneLoop:
  mov di,word ptr DrawStart             ; each pass starts at the top
  mov bx,word ptr Plane
  mov al,byte ptr cs:PlaneMasks[bx]
  out dx,al                             ; the planes this pass writes
  lgs si,DrawMap
  mov ax,word ptr MapX
  shl ax,7
  add ax,word ptr MapY
  add si,ax                             ; gs:si: the top tile's word in the map (128 bytes a map column)
  mov byte ptr LinesLeft,0A7h           ; 167 lines
  mov ax,word ptr gs:[si]               ; al: the tile's number, ah: its flags
  add si,2                              ; si: the tile below
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]                  ; fs:bx: the tile, 32 rows of 32 bytes
  add bx,word ptr TileX                 ; the pass's pixel in the row
  add bx,word ptr TileY                 ; the row of the column's top line
  mov cx,400h
  sub cx,word ptr TileY
  shr cx,5                              ; cl: the top tile's lines in view, 1 to 32
  sub byte ptr LinesLeft,cl             ; LinesLeft: the lines below it
  cmp di,3B10h                          ; 32 lines (0A80h) from here stay within 4590h: no wrap test
  jbe short DrawColumn2_FirstPixel
DrawColumn2_FirstWrap:
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short DrawColumn2_FirstWrapPixel
  sub di,3ABCh                          ; and on in the loop without the test
DrawColumn2_FirstPixel:
  mov al,byte ptr fs:[bx]               ; al: the pixel
  cmp al,0FFh                           ; 0FFh: transparent, left as it is
  je short DrawColumn2_FirstStep
  mov byte ptr es:[di],al               ; the same in all three pages
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn2_FirstStep:
  add bx,20h                            ; the tile's next row
  add di,54h                            ; the next line, 84 bytes on
  dec cl
  jne short DrawColumn2_FirstPixel
  jmp short DrawColumn2_NextTile
DrawColumn2_FirstWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn2_FirstWrapStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn2_FirstWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn2_FirstWrap       ; the wrap test at every line
; each tile below: whole tiles while more than 32 lines are left, then the last
DrawColumn2_NextTile:
  mov ax,word ptr gs:[si]
  add si,2
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]
  add bx,word ptr TileX                 ; the pass's pixel in the tile's top row
  mov cl,byte ptr LinesLeft
  cmp cl,20h                            ; 32 or fewer left: the last tile
  jbe short DrawColumn2_LastTile
  mov cl,20h                            ; a whole tile
  sub byte ptr LinesLeft,cl
  cmp di,3B10h
  jbe short DrawColumn2_MidPixel
DrawColumn2_MidWrap:
  cmp di,4590h
  jbe short DrawColumn2_MidWrapPixel
  sub di,3ABCh
DrawColumn2_MidPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn2_MidStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn2_MidStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn2_MidPixel
  jmp short DrawColumn2_MidDone
DrawColumn2_MidWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn2_MidWrapStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn2_MidWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn2_MidWrap
DrawColumn2_MidDone:
  jmp short DrawColumn2_NextTile
; the last tile: cl lines
DrawColumn2_LastTile:
  cmp di,3B10h
  jbe short DrawColumn2_LastPixel
DrawColumn2_LastWrap:
  cmp di,4590h
  jbe short DrawColumn2_LastWrapPixel
  sub di,3ABCh
DrawColumn2_LastPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn2_LastStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn2_LastStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn2_LastPixel
  jmp short DrawColumn2_PlaneDone
DrawColumn2_LastWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn2_LastWrapStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn2_LastWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn2_LastWrap
DrawColumn2_PlaneDone:
  inc word ptr TileX                    ; the next pass draws the next pixel of each group of four
  dec word ptr Plane
  jne near ptr DrawColumn2_PlaneLoop
  ret
DrawColumn2 endp

; 6:1168. The column that comes into view on the right, drawn by DrawColumn2. Scroll calls it before it
; adds 1 to ViewX (DrawOffset is already moved), so the column is the old ViewX + 51h, byte 50h of the
; view.
RightEdge2 proc far
  mov ax,word ptr ViewX
  add ax,51h                            ; the new column: the old ViewX + 51h
  mov bx,ax
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: its first pixel in the tile's row
  shr bx,3
  mov word ptr MapX,bx                  ; MapX: its map column
  mov ax,word ptr ViewY
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: the top tile's row in the map, times 2
  mov ax,word ptr ViewY
  and ax,1Fh
  shl ax,5
  mov word ptr TileY,ax                 ; TileY: the top line's row in that tile, times 32
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset
  add di,50h                            ; byte 50h of the view's top line
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short RightEdge2_Draw
  sub di,3ABCh
RightEdge2_Draw:
  call DrawColumn2
  retf
RightEdge2 endp

; 6:11B0. The column that comes into view on the left, drawn by DrawColumn2. Scroll has already taken 1
; from ViewX: the column is byte 0 of the view.
LeftEdge2 proc far
  mov ax,word ptr ViewX
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: the column's first pixel in the tile's row
  mov ax,word ptr ViewX
  shr ax,3
  mov word ptr MapX,ax                  ; MapX: its map column
  mov ax,word ptr ViewY
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: the top tile's row in the map, times 2
  mov ax,word ptr ViewY
  and ax,1Fh
  shl ax,5
  mov word ptr TileY,ax                 ; TileY: the top line's row in that tile, times 32
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset            ; byte 0 of the view's top line
  call DrawColumn2
  retf
LeftEdge2 endp

; 6:11E8. As DrawRow1, for variant 2: the tiles as they are. The flag is not read, so there are no Flag loops.
DrawRow2 proc near
  mov word ptr DrawStart,di             ; di: the row's left end in the first page
  mov dx,3C5h                           ; VGA sequencer data: the map mask (index 2 is taken as selected)
  mov word ptr Plane,4                  ; four passes, Plane 4 down to 1
DrawRow2_PlaneLoop:
  mov di,word ptr DrawStart             ; each pass starts at the left end
  mov bx,word ptr Plane
  mov al,byte ptr cs:PlaneMasks[bx]
  out dx,al                             ; the planes this pass writes
  lgs si,DrawMap
  mov ax,word ptr MapX
  shl ax,7
  add ax,word ptr MapY
  add si,ax                             ; gs:si: the left tile's word in the map
  mov byte ptr LinesLeft,51h            ; 81 bytes: LinesLeft counts bytes in the row drawers
  mov ax,word ptr gs:[si]               ; al: the tile's number, ah: its flags
  add si,80h                            ; si: the tile to the right, one map column on
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]                  ; fs:bx: the tile, 32 rows of 32 bytes
  add bx,word ptr TileX                 ; the view's first pixel in the row
  add bx,word ptr TileY                 ; the row, plus the pass's pixel
  mov cx,20h
  sub cx,word ptr TileX
  shr cx,2                              ; cl: the left tile's bytes in view, 1 to 8
  sub byte ptr LinesLeft,cl             ; LinesLeft: the bytes after it
  cmp di,4588h                          ; 8 bytes from here stay within 4590h: no wrap test
  jbe short DrawRow2_FirstPixel
DrawRow2_FirstWrap:
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short DrawRow2_FirstWrapPixel
  sub di,3ABCh                          ; and on in the loop without the test
DrawRow2_FirstPixel:
  mov al,byte ptr fs:[bx]               ; al: the pixel
  cmp al,0FFh                           ; 0FFh: transparent, left as it is
  je short DrawRow2_FirstStep
  mov byte ptr es:[di],al               ; the same in all three pages
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow2_FirstStep:
  add bx,4                              ; the same plane's pixel in the next group of four
  inc di                                ; the next byte of the line
  dec cl
  jne short DrawRow2_FirstPixel
  jmp short DrawRow2_NextTile
DrawRow2_FirstWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow2_FirstWrapStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow2_FirstWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow2_FirstWrap          ; the wrap test at every byte
; each tile to the right: whole tiles while more than 8 bytes are left, then the last
DrawRow2_NextTile:
  mov ax,word ptr gs:[si]
  add si,80h
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]
  add bx,word ptr TileY                 ; the row, plus the pass's pixel
  mov cl,byte ptr LinesLeft
  cmp cl,8                              ; 8 or fewer left: the last tile
  jle short DrawRow2_LastTile           ; signed (the columns use jbe): no difference for these counts
  mov cl,8                              ; a whole tile
  sub byte ptr LinesLeft,cl
  cmp di,4588h
  jbe short DrawRow2_MidPixel
DrawRow2_MidWrap:
  cmp di,4590h
  jbe short DrawRow2_MidWrapPixel
  sub di,3ABCh
DrawRow2_MidPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow2_MidStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow2_MidStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow2_MidPixel
  jmp short DrawRow2_MidDone
DrawRow2_MidWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow2_MidWrapStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow2_MidWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow2_MidWrap
DrawRow2_MidDone:
  jmp short DrawRow2_NextTile
; the last tile: cl bytes
DrawRow2_LastTile:
  cmp di,4588h
  jbe short DrawRow2_LastPixel
DrawRow2_LastWrap:
  cmp di,4590h
  jbe short DrawRow2_LastWrapPixel
  sub di,3ABCh
DrawRow2_LastPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow2_LastStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow2_LastStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow2_LastPixel
  jmp short DrawRow2_PlaneDone
DrawRow2_LastWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow2_LastWrapStep
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow2_LastWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow2_LastWrap
DrawRow2_PlaneDone:
  inc word ptr TileY                    ; the next pass draws the next pixel of each group of four
  dec word ptr Plane
  jne near ptr DrawRow2_PlaneLoop
  ret
DrawRow2 endp

; 6:135D. The line that comes into view at the top, drawn by DrawRow2. Scroll has already taken 1 from
; ViewY: the line is the view's first.
TopEdge2 proc far
  mov ax,word ptr ViewX
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: the row's first pixel in the tile's row
  mov ax,word ptr ViewX
  shr ax,3
  mov word ptr MapX,ax                  ; MapX: the left tile's map column
  mov ax,word ptr ViewY
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: the row's tile row in the map, times 2
  mov ax,word ptr ViewY
  and ax,1Fh
  shl ax,5
  mov word ptr TileY,ax                 ; TileY: the line's row in the tile, times 32
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset            ; the view's top line
  call DrawRow2
  retf
TopEdge2 endp

; 6:1395. The line that comes into view at the bottom, drawn by DrawRow2. Scroll has already added 1
; to ViewY: the line is the view's last, line 166 (0A6h).
BottomEdge2 proc far
  mov ax,word ptr ViewX
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: the row's first pixel in the tile's row
  mov ax,word ptr ViewX
  shr ax,3
  mov word ptr MapX,ax                  ; MapX: the left tile's map column
  mov ax,word ptr ViewY
  add ax,0A6h                           ; the view's line 166, its last
  mov bx,ax
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: its tile row in the map, times 2
  and bx,1Fh
  shl bx,5
  mov word ptr TileY,bx                 ; TileY: its row in the tile, times 32
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset
  add di,3678h                          ; 166 lines of 54h on
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short BottomEdge2_Draw
  sub di,3ABCh
BottomEdge2_Draw:
  call DrawRow2
  retf
BottomEdge2 endp

; 6:13DE. As DrawColumn1, for variant 3: in tiles not flagged, colour 7Fh is drawn in ch, the line's shade.
; Each pass starts ch at RowShade[ViewY] and steps it by one at every second level line, from 0FFh back to
; 9Ch: this follows RowShade only as LevelLoop fills it for these levels, (line / 2) mod 100 + 9Ch. In a
; flagged tile 7Fh is drawn as 1Fh, ch is not stepped, and after it ch is read again from RowShade at
; ShadeRow, the first line below the tile.
DrawColumn3 proc near
  mov word ptr DrawStart,di             ; di: the column's top in the first page
  mov dx,3C5h                           ; VGA sequencer data: the map mask (index 2 is taken as selected)
  mov word ptr Plane,4                  ; four passes, Plane 4 down to 1
DrawColumn3_PlaneLoop:
  mov bx,word ptr ViewY
  mov word ptr ShadeRow,bx              ; ShadeRow: where ch is read again after a flagged tile
  mov ch,byte ptr RowShade[bx]          ; ch: the shade of the column's top line
  mov di,word ptr DrawStart             ; each pass starts at the top
  mov bx,word ptr Plane
  mov al,byte ptr cs:PlaneMasks[bx]
  out dx,al                             ; the planes this pass writes
  lgs si,DrawMap
  mov ax,word ptr MapX
  shl ax,7
  add ax,word ptr MapY
  add si,ax                             ; gs:si: the top tile's word in the map (128 bytes a map column)
  mov byte ptr LinesLeft,0A7h           ; 167 lines
  mov ax,word ptr gs:[si]               ; al: the tile's number, ah: its flags
  add si,2                              ; si: the tile below
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]                  ; fs:bx: the tile, 32 rows of 32 bytes
  add bx,word ptr TileX                 ; the pass's pixel in the row
  add bx,word ptr TileY                 ; the row of the column's top line
  mov al,ch                             ; keep ch
  mov cx,400h
  sub cx,word ptr TileY
  shr cx,5                              ; cl: the top tile's lines in view, 1 to 32
  add word ptr ShadeRow,cx              ; ShadeRow: the first line below the top tile
  sub byte ptr LinesLeft,cl             ; LinesLeft: the lines below it
  mov ch,al
  test ah,80h                           ; flagged: 7Fh is drawn as 1Fh
  jne short DrawColumn3_FirstFlag
; ah: 55h, rotated left at every line; its carry, set at every second rotation, steps ch as the column
; goes from an odd level line to an even one, where RowShade steps too
  mov ax,word ptr ViewY
  and ax,1
  and ax,ax                             ; no effect: the and before has set the flags
  mov ah,55h
  je short DrawColumn3_FirstPhaseSet
  rol ah,1                              ; ViewY odd: AAh, so the first line's step carries
DrawColumn3_FirstPhaseSet:
  cmp di,3B10h                          ; 32 lines (0A80h) from here stay within 4590h: no wrap test
  jbe short DrawColumn3_FirstPixel
DrawColumn3_FirstWrap:
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short DrawColumn3_FirstWrapPixel
  sub di,3ABCh                          ; and on in the loop without the test
DrawColumn3_FirstPixel:
  mov al,byte ptr fs:[bx]               ; al: the pixel
  cmp al,0FFh                           ; 0FFh: transparent, left as it is
  je short DrawColumn3_FirstStep
  cmp al,7Fh                            ; 7Fh: drawn in the line's shade
  jne short DrawColumn3_FirstPut
  mov al,ch
DrawColumn3_FirstPut:
  mov byte ptr es:[di],al               ; the same in all three pages
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn3_FirstStep:
  add bx,20h                            ; the tile's next row
  add di,54h                            ; the next line, 84 bytes on
  rol ah,1
  adc ch,0                              ; every second line: the next shade
  jne short DrawColumn3_FirstCount
  mov ch,9Ch                            ; past 0FFh: back to 9Ch
DrawColumn3_FirstCount:
  dec cl
  jne short DrawColumn3_FirstPixel
  jmp short DrawColumn3_FirstDone
DrawColumn3_FirstWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn3_FirstWrapStep
  cmp al,7Fh
  jne short DrawColumn3_FirstWrapPut
  mov al,ch
DrawColumn3_FirstWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn3_FirstWrapStep:
  add bx,20h
  add di,54h
  rol ah,1
  adc ch,0
  jne short DrawColumn3_FirstWrapCount
  mov ch,9Ch
DrawColumn3_FirstWrapCount:
  dec cl
  jne short DrawColumn3_FirstWrap       ; the wrap test at every line
DrawColumn3_FirstDone:
  jmp short DrawColumn3_NextTile
; the top tile, flagged: the same loops with 7Fh drawn as 1Fh
DrawColumn3_FirstFlag:
  cmp di,3B10h
  jbe short DrawColumn3_FirstFlagPixel
DrawColumn3_FirstFlagWrap:
  cmp di,4590h
  jbe short DrawColumn3_FirstFlagWrapPixel
  sub di,3ABCh
DrawColumn3_FirstFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn3_FirstFlagStep
  cmp al,7Fh
  jne short DrawColumn3_FirstFlagPut
  mov al,1Fh
DrawColumn3_FirstFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn3_FirstFlagStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn3_FirstFlagPixel
  jmp short DrawColumn3_FirstFlagDone
DrawColumn3_FirstFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn3_FirstFlagWrapStep
  cmp al,7Fh
  jne short DrawColumn3_FirstFlagWrapPut
  mov al,1Fh
DrawColumn3_FirstFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn3_FirstFlagWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn3_FirstFlagWrap
; ch was not stepped in the flagged tile: read it again for the next tile
DrawColumn3_FirstFlagDone:
  mov bx,word ptr ShadeRow
  mov ch,byte ptr RowShade[bx]
; each tile below: whole tiles while more than 32 lines are left, then the last
DrawColumn3_NextTile:
  mov ax,word ptr gs:[si]
  add si,2
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]
  add bx,word ptr TileX                 ; the pass's pixel in the tile's top row
  mov cl,byte ptr LinesLeft
  cmp cl,20h                            ; 32 or fewer left: the last tile
  jbe near ptr DrawColumn3_LastTile
  add word ptr ShadeRow,20h             ; ShadeRow: the first line below this tile
  mov cl,20h                            ; a whole tile
  sub byte ptr LinesLeft,cl
  test ah,80h
  jne short DrawColumn3_MidFlag
  mov ah,55h                            ; a tile starts on an even level line
  cmp di,3B10h
  jbe short DrawColumn3_MidPixel
DrawColumn3_MidWrap:
  cmp di,4590h
  jbe short DrawColumn3_MidWrapPixel
  sub di,3ABCh
DrawColumn3_MidPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn3_MidStep
  cmp al,7Fh
  jne short DrawColumn3_MidPut
  mov al,ch
DrawColumn3_MidPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn3_MidStep:
  add bx,20h
  add di,54h
  rol ah,1
  adc ch,0
  jne short DrawColumn3_MidCount
  mov ch,9Ch
DrawColumn3_MidCount:
  dec cl
  jne short DrawColumn3_MidPixel
  jmp short DrawColumn3_MidDone
DrawColumn3_MidWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn3_MidWrapStep
  cmp al,7Fh
  jne short DrawColumn3_MidWrapPut
  mov al,ch
DrawColumn3_MidWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn3_MidWrapStep:
  add bx,20h
  add di,54h
  rol ah,1
  adc ch,0
  jne short DrawColumn3_MidWrapCount
  mov ch,9Ch
DrawColumn3_MidWrapCount:
  dec cl
  jne short DrawColumn3_MidWrap
DrawColumn3_MidDone:
  jmp near ptr DrawColumn3_NextTile
; a whole tile, flagged
DrawColumn3_MidFlag:
  cmp di,3B10h
  jbe short DrawColumn3_MidFlagPixel
DrawColumn3_MidFlagWrap:
  cmp di,4590h
  jbe short DrawColumn3_MidFlagWrapPixel
  sub di,3ABCh
DrawColumn3_MidFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn3_MidFlagStep
  cmp al,7Fh
  jne short DrawColumn3_MidFlagPut
  mov al,1Fh
DrawColumn3_MidFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn3_MidFlagStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn3_MidFlagPixel
  jmp short DrawColumn3_MidFlagDone
DrawColumn3_MidFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn3_MidFlagWrapStep
  cmp al,7Fh
  jne short DrawColumn3_MidFlagWrapPut
  mov al,1Fh
DrawColumn3_MidFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn3_MidFlagWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn3_MidFlagWrap
; ch read again, as after the top tile
DrawColumn3_MidFlagDone:
  mov bx,word ptr ShadeRow
  mov ch,byte ptr RowShade[bx]
  jmp near ptr DrawColumn3_NextTile
; the last tile: cl lines
DrawColumn3_LastTile:
  test ah,80h
  jne short DrawColumn3_LastFlag
  mov ah,55h                            ; a tile starts on an even level line
  cmp di,3B10h
  jbe short DrawColumn3_LastPixel
DrawColumn3_LastWrap:
  cmp di,4590h
  jbe short DrawColumn3_LastWrapPixel
  sub di,3ABCh
DrawColumn3_LastPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn3_LastStep
  cmp al,7Fh
  jne short DrawColumn3_LastPut
  mov al,ch
DrawColumn3_LastPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn3_LastStep:
  add bx,20h
  add di,54h
  rol ah,1
  adc ch,0
  jne short DrawColumn3_LastCount
  mov ch,9Ch
DrawColumn3_LastCount:
  dec cl
  jne short DrawColumn3_LastPixel
  jmp short DrawColumn3_LastDone
DrawColumn3_LastWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn3_LastWrapStep
  cmp al,7Fh
  jne short DrawColumn3_LastWrapPut
  mov al,ch
DrawColumn3_LastWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn3_LastWrapStep:
  add bx,20h
  add di,54h
  rol ah,1
  adc ch,0
  jne short DrawColumn3_LastWrapCount
  mov ch,9Ch
DrawColumn3_LastWrapCount:
  dec cl
  jne short DrawColumn3_LastWrap
DrawColumn3_LastDone:
  jmp short DrawColumn3_PlaneDone
; the last tile, flagged
DrawColumn3_LastFlag:
  cmp di,3B10h
  jbe short DrawColumn3_LastFlagPixel
DrawColumn3_LastFlagWrap:
  cmp di,4590h
  jbe short DrawColumn3_LastFlagWrapPixel
  sub di,3ABCh
DrawColumn3_LastFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn3_LastFlagStep
  cmp al,7Fh
  jne short DrawColumn3_LastFlagPut
  mov al,1Fh
DrawColumn3_LastFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn3_LastFlagStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn3_LastFlagPixel
  jmp short DrawColumn3_PlaneDone
DrawColumn3_LastFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawColumn3_LastFlagWrapStep
  cmp al,7Fh
  jne short DrawColumn3_LastFlagWrapPut
  mov al,1Fh
DrawColumn3_LastFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn3_LastFlagWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn3_LastFlagWrap
DrawColumn3_PlaneDone:
  inc word ptr TileX                    ; the next pass draws the next pixel of each group of four
  dec word ptr Plane
  jne near ptr DrawColumn3_PlaneLoop
  ret
DrawColumn3 endp

; 6:1719. The column that comes into view on the right, drawn by DrawColumn3. Scroll calls it before it
; adds 1 to ViewX (DrawOffset is already moved), so the column is the old ViewX + 51h, byte 50h of the
; view.
RightEdge3 proc far
  mov ax,word ptr ViewX
  add ax,51h                            ; the new column: the old ViewX + 51h
  mov bx,ax
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: its first pixel in the tile's row
  shr bx,3
  mov word ptr MapX,bx                  ; MapX: its map column
  mov ax,word ptr ViewY
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: the top tile's row in the map, times 2
  mov ax,word ptr ViewY
  and ax,1Fh
  shl ax,5
  mov word ptr TileY,ax                 ; TileY: the top line's row in that tile, times 32
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset
  add di,50h                            ; byte 50h of the view's top line
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short RightEdge3_Draw
  sub di,3ABCh
RightEdge3_Draw:
  call DrawColumn3
  retf
RightEdge3 endp

; 6:1761. The column that comes into view on the left, drawn by DrawColumn3. Scroll has already taken 1
; from ViewX: the column is byte 0 of the view.
LeftEdge3 proc far
  mov ax,word ptr ViewX
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: the column's first pixel in the tile's row
  mov ax,word ptr ViewX
  shr ax,3
  mov word ptr MapX,ax                  ; MapX: its map column
  mov ax,word ptr ViewY
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: the top tile's row in the map, times 2
  mov ax,word ptr ViewY
  and ax,1Fh
  shl ax,5
  mov word ptr TileY,ax                 ; TileY: the top line's row in that tile, times 32
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset            ; byte 0 of the view's top line
  call DrawColumn3
  retf
LeftEdge3 endp

; 6:1799. As DrawRow1, for variant 3: in tiles not flagged, colour 7Fh is drawn in ch, the line's shade, which the
; caller reads from RowShade. Flagged tiles have 7Fh drawn as 1Fh.
DrawRow3 proc near
  mov word ptr DrawStart,di             ; di: the row's left end in the first page
  mov dx,3C5h                           ; VGA sequencer data: the map mask (index 2 is taken as selected)
  mov word ptr Plane,4                  ; four passes, Plane 4 down to 1
DrawRow3_PlaneLoop:
  mov di,word ptr DrawStart             ; each pass starts at the left end
  mov bx,word ptr Plane
  mov al,byte ptr cs:PlaneMasks[bx]
  out dx,al                             ; the planes this pass writes
  lgs si,DrawMap
  mov ax,word ptr MapX
  shl ax,7
  add ax,word ptr MapY
  add si,ax                             ; gs:si: the left tile's word in the map
  mov byte ptr LinesLeft,51h            ; 81 bytes: LinesLeft counts bytes in the row drawers
  mov ax,word ptr gs:[si]               ; al: the tile's number, ah: its flags
  add si,80h                            ; si: the tile to the right, one map column on
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]                  ; fs:bx: the tile, 32 rows of 32 bytes
  add bx,word ptr TileX                 ; the view's first pixel in the row
  add bx,word ptr TileY                 ; the row, plus the pass's pixel
  mov al,ch                             ; keep ch, the row's shade
  mov cx,20h
  sub cx,word ptr TileX
  shr cx,2                              ; cl: the left tile's bytes in view, 1 to 8
  sub byte ptr LinesLeft,cl             ; LinesLeft: the bytes after it
  mov ch,al
  test ah,80h                           ; flagged: 7Fh is drawn as 1Fh
  jne short DrawRow3_FirstFlag
  cmp di,4588h                          ; 8 bytes from here stay within 4590h: no wrap test
  jbe short DrawRow3_FirstPixel
DrawRow3_FirstWrap:
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short DrawRow3_FirstWrapPixel
  sub di,3ABCh                          ; and on in the loop without the test
DrawRow3_FirstPixel:
  mov al,byte ptr fs:[bx]               ; al: the pixel
  cmp al,0FFh                           ; 0FFh: transparent, left as it is
  je short DrawRow3_FirstStep
  cmp al,7Fh                            ; 7Fh: drawn in the row's shade
  jne short DrawRow3_FirstPut
  mov al,ch
DrawRow3_FirstPut:
  mov byte ptr es:[di],al               ; the same in all three pages
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow3_FirstStep:
  add bx,4                              ; the same plane's pixel in the next group of four
  inc di                                ; the next byte of the line
  dec cl
  jne short DrawRow3_FirstPixel
  jmp short DrawRow3_FirstDone
DrawRow3_FirstWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow3_FirstWrapStep
  cmp al,7Fh
  jne short DrawRow3_FirstWrapPut
  mov al,ch
DrawRow3_FirstWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow3_FirstWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow3_FirstWrap          ; the wrap test at every byte
DrawRow3_FirstDone:
  jmp short DrawRow3_NextTile
; the left tile, flagged: the same loops with 7Fh drawn as 1Fh
DrawRow3_FirstFlag:
  cmp di,4588h
  jbe short DrawRow3_FirstFlagPixel
DrawRow3_FirstFlagWrap:
  cmp di,4590h
  jbe short DrawRow3_FirstFlagWrapPixel
  sub di,3ABCh
DrawRow3_FirstFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow3_FirstFlagStep
  cmp al,7Fh
  jne short DrawRow3_FirstFlagPut
  mov al,1Fh
DrawRow3_FirstFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow3_FirstFlagStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow3_FirstFlagPixel
  jmp short DrawRow3_NextTile
DrawRow3_FirstFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow3_FirstFlagWrapStep
  cmp al,7Fh
  jne short DrawRow3_FirstFlagWrapPut
  mov al,1Fh
DrawRow3_FirstFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow3_FirstFlagWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow3_FirstFlagWrap
; each tile to the right: whole tiles while more than 8 bytes are left, then the last
DrawRow3_NextTile:
  mov ax,word ptr gs:[si]
  add si,80h
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]
  add bx,word ptr TileY                 ; the row, plus the pass's pixel
  mov cl,byte ptr LinesLeft
  cmp cl,8                              ; 8 or fewer left: the last tile
  jle near ptr DrawRow3_LastTile        ; signed (the columns use jbe): no difference for these counts
  mov cl,8                              ; a whole tile
  sub byte ptr LinesLeft,cl
  test ah,80h
  jne short DrawRow3_MidFlag
  cmp di,4588h
  jbe short DrawRow3_MidPixel
DrawRow3_MidWrap:
  cmp di,4590h
  jbe short DrawRow3_MidWrapPixel
  sub di,3ABCh
DrawRow3_MidPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow3_MidStep
  cmp al,7Fh
  jne short DrawRow3_MidPut
  mov al,ch
DrawRow3_MidPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow3_MidStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow3_MidPixel
  jmp short DrawRow3_MidDone
DrawRow3_MidWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow3_MidWrapStep
  cmp al,7Fh
  jne short DrawRow3_MidWrapPut
  mov al,ch
DrawRow3_MidWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow3_MidWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow3_MidWrap
DrawRow3_MidDone:
  jmp near ptr DrawRow3_NextTile
; a whole tile, flagged
DrawRow3_MidFlag:
  cmp di,4588h
  jbe short DrawRow3_MidFlagPixel
DrawRow3_MidFlagWrap:
  cmp di,4590h
  jbe short DrawRow3_MidFlagWrapPixel
  sub di,3ABCh
DrawRow3_MidFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow3_MidFlagStep
  cmp al,7Fh
  jne short DrawRow3_MidFlagPut
  mov al,1Fh
DrawRow3_MidFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow3_MidFlagStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow3_MidFlagPixel
  jmp short DrawRow3_MidFlagDone
DrawRow3_MidFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow3_MidFlagWrapStep
  cmp al,7Fh
  jne short DrawRow3_MidFlagWrapPut
  mov al,1Fh
DrawRow3_MidFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow3_MidFlagWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow3_MidFlagWrap
DrawRow3_MidFlagDone:
  jmp near ptr DrawRow3_NextTile
; the last tile: cl bytes
DrawRow3_LastTile:
  test ah,80h
  jne short DrawRow3_LastFlag
  cmp di,4588h
  jbe short DrawRow3_LastPixel
DrawRow3_LastWrap:
  cmp di,4590h
  jbe short DrawRow3_LastWrapPixel
  sub di,3ABCh
DrawRow3_LastPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow3_LastStep
  cmp al,7Fh
  jne short DrawRow3_LastPut
  mov al,ch
DrawRow3_LastPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow3_LastStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow3_LastPixel
  jmp short DrawRow3_LastDone
DrawRow3_LastWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow3_LastWrapStep
  cmp al,7Fh
  jne short DrawRow3_LastWrapPut
  mov al,ch
DrawRow3_LastWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow3_LastWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow3_LastWrap
DrawRow3_LastDone:
  jmp short DrawRow3_PlaneDone
; the last tile, flagged
DrawRow3_LastFlag:
  cmp di,4588h
  jbe short DrawRow3_LastFlagPixel
DrawRow3_LastFlagWrap:
  cmp di,4590h
  jbe short DrawRow3_LastFlagWrapPixel
  sub di,3ABCh
DrawRow3_LastFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow3_LastFlagStep
  cmp al,7Fh
  jne short DrawRow3_LastFlagPut
  mov al,1Fh
DrawRow3_LastFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow3_LastFlagStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow3_LastFlagPixel
  jmp short DrawRow3_PlaneDone
DrawRow3_LastFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow3_LastFlagWrapStep
  cmp al,7Fh
  jne short DrawRow3_LastFlagWrapPut
  mov al,1Fh
DrawRow3_LastFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow3_LastFlagWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow3_LastFlagWrap
DrawRow3_PlaneDone:
  inc word ptr TileY                    ; the next pass draws the next pixel of each group of four
  dec word ptr Plane
  jne near ptr DrawRow3_PlaneLoop
  ret
DrawRow3 endp

; 6:1A51. The line that comes into view at the top, drawn by DrawRow3. Scroll has already taken 1 from
; ViewY: the line is the view's first.
; Also loads ch with the line's shade for DrawRow3.
TopEdge3 proc far
  mov ax,word ptr ViewX
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: the row's first pixel in the tile's row
  mov ax,word ptr ViewX
  shr ax,3
  mov word ptr MapX,ax                  ; MapX: the left tile's map column
  mov ax,word ptr ViewY
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: the row's tile row in the map, times 2
  mov ax,word ptr ViewY
  and ax,1Fh
  shl ax,5
  mov word ptr TileY,ax                 ; TileY: the line's row in the tile, times 32
  mov bx,word ptr ViewY
  mov ch,byte ptr RowShade[bx]          ; ch: the line's shade
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset            ; the view's top line
  call DrawRow3
  retf
TopEdge3 endp

; 6:1A91. The line that comes into view at the bottom, drawn by DrawRow3. Scroll has already added 1
; to ViewY: the line is the view's last, line 166 (0A6h).
; Also loads ch with the line's shade for DrawRow3.
BottomEdge3 proc far
  mov ax,word ptr ViewX
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: the row's first pixel in the tile's row
  mov ax,word ptr ViewX
  shr ax,3
  mov word ptr MapX,ax                  ; MapX: the left tile's map column
  mov ax,word ptr ViewY
  add ax,0A6h                           ; the view's line 166, its last
  mov bx,ax
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: its tile row in the map, times 2
  and bx,1Fh
  shl bx,5
  mov word ptr TileY,bx                 ; TileY: its row in the tile, times 32
  mov bx,word ptr ViewY
  add bx,0A6h
  mov ch,byte ptr RowShade[bx]          ; ch: the line's shade
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset
  add di,3678h                          ; 166 lines of 54h on
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short BottomEdge3_Draw
  sub di,3ABCh
BottomEdge3_Draw:
  call DrawRow3
  retf
BottomEdge3 endp

; 6:1AE6. As DrawColumn1, for variant 4: from the line at WaterLevel down, colours are moved up by 80h (as in
; DrawViewLow). Each pass starts RowsToWater at WaterRow, which the caller sets to WaterLevel - ViewY, and
; takes one from it at every line before the test; it is negative from the water line on. Flagged tiles
; also have 7Fh drawn as 1Fh.
DrawColumn4 proc near
  mov word ptr DrawStart,di             ; di: the column's top in the first page
  mov dx,3C5h                           ; VGA sequencer data: the map mask (index 2 is taken as selected)
  mov word ptr Plane,4                  ; four passes, Plane 4 down to 1
DrawColumn4_PlaneLoop:
  mov bx,word ptr WaterRow
  mov word ptr RowsToWater,bx           ; RowsToWater: lines to the water line, counted down
  mov di,word ptr DrawStart             ; each pass starts at the top
  mov bx,word ptr Plane
  mov al,byte ptr cs:PlaneMasks[bx]
  out dx,al                             ; the planes this pass writes
  lgs si,DrawMap
  mov ax,word ptr MapX
  shl ax,7
  add ax,word ptr MapY
  add si,ax                             ; gs:si: the top tile's word in the map (128 bytes a map column)
  mov byte ptr LinesLeft,0A7h           ; 167 lines
  mov ax,word ptr gs:[si]               ; al: the tile's number, ah: its flags
  add si,2                              ; si: the tile below
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]                  ; fs:bx: the tile, 32 rows of 32 bytes
  add bx,word ptr TileX                 ; the pass's pixel in the row
  add bx,word ptr TileY                 ; the row of the column's top line
  mov cx,400h
  sub cx,word ptr TileY
  shr cx,5                              ; cl: the top tile's lines in view, 1 to 32
  sub byte ptr LinesLeft,cl             ; LinesLeft: the lines below it
  test ah,80h                           ; flagged: 7Fh is drawn as 1Fh
  jne short DrawColumn4_FirstFlag
  cmp di,3B10h                          ; 32 lines (0A80h) from here stay within 4590h: no wrap test
  jbe short DrawColumn4_FirstPixel
DrawColumn4_FirstWrap:
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short DrawColumn4_FirstWrapPixel
  sub di,3ABCh                          ; and on in the loop without the test
DrawColumn4_FirstPixel:
  mov al,byte ptr fs:[bx]               ; al: the pixel
  dec word ptr RowsToWater              ; every line counts, drawn or not
  cmp al,0FFh                           ; 0FFh: transparent, left as it is
  je short DrawColumn4_FirstStep
  cmp word ptr RowsToWater,0            ; negative: at or below the water line
  jns short DrawColumn4_FirstPut
  add al,80h                            ; the colours under water
DrawColumn4_FirstPut:
  mov byte ptr es:[di],al               ; the same in all three pages
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn4_FirstStep:
  add bx,20h                            ; the tile's next row
  add di,54h                            ; the next line, 84 bytes on
  dec cl
  jne short DrawColumn4_FirstPixel
  jmp short DrawColumn4_FirstDone
DrawColumn4_FirstWrapPixel:
  mov al,byte ptr fs:[bx]
  dec word ptr RowsToWater
  cmp al,0FFh
  je short DrawColumn4_FirstWrapStep
  cmp word ptr RowsToWater,0
  jns short DrawColumn4_FirstWrapPut
  add al,80h
DrawColumn4_FirstWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn4_FirstWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn4_FirstWrap       ; the wrap test at every line
DrawColumn4_FirstDone:
  jmp short DrawColumn4_NextTile
; the top tile, flagged: the same loops with 7Fh drawn as 1Fh and the water test
DrawColumn4_FirstFlag:
  cmp di,3B10h
  jbe short DrawColumn4_FirstFlagPixel
DrawColumn4_FirstFlagWrap:
  cmp di,4590h
  jbe short DrawColumn4_FirstFlagWrapPixel
  sub di,3ABCh
DrawColumn4_FirstFlagPixel:
  mov al,byte ptr fs:[bx]
  dec word ptr RowsToWater
  cmp al,0FFh
  je short DrawColumn4_FirstFlagStep
  cmp al,7Fh
  jne short DrawColumn4_FirstFlagWater
  mov al,1Fh
DrawColumn4_FirstFlagWater:
  cmp word ptr RowsToWater,0
  jns short DrawColumn4_FirstFlagPut
  add al,80h
DrawColumn4_FirstFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn4_FirstFlagStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn4_FirstFlagPixel
  jmp short DrawColumn4_NextTile
DrawColumn4_FirstFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  dec word ptr RowsToWater
  cmp al,0FFh
  je short DrawColumn4_FirstFlagWrapStep
  cmp al,7Fh
  jne short DrawColumn4_FirstFlagWrapWater
  mov al,1Fh
DrawColumn4_FirstFlagWrapWater:
  cmp word ptr RowsToWater,0
  jns short DrawColumn4_FirstFlagWrapPut
  add al,80h
DrawColumn4_FirstFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn4_FirstFlagWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn4_FirstFlagWrap
; each tile below: whole tiles while more than 32 lines are left, then the last
DrawColumn4_NextTile:
  mov ax,word ptr gs:[si]
  add si,2
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]
  add bx,word ptr TileX                 ; the pass's pixel in the tile's top row
  mov cl,byte ptr LinesLeft
  cmp cl,20h                            ; 32 or fewer left: the last tile
  jbe near ptr DrawColumn4_LastTile
  mov cl,20h                            ; a whole tile
  sub byte ptr LinesLeft,cl
  test ah,80h
  jne short DrawColumn4_MidFlag
  cmp di,3B10h
  jbe short DrawColumn4_MidPixel
DrawColumn4_MidWrap:
  cmp di,4590h
  jbe short DrawColumn4_MidWrapPixel
  sub di,3ABCh
DrawColumn4_MidPixel:
  mov al,byte ptr fs:[bx]
  dec word ptr RowsToWater
  cmp al,0FFh
  je short DrawColumn4_MidStep
  cmp word ptr RowsToWater,0
  jns short DrawColumn4_MidPut
  add al,80h
DrawColumn4_MidPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn4_MidStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn4_MidPixel
  jmp short DrawColumn4_MidDone
DrawColumn4_MidWrapPixel:
  mov al,byte ptr fs:[bx]
  dec word ptr RowsToWater
  cmp al,0FFh
  je short DrawColumn4_MidWrapStep
  cmp word ptr RowsToWater,0
  jns short DrawColumn4_MidWrapPut
  add al,80h
DrawColumn4_MidWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn4_MidWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn4_MidWrap
DrawColumn4_MidDone:
  jmp near ptr DrawColumn4_NextTile
; a whole tile, flagged
DrawColumn4_MidFlag:
  cmp di,3B10h
  jbe short DrawColumn4_MidFlagPixel
DrawColumn4_MidFlagWrap:
  cmp di,4590h
  jbe short DrawColumn4_MidFlagWrapPixel
  sub di,3ABCh
DrawColumn4_MidFlagPixel:
  mov al,byte ptr fs:[bx]
  dec word ptr RowsToWater
  cmp al,0FFh
  je short DrawColumn4_MidFlagStep
  cmp al,7Fh
  jne short DrawColumn4_MidFlagWater
  mov al,1Fh
DrawColumn4_MidFlagWater:
  cmp word ptr RowsToWater,0
  jns short DrawColumn4_MidFlagPut
  add al,80h
DrawColumn4_MidFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn4_MidFlagStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn4_MidFlagPixel
  jmp short DrawColumn4_MidFlagDone
DrawColumn4_MidFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  dec word ptr RowsToWater
  cmp al,0FFh
  je short DrawColumn4_MidFlagWrapStep
  cmp al,7Fh
  jne short DrawColumn4_MidFlagWrapWater
  mov al,1Fh
DrawColumn4_MidFlagWrapWater:
  cmp word ptr RowsToWater,0
  jns short DrawColumn4_MidFlagWrapPut
  add al,80h
DrawColumn4_MidFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn4_MidFlagWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn4_MidFlagWrap
DrawColumn4_MidFlagDone:
  jmp near ptr DrawColumn4_NextTile
; the last tile: cl lines
DrawColumn4_LastTile:
  test ah,80h
  jne short DrawColumn4_LastFlag
  cmp di,3B10h
  jbe short DrawColumn4_LastPixel
DrawColumn4_LastWrap:
  cmp di,4590h
  jbe short DrawColumn4_LastWrapPixel
  sub di,3ABCh
DrawColumn4_LastPixel:
  mov al,byte ptr fs:[bx]
  dec word ptr RowsToWater
  cmp al,0FFh
  je short DrawColumn4_LastStep
  cmp word ptr RowsToWater,0
  jns short DrawColumn4_LastPut
  add al,80h
DrawColumn4_LastPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn4_LastStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn4_LastPixel
  jmp short DrawColumn4_LastDone
DrawColumn4_LastWrapPixel:
  mov al,byte ptr fs:[bx]
  dec word ptr RowsToWater
  cmp al,0FFh
  je short DrawColumn4_LastWrapStep
  cmp word ptr RowsToWater,0
  jns short DrawColumn4_LastWrapPut
  add al,80h
DrawColumn4_LastWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn4_LastWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn4_LastWrap
DrawColumn4_LastDone:
  jmp short DrawColumn4_PlaneDone
; the last tile, flagged
DrawColumn4_LastFlag:
  cmp di,3B10h
  jbe short DrawColumn4_LastFlagPixel
DrawColumn4_LastFlagWrap:
  cmp di,4590h
  jbe short DrawColumn4_LastFlagWrapPixel
  sub di,3ABCh
DrawColumn4_LastFlagPixel:
  mov al,byte ptr fs:[bx]
  dec word ptr RowsToWater
  cmp al,0FFh
  je short DrawColumn4_LastFlagStep
  cmp al,7Fh
  jne short DrawColumn4_LastFlagWater
  mov al,1Fh
DrawColumn4_LastFlagWater:
  cmp word ptr RowsToWater,0
  jns short DrawColumn4_LastFlagPut
  add al,80h
DrawColumn4_LastFlagPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn4_LastFlagStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn4_LastFlagPixel
  jmp short DrawColumn4_PlaneDone
DrawColumn4_LastFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  dec word ptr RowsToWater
  cmp al,0FFh
  je short DrawColumn4_LastFlagWrapStep
  cmp al,7Fh
  jne short DrawColumn4_LastFlagWrapWater
  mov al,1Fh
DrawColumn4_LastFlagWrapWater:
  cmp word ptr RowsToWater,0
  jns short DrawColumn4_LastFlagWrapPut
  add al,80h
DrawColumn4_LastFlagWrapPut:
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawColumn4_LastFlagWrapStep:
  add bx,20h
  add di,54h
  dec cl
  jne short DrawColumn4_LastFlagWrap
DrawColumn4_PlaneDone:
  inc word ptr TileX                    ; the next pass draws the next pixel of each group of four
  dec word ptr Plane
  jne near ptr DrawColumn4_PlaneLoop
  ret
DrawColumn4 endp

; 6:1E30. The column that comes into view on the right, drawn by DrawColumn4. Scroll calls it before it
; adds 1 to ViewX (DrawOffset is already moved), so the column is the old ViewX + 51h, byte 50h of the
; view. Also sets WaterRow.
RightEdge4 proc far
  mov ax,word ptr ViewX
  add ax,51h                            ; the new column: the old ViewX + 51h
  mov bx,ax
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: its first pixel in the tile's row
  shr bx,3
  mov word ptr MapX,bx                  ; MapX: its map column
  mov ax,word ptr ViewY
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: the top tile's row in the map, times 2
  mov ax,word ptr ViewY
  and ax,1Fh
  shl ax,5
  mov word ptr TileY,ax                 ; TileY: the top line's row in that tile, times 32
  mov ax,word ptr WaterLevel
  sub ax,word ptr ViewY
  mov word ptr WaterRow,ax              ; WaterRow: the water line's row in the view
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset
  add di,50h                            ; byte 50h of the view's top line
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short RightEdge4_Draw
  sub di,3ABCh
RightEdge4_Draw:
  call DrawColumn4
  retf
RightEdge4 endp

; 6:1E82. The column that comes into view on the left, drawn by DrawColumn4. Scroll has already taken 1
; from ViewX: the column is byte 0 of the view. Also sets WaterRow.
LeftEdge4 proc far
  mov ax,word ptr ViewX
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: the column's first pixel in the tile's row
  mov ax,word ptr ViewX
  shr ax,3
  mov word ptr MapX,ax                  ; MapX: its map column
  mov ax,word ptr ViewY
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: the top tile's row in the map, times 2
  mov ax,word ptr ViewY
  and ax,1Fh
  shl ax,5
  mov word ptr TileY,ax                 ; TileY: the top line's row in that tile, times 32
  mov ax,word ptr WaterLevel
  sub ax,word ptr ViewY
  mov word ptr WaterRow,ax              ; WaterRow: the water line's row in the view
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset            ; byte 0 of the view's top line
  call DrawColumn4
  retf
LeftEdge4 endp

; 6:1EC4. As DrawRow1, for variant 4: every colour drawn is or-ed with the high byte of RowsToWater, which the
; caller sets to 80h when the line is below WaterLevel, else 0. Flagged tiles also have 7Fh drawn as 1Fh.
DrawRow4 proc near
  mov word ptr DrawStart,di             ; di: the row's left end in the first page
  mov dx,3C5h                           ; VGA sequencer data: the map mask (index 2 is taken as selected)
  mov word ptr Plane,4                  ; four passes, Plane 4 down to 1
DrawRow4_PlaneLoop:
  mov di,word ptr DrawStart             ; each pass starts at the left end
  mov bx,word ptr Plane
  mov al,byte ptr cs:PlaneMasks[bx]
  out dx,al                             ; the planes this pass writes
  lgs si,DrawMap
  mov ax,word ptr MapX
  shl ax,7
  add ax,word ptr MapY
  add si,ax                             ; gs:si: the left tile's word in the map
  mov byte ptr LinesLeft,51h            ; 81 bytes: LinesLeft counts bytes in the row drawers
  mov ax,word ptr gs:[si]               ; al: the tile's number, ah: its flags
  add si,80h                            ; si: the tile to the right, one map column on
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]                  ; fs:bx: the tile, 32 rows of 32 bytes
  add bx,word ptr TileX                 ; the view's first pixel in the row
  add bx,word ptr TileY                 ; the row, plus the pass's pixel
  mov cx,20h
  sub cx,word ptr TileX
  shr cx,2                              ; cl: the left tile's bytes in view, 1 to 8
  sub byte ptr LinesLeft,cl             ; LinesLeft: the bytes after it
  test ah,80h                           ; flagged: 7Fh is drawn as 1Fh
  jne short DrawRow4_FirstFlag
  cmp di,4588h                          ; 8 bytes from here stay within 4590h: no wrap test
  jbe short DrawRow4_FirstPixel
DrawRow4_FirstWrap:
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short DrawRow4_FirstWrapPixel
  sub di,3ABCh                          ; and on in the loop without the test
DrawRow4_FirstPixel:
  mov al,byte ptr fs:[bx]               ; al: the pixel
  cmp al,0FFh                           ; 0FFh: transparent, left as it is
  je short DrawRow4_FirstStep
  or al,byte ptr RowsToWater+1          ; 80h below the water line, else 0
  mov byte ptr es:[di],al               ; the same in all three pages
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow4_FirstStep:
  add bx,4                              ; the same plane's pixel in the next group of four
  inc di                                ; the next byte of the line
  dec cl
  jne short DrawRow4_FirstPixel
  jmp short DrawRow4_FirstDone
DrawRow4_FirstWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow4_FirstWrapStep
  or al,byte ptr RowsToWater+1
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow4_FirstWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow4_FirstWrap          ; the wrap test at every byte
DrawRow4_FirstDone:
  jmp short DrawRow4_NextTile
; the left tile, flagged: the same loops with 7Fh drawn as 1Fh
DrawRow4_FirstFlag:
  cmp di,4588h
  jbe short DrawRow4_FirstFlagPixel
DrawRow4_FirstFlagWrap:
  cmp di,4590h
  jbe short DrawRow4_FirstFlagWrapPixel
  sub di,3ABCh
DrawRow4_FirstFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow4_FirstFlagStep
  cmp al,7Fh
  jne short DrawRow4_FirstFlagPut
  mov al,1Fh
DrawRow4_FirstFlagPut:
  or al,byte ptr RowsToWater+1
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow4_FirstFlagStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow4_FirstFlagPixel
  jmp short DrawRow4_NextTile
DrawRow4_FirstFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow4_FirstFlagWrapStep
  cmp al,7Fh
  jne short DrawRow4_FirstFlagWrapPut
  mov al,1Fh
DrawRow4_FirstFlagWrapPut:
  or al,byte ptr RowsToWater+1
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow4_FirstFlagWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow4_FirstFlagWrap
; each tile to the right: whole tiles while more than 8 bytes are left, then the last
DrawRow4_NextTile:
  mov ax,word ptr gs:[si]
  add si,80h
  xor bh,bh
  mov bl,al
  shl bx,2
  add bx,offset TilePtrs
  mov fs,word ptr [bx+2]
  mov bx,word ptr [bx]
  add bx,word ptr TileY                 ; the row, plus the pass's pixel
  mov cl,byte ptr LinesLeft
  cmp cl,8                              ; 8 or fewer left: the last tile
  jle near ptr DrawRow4_LastTile        ; signed (the columns use jbe): no difference for these counts
  mov cl,8                              ; a whole tile
  sub byte ptr LinesLeft,cl
  test ah,80h
  jne short DrawRow4_MidFlag
  cmp di,4588h
  jbe short DrawRow4_MidPixel
DrawRow4_MidWrap:
  cmp di,4590h
  jbe short DrawRow4_MidWrapPixel
  sub di,3ABCh
DrawRow4_MidPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow4_MidStep
  or al,byte ptr RowsToWater+1
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow4_MidStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow4_MidPixel
  jmp short DrawRow4_MidDone
DrawRow4_MidWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow4_MidWrapStep
  or al,byte ptr RowsToWater+1
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow4_MidWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow4_MidWrap
DrawRow4_MidDone:
  jmp near ptr DrawRow4_NextTile
; a whole tile, flagged
DrawRow4_MidFlag:
  cmp di,4588h
  jbe short DrawRow4_MidFlagPixel
DrawRow4_MidFlagWrap:
  cmp di,4590h
  jbe short DrawRow4_MidFlagWrapPixel
  sub di,3ABCh
DrawRow4_MidFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow4_MidFlagStep
  cmp al,7Fh
  jne short DrawRow4_MidFlagPut
  mov al,1Fh
DrawRow4_MidFlagPut:
  or al,byte ptr RowsToWater+1
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow4_MidFlagStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow4_MidFlagPixel
  jmp short DrawRow4_MidFlagDone
DrawRow4_MidFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow4_MidFlagWrapStep
  cmp al,7Fh
  jne short DrawRow4_MidFlagWrapPut
  mov al,1Fh
DrawRow4_MidFlagWrapPut:
  or al,byte ptr RowsToWater+1
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow4_MidFlagWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow4_MidFlagWrap
DrawRow4_MidFlagDone:
  jmp near ptr DrawRow4_NextTile
; the last tile: cl bytes
DrawRow4_LastTile:
  test ah,80h
  jne short DrawRow4_LastFlag
  cmp di,4588h
  jbe short DrawRow4_LastPixel
DrawRow4_LastWrap:
  cmp di,4590h
  jbe short DrawRow4_LastWrapPixel
  sub di,3ABCh
DrawRow4_LastPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow4_LastStep
  or al,byte ptr RowsToWater+1
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow4_LastStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow4_LastPixel
  jmp short DrawRow4_LastDone
DrawRow4_LastWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow4_LastWrapStep
  or al,byte ptr RowsToWater+1
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow4_LastWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow4_LastWrap
DrawRow4_LastDone:
  jmp short DrawRow4_PlaneDone
; the last tile, flagged
DrawRow4_LastFlag:
  cmp di,4588h
  jbe short DrawRow4_LastFlagPixel
DrawRow4_LastFlagWrap:
  cmp di,4590h
  jbe short DrawRow4_LastFlagWrapPixel
  sub di,3ABCh
DrawRow4_LastFlagPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow4_LastFlagStep
  cmp al,7Fh
  jne short DrawRow4_LastFlagPut
  mov al,1Fh
DrawRow4_LastFlagPut:
  or al,byte ptr RowsToWater+1
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow4_LastFlagStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow4_LastFlagPixel
  jmp short DrawRow4_PlaneDone
DrawRow4_LastFlagWrapPixel:
  mov al,byte ptr fs:[bx]
  cmp al,0FFh
  je short DrawRow4_LastFlagWrapStep
  cmp al,7Fh
  jne short DrawRow4_LastFlagWrapPut
  mov al,1Fh
DrawRow4_LastFlagWrapPut:
  or al,byte ptr RowsToWater+1
  mov byte ptr es:[di],al
  mov byte ptr es:[di+3ABCh],al
  mov byte ptr es:[di+7578h],al
DrawRow4_LastFlagWrapStep:
  add bx,4
  inc di
  dec cl
  jne short DrawRow4_LastFlagWrap
DrawRow4_PlaneDone:
  inc word ptr TileY                    ; the next pass draws the next pixel of each group of four
  dec word ptr Plane
  jne near ptr DrawRow4_PlaneLoop
  ret
DrawRow4 endp

; 6:2184. The line that comes into view at the top, drawn by DrawRow4. Scroll has already taken 1 from
; ViewY: the line is the view's first.
; Also sets RowsToWater for DrawRow4 from WaterLevel - the line. The line at WaterLevel itself counts
; as above the water here, where DrawColumn4 and DrawViewLow count it as under; and DrawRow4 uses or
; where they add, the same for colours below 80h.
TopEdge4 proc far
  mov ax,word ptr ViewX
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: the row's first pixel in the tile's row
  mov ax,word ptr ViewX
  shr ax,3
  mov word ptr MapX,ax                  ; MapX: the left tile's map column
  mov ax,word ptr ViewY
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: the row's tile row in the map, times 2
  mov ax,word ptr ViewY
  and ax,1Fh
  shl ax,5
  mov word ptr TileY,ax                 ; TileY: the line's row in the tile, times 32
  mov ax,word ptr WaterLevel
  sub ax,word ptr ViewY
  and ax,80FFh                          ; only the sign byte is read: 80h below the water line
  mov word ptr RowsToWater,ax
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset            ; the view's top line
  call DrawRow4
  retf
TopEdge4 endp

; 6:21C9. The line that comes into view at the bottom, drawn by DrawRow4. Scroll has already added 1
; to ViewY: the line is the view's last, line 166 (0A6h).
; Also sets RowsToWater for DrawRow4, as TopEdge4 does.
BottomEdge4 proc far
  mov ax,word ptr ViewX
  and ax,7
  shl ax,2
  mov word ptr TileX,ax                 ; TileX: the row's first pixel in the tile's row
  mov ax,word ptr ViewX
  shr ax,3
  mov word ptr MapX,ax                  ; MapX: the left tile's map column
  mov ax,word ptr ViewY
  add ax,0A6h                           ; the view's line 166, its last
  mov bx,ax
  shr ax,5
  shl ax,1
  mov word ptr MapY,ax                  ; MapY: its tile row in the map, times 2
  and bx,1Fh
  shl bx,5
  mov word ptr TileY,bx                 ; TileY: its row in the tile, times 32
  mov ax,word ptr WaterLevel
  sub ax,0A6h
  sub ax,word ptr ViewY
  and ax,80FFh                          ; only the sign byte is read: 80h below the water line
  mov word ptr RowsToWater,ax
  mov es,word ptr SegA000
  mov di,word ptr DrawOffset
  add di,3678h                          ; 166 lines of 54h on
  cmp di,4590h                          ; past 4590h: back by 3ABCh, one page
  jbe short BottomEdge4_Draw
  sub di,3ABCh
BottomEdge4_Draw:
  call DrawRow4
  retf
BottomEdge4 endp

CODE ends
end
