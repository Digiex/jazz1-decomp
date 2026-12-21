# The program

`JAZZ.EXE` (Jazz Jackrabbit 1.3, the CD-ROM version) is a DOS protected-mode executable in the NE format, built
with Borland Pascal 7.01. Borland's `RTM.EXE` and `DPMI16BI.OVL` run it; the game ships them as `RTM.000` and
`DPMI.000`, and they are the 1993 7.01 files byte for byte. Far calls and selectors are NE relocations. The
linker packs several units into one code segment: a unit's code is added to the current segment while that stays
within 0x4000 bytes, and otherwise starts a new one; a unit larger than that has a segment to itself.

The file has twelve segments. 1 to 10 are code (16,230, 31,419, 21,772, 16,258, 36,831, 15,663, 15,547, 27,852,
15,770 and 7,193 bytes), 11 is the data (5,752 bytes in the file, 63,248 in memory) and 12 the 16 KB stack.

The main program at 1:0002 calls System's initialization and then the units' in this order: 9:376C (Crt), 6:3CD7
(JazzData), 9:31D7 (SndDrv), 6:2CB1 (JazzVga), 7:38A2 (Joystick), 7:3530 (Keyboard), 6:0994 (JazzTile), 5:8F79
(Level), 4:129C (Planet), 2:7AB3 (Menus); then `StartGame` (1:2500) and `MainMenu` (2:76C4), then Halt.

## Where each unit is

Addresses are segment:offset in the executable.

| Segment | Offsets | Source | What it is |
|---|---|---|---|
| 1 | 0002-0052 | `JAZZ.PAS` | the main program |
| 1 | 0053-3F2F | `GAME.PAS` | start-up (the machine, the files, the command line, memory, the timer), loading a world's sprites, level, panel and tiles, a level's start, the exit procedure, screenshots |
| 1 | 3F30-3F65 | Borland's WinAPI | `GlobalAllocPtr` and `GlobalFreePtr` |
| 2 | 0002-7ABA | `MENUS.PAS` | the menus' snow and plasma, the loading screen, the order of levels and bonus stages, the setup, key, joystick, difficulty, episode, load-game and high-score menus, `CONFIG.000` and `HISCORES.`, the demos, `MainMenu` |
| 3 | 0002-550B | `BONUS.PAS` | the 3D bonus stage: the floor rows' distance table, `BONUSMAP` and `BONUS.000`, scaled and compiled sprites, the floor at three detail levels, the sky, sparks, objects, palette cycling, the player's moves against the map's walls |
| 4 | 0002-12CD | `PLANET.PAS` | the sprite compilers and the "now approaching" scene |
| 4 | 12CE-1A1C | `SAVELOAD.PAS` | saved games |
| 4 | 1A1D-3D23 | `SPRITES.PAS` | the panel, the big font, boxes, the Esc and save/load menus, the status display, drawing sprites and testing whether they touch |
| 4 | 3D24-3F81 | `SNDCARD.PAS` | `SOUNDCRD.INF`, the sound card and music modules |
| 5 | 0002-8FDE | `LEVEL.PAS` | the water and the sprites drawn into a frame, the level's map, bombs, pickups and touching objects, the player with shield and bird, spawning, the tally at a level's end, the view's scroll, the cheat codes, `LevelLoop` (5:6828) |
| 6 | 0002-2221 | `JAZZTILE.PAS`, `TILEDRAW.ASM` | palette cycling and the view's tiles: Pascal up to 09B3, then 24 routines of 386 assembler |
| 6 | 2222-2CDC | `JAZZVGA.PAS` | video |
| 6 | 2CDD-39EF | `JAZZSFX.PAS` | sound effects and music |
| 6 | 39F0-3D2E | `JAZZDATA.PAS` | the shared data and types, the sine scalers, the data files |
| 7 | 0002-324F | `CUTSCENE.PAS` | the `.0SC` scene player with its page commands, animations, songs and pictures, and the three `.0FN` fonts |
| 7 | 3250-353E | `KEYBOARD.PAS` | interrupt 9, the macro player's interrupt, the volume keys |
| 7 | 353F-38C5 | `JOYSTICK.PAS` | `MACRO.n` files and the joystick |
| 7 | 38C6-3A77 | `VGAMODE.PAS` | text mode, mode 13h and the unchained modes |
| 7 | 3A78-3CBA | Borland's Dos | 16 routines |
| 8 | 0002-6CCB | `ACTORS.PAS` | the events and the objects' behaviour, `EndLevel`, `AddChain`, `ClearObjects`, `MoveObjects` |
| 9 | 0002-21DA | `JAZZPLAY.PAS` | shots, particles and effects |
| 9 | 21DB-31E8 | `SNDDRV.PAS` | the Pascal side of the sound driver |
| 9 | 31E9-375E | `SNDCALLS.PAS`, `MASI.ASM` | the MASI sound interface, linked by the SndCalls unit; it starts with its version and copyright text (108 bytes) |
| 9 | 375F-3D99 | Borland's Crt | |
| 10 | | Borland's System | |
| 11 | | every unit's data | each typed constant and variable at the original's address, in the unit the original has it in |

## Things worth knowing

- **The `uses` clauses are part of the match.** Borland Pascal takes the order the units start in, the order
  they are linked in, their packing into code segments and the layout of their data from the order of the names
  in each `uses` clause. That order had to be found, and must not be tidied.
- **Spelling that matters.** The same compiler gives different bytes for spellings that mean the same, so some
  lines look odd on purpose: a second `var` or `const` keyword in a row (where a group ends decides the
  addresses of what follows), `X + 0` or `X + -N` (the compiler does not always fold a constant away), a `with`
  opened twice on the same record (the address is loaded twice), `{$I+}` around one routine (the I/O check is
  compiled into that one only).
- **Text inside the code.** Twice the authors put text into the code itself and jumped over it: 37 bytes in
  `PauseGame` (at 5:6277) and 15 bytes in JazzTile's initialization (at 6:099E). MASI starts with its version
  and copyright text. They are written out as the executable has them.
- **Jump tables.** `MoveObjects` (12,193 bytes) chooses an object's behaviour through a table of code addresses,
  and `PickUp` and `LatchBox` in `LEVEL.PAS` jump through tables too. Every `case` statement in the program
  compiles to a chain of compares, so these dispatches are inline assembler here, as they must have been in the
  original.
- **Tables in code.** Four tables sit in the code segments: two in the bonus stage (4 bytes at 3:039E and the
  sky's 424 at 3:376D) and `PlaneMasks` and `PlaneBits` in `LEVEL.PAS` (5:0807 and 5:080C). Each is written as
  an `assembler` procedure whose body is `db` lines; the compiler adds the `ret` that follows the bytes in the
  executable.
- **Variables nothing reads.** The data keeps the gaps of variables that the program never reads; they are
  declared (as `Unread` and their address, or their offset in a record) so that everything after them sits at
  its original address.
- **Locals nothing uses.** Many routines declare locals or parameters named `Unused` and a number. The
  executable's code reserves that much stack in those routines and takes that many arguments, so the original
  source declared something there; what it was called and what it was for is lost.
- **Sound** is matched as code.
