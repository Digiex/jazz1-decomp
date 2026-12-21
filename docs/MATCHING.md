# How the match is checked

## The whole file

`tools/build.py` runs Turbo Assembler on the `.ASM` files and Borland Pascal's command-line compiler on
`JAZZ.PAS` inside DOSBox, then compares `build/JAZZ.EXE` with the original: by SHA-256 when you have no copy of
the game, byte for byte when you pass `--exe`. Equal files are the proof; nothing else below is needed for it.

Between the compiler and the comparison there is one step, `name_loaders` in `tools/build.py`. The file begins
with the DOS header and Borland's start-up stub, 0xE3E bytes that the compiler copies in unchanged (the
program's own header and tables follow, up to 0x1000); at file offset 0xBA4 the stub holds the names of the two
loaders it starts, `rtm.exe` and `dpmi16bi.ovl`, in 21 bytes. The game's file has `rtm.000` and `dpmi.000`
there, because the game ships Borland's two loader files under those names (they are Borland Pascal 7.01's
`RTM.EXE` and `DPMI16BI.OVL` byte for byte). The same text sits inside `BPC.EXE` itself, so the game's makers
must have changed either their finished file or their compiler; which one cannot be told from the file. This
build changes the finished file: 11 of the 21 bytes differ. The build keeps the compiler's own output beside the
result, as `build/JAZZ.BPC`, with its checksum in `SHA256SUMS`: compare the two files and they differ in those
11 bytes and nowhere else.

The build has no dates or paths in it: the same sources and compiler files give the same 239,872 bytes on any
machine.

## Routine by routine

The whole-file test says only yes or no. While the sources were being written, and for anyone changing them,
`tools/build.py --exe JAZZ.EXE` also compares each routine on its own, so that one wrong routine does not hide
the others. It takes the built `JAZZ.EXE` apart with the linker's map (`build/JAZZ.MAP`), and for each routine:

- **Finds it.** Routines are the map's public names plus the private ones (targets of near calls and far
  references inside a unit, named from the sources in the order the compiler emits them; Borland's own are
  listed by address). A routine's code ends at its first return after every branch has landed; what follows, up
  to the next routine, is the string constants Pascal puts in front of that one.
- **Compares it.** Bytes of relocations, and the 16-bit addresses of memory operands (and of `mov`, `push`,
  `add` and `sub` immediates that are data variables), are *references*. Every other byte must equal the
  original's. The routine is searched for in every code segment of the original.
- **Resolves the references.** A relocation must be the same kind with the same import. One of our far targets
  must map to one original target everywhere, and a call of one of our routines must reach the original's copy
  of it. An address into code keeps its distance from its routine. A data address maps to one original address
  everywhere, and no two of ours map to the same one.
- **Compares the data.** A typed constant of ours whose address maps into the original's initialized data must
  hold the same bytes.

It reports each routine as matching or differing, then the totals: 629 of 629 routines (199,841 bytes, all the
code there is), 102 of 102 typed constants, 1,024 of 1,024 data addresses. Of the 629, one is the main program
(81 bytes), 473 are the units' (190,359 bytes) and 155 are Borland's library as the linker took it from
`TPP.TPL` (System 103, Crt 34, Dos 16, WinAPI 2; 9,401 bytes). The library is not in `src/`; it is compared
because it is part of the file.

## What the routine check does not prove

A data address is accepted when it is used consistently, not when it is proved to be the same variable: a
displacement that changed the same way everywhere would pass. The same holds for a 16-bit constant in a `mov`,
`push`, `add` or `sub`: the check cannot tell a number from an address there, so a changed constant that still
looks like an address inside the data can pass. The whole-file comparison has no such gap, which is why it is
the one that counts.

Other changed constants are caught. Each of these, tried on purpose, made the check fail as it should: `$0F02`
to `$0F03` in `EnableAllPlanes`, 13000 to 13001 in `LoadJumpSamples`, `$FF` to `$100` in `CosineScale`, 200 to
201 in JazzVga's `Plot`, `$1000` to `$2000` in `StartDriver`, -99 to -98 in `MoveShots`, `add si,2` to `add
si,4` in `DrawColumn1`, one letter of `'MENUSNG.PSM'`, and one entry of the `Sine` table.

## The assembler, and why it is assembler

A matching build can be faked by writing a routine out as assembler instead of finding the Pascal that compiles
to it. So every `asm` block in the Pascal files was read with one question: could Borland Pascal 7 have produced
this from Pascal? The sources hold 257 blocks, about 10,500 instructions, a third of the Pascal files' code; the
two `.ASM` files (about 3,200 lines) are assembler throughout.

Borland Pascal 7 makes 16-bit code only. It compiles each statement on its own: apart from `Inc` and `Dec`,
which work on memory directly, operands are loaded from memory, combined in `ax` (and `dx`), and the result is
stored, with nothing kept in a register from one statement to the next. Its loops are a compare and a jump
around a counter in memory. It reaches a port only through `Port[]` and `PortW[]`, and `X := X and N` becomes
three instructions (there is no `and` in place).

- Almost every block fails that test at a glance: 32-bit instructions, counters and pointers held in registers
  over whole drawing loops, `loop`, `xlat` and `lodsb` with `stosb`, code that writes code (the sprite
  compilers), the bodies of the interrupt handlers (`cli`, and chaining to the old handler with `pushf` and a
  far call).
- 386 code inside `asm` blocks is written with `db` bytes: `db $66` in front of a 16-bit instruction makes it
  the 32-bit one, `db $64` and `db $65` are the `fs:` and `gs:` prefixes, and `db $8E,$E0` and `db $8E,$E8` load
  `fs` and `gs` from `ax`. Borland Pascal's built-in assembler stops at the 286, so that is how it had to be
  written in 1994 too; the two `.ASM` files go through Turbo Assembler and use the 386 mnemonics directly.
- Where Pascal that compiles to the game's bytes exists, the source is that Pascal. Two blocks turned out to be
  such: a write to a VGA register in `SplitScreen` (`GAME.PAS`) and in `StageMode` (`BONUS.PAS`), which
  `PortW[$3D4] := $2A13` reproduces exactly.
- 53 short blocks use nothing Pascal lacks: moves, `and`, `xor`, shifts, and port reads and writes. For each,
  the Pascal was written and compiled, and the compiler's code differs from the game's, so the game's was
  written by hand:
  - 23 single writes to a VGA port (18 in `LEVEL.PAS`, 3 in `JAZZVGA.PAS`, 2 in `JAZZTILE.PAS`), such as `mov
    dx,$3CE / mov ax,$4005 / out dx,ax`. The compiler loads the value first and the port second; these load the
    port first.
  - 4 blocks of several port writes that load `dx` once: two writes after a masked sprite or text (`DrawOne` in
    `LEVEL.PAS`, `DrawText` in `SPRITES.PAS`), and three writes and a read of video memory before them (the same
    two routines).
  - 7 that set one VGA register from a value: the routines `SetDataRotate`, `SelectPlane`, `SetBorder` and
    `SetDisplayStart` (`JAZZVGA.PAS`) and `GetPixel` (`GAME.PAS`), and the choice of plane in `DrawViewLow` and
    `DrawViewHigh` (`JAZZTILE.PAS`). They build the value in `al` and `ah` and keep the port in `dx`.
  - 5 waits for the vertical retrace, two loops on port `$3DA` held in `dx`: `WaitRetrace` and one in `Iris`
    (`JAZZVGA.PAS`), three in `PlayBonus` (`BONUS.PAS`). The compiler loads the port again for each read.
  - 9 single instructions that change a variable in place: `and CurX,$1FFF` and `and CurY,$1FFF` (twice each),
    `and Angle,$1FF` and `xor PausePage,1` in `BONUS.PAS`, `and ArmedWeapon,7` in `LEVEL.PAS`, `and Frame,$F` in
    `MENUS.PAS`, `and Code,$7F` in `SPRITES.PAS`. The compiler loads, combines and stores in three.
  - 2 blocks in `PlayBonus` (`BONUS.PAS`) that zero `ax` once and store it into five and six variables; the
    compiler zeroes it again for each.
  - `LoadSprites` in `GAME.PAS` and in `BONUS.PAS`, which read two and four words through one segment register;
    the compiler loads the pointer again for each statement.
  - `MemFree` in `SNDDRV.PAS`, a pointer copy that saves and restores `es` and reuses `ax`; the compiler's `Q :=
    P` does neither.
- A few longer blocks follow the shape of the Pascal around them: the clipping in `RestoreBox` and `DrawFront`
  (`LEVEL.PAS`), the two speaker-tone blocks in `JAZZSFX.PAS`, and the nested routine `NextPixel` in
  `MENUS.PAS`. Each keeps values in registers across what would be several statements; the speaker blocks also
  shift a signed value right with `sar`, for which Pascal has no operator.

To repeat any of these tests, replace the block with the Pascal statement and run `tools/build.py`: the checksum
no longer matches.

What cannot be known is where the original source began and ended each block, or how it spelled them. The blocks
here start and stop where the compiler's own style of code stops and starts in the executable.
