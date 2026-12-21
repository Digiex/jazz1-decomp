# Jazz Jackrabbit (1994): a matching decompilation

Source code for `JAZZ.EXE`, the program of Epic MegaGames' 1994 DOS platformer Jazz Jackrabbit (the CD-ROM
version, 1.3), written back from the executable. Compiled with the tools the game was made with, Borland Pascal
7.01 and Turbo Assembler 3.2, it gives the original file **byte for byte**.

A gift from [Digiex](https://digiex.net) to the Jazz Jackrabbit community.

| | |
|---|---|
| The file | `JAZZ.EXE`, 239,872 bytes, identical |
| SHA-256 | `928d2623282f7ddecb61946600dcdcc9e128beecb734233e8d38940992298078` |
| Code | 629 of 629 routines, 199,841 bytes: the main program, the game's 473 routines and the 155 of Borland's library linked into it |
| Initialized data | 102 of 102 typed constants; all 1,024 data addresses where the original has them |
| Source | 21 Pascal files and 2 assembler files, about 36,000 lines |

One step follows the compiler, and it is the only one. Borland's start-up stub at the head of every
protected-mode program names the two loader files it needs, `RTM.EXE` and `DPMI16BI.OVL`; the compiler writes
those names itself and no source line controls them. The game ships the loaders renamed, as `RTM.000` and
`DPMI.000`, and its stub names those instead: 11 bytes differ, inside Borland's stub, none of them the game's
code or data. Its makers changed either their compiler or their finished file; the file cannot say which.
`tools/build.py` makes the same change, says so when it does, and keeps the compiler's untouched output beside
the result (`build/JAZZ.BPC`): it equals the original in the other 239,861 bytes.

There are no game files in this repository: no levels, graphics, sounds or music, no executable, and none of
Borland's tools. To play Jazz Jackrabbit you need your own copy; it is sold today as part of the Jazz Jackrabbit
Collection.

## What is here

- `src/`: the program. `JAZZ.PAS` is the game's main program; the units are listed in
  [docs/PROGRAM.md](docs/PROGRAM.md) with the part of the executable each one is.
- `tools/build.py`: builds the sources in DOSBox and checks the result.
- [docs/MATCHING.md](docs/MATCHING.md): how the comparison works, and what it does not prove.
- [docs/BUGS.md](docs/BUGS.md): the mistakes in the original program that reading it turned up, kept as they
  are.
- `SHA256SUMS`: the checksums of the compiler files this was verified with, of the compiler's output and of the
  result.

## Building

You need:

- Python 3.8 or later.
- DOSBox on your path as `dosbox`, `dosbox-staging` or `dosbox-x`, or its command in `DOSBOX`. This was verified
  with DOSBox Staging 0.83.
- Five files from Borland Pascal 7.01 (the 1993 release) and Turbo Assembler 3.2, copied into a folder named
  `toolchain/` under these names in capitals. The checksums are the only sure test that you have the right
  release: `BPC.EXE` 7.01 still announces itself as version 7.0.

  | File | SHA-256 |
  |---|---|
  | `BPC.EXE` | `00542e7c42e444915c0427ff6b4dd5b5e908f772473a88a2431055965eff2bf6` |
  | `TASM.EXE` | `c2fbb4bb57a34815f337046a2ec476b6b5c8a4e29a7e65aab407b0d77b440869` |
  | `RTM.EXE` | `bf42b4a18cdc579314fa31aee5beb99e339c6023b2367f143360fede9283b421` |
  | `DPMI16BI.OVL` | `d6dddcdbcc7a14f6dfb8a363e2205af2ff06aba69c29f3e2f2aeb2ed66d48eb5` |
  | `TPP.TPL` | `f3a60cc84f36e0ff88acfe6ab5cd533c93d066104b1c39b58d08ae3e8aedb399` |

Then:

    python3 tools/build.py

It assembles the two `.ASM` files, compiles `JAZZ.PAS`, sets the loader names in the stub (see above), and
compares `build/JAZZ.EXE` with the checksum above. It takes under a minute and needs no copy of the game: the
build either is the original file or it is not. The script empties `build/` on every run. On Windows the command
is `py tools\build.py`, and `DOSBOX` may hold the full path of `DOSBox.exe`.

If you have the game, the checksum of your own `JAZZ.EXE` of version 1.3 is the same one (`sha256sum JAZZ.EXE`,
`shasum -a 256 JAZZ.EXE`, or `certutil -hashfile JAZZ.EXE SHA256` on Windows), so you need not take this
repository's word for it.

With your own `JAZZ.EXE` the script can also say which routine differs after a change to the sources (this part
needs the `capstone` Python package, version 4 or later). Keep the game's files out of the repository; a folder
named `game/` here is ignored by git. If its `RTM.000` and `DPMI.000` are beside the `JAZZ.EXE`, they are
compared with Borland's two loader files as well:

    python3 tools/build.py --exe /path/to/JAZZ.EXE

## Reading the source

- The executable has no symbols. Every name in the sources is ours, chosen from what the code does. The comment
  in front of a routine gives its address in the executable as segment:offset.
- The order of the units in each `uses` clause is part of the match: Borland Pascal derives the start-up order,
  the link order, the code segments and the layout of the data from it.
- About a third of the Pascal files' code is assembler, in `asm` blocks, as it was in 1994: the drawing loops,
  the sprite compilers and the bodies of the interrupt handlers are 386 instructions and register-held loops
  that Borland Pascal cannot produce. Every block was checked against what the compiler can emit, and the short
  ones that looked compilable were compiled as Pascal to see: two gave the game's bytes and are Pascal now, and
  the others did not. [docs/MATCHING.md](docs/MATCHING.md) has the count and the test.
- A variable named `Unread` and its address (in a record, its offset) is storage that the program never reads
  and whose purpose the code does not show; a local or parameter named `Unused` is one the executable makes room
  for and never reads. They are not given names that pretend to know. A few variables that are written with a
  plain meaning and never read (running totals, a saved angle) keep a name, and their comment says that nothing
  reads them.
- The original's mistakes are kept, since the bytes are the point. Each has a comment where it happens, and
  [docs/BUGS.md](docs/BUGS.md) lists them.
- The makers left messages in the program, and they are here exactly as the executable has them: `Hiya
  cheatfinders! have fun with this` sits, never shown, inside the pause routine, where the cheat codes are typed
  (`PauseGame` in `LEVEL.PAS`); every saved game ends with `try figure diz out! greetz, arjan` (`SAVELOAD.PAS`);
  one of the cheat codes opens Arjan's greetings box (`Greetings` in `SPRITES.PAS`); and a ruder two words sit,
  never shown, in the start-up code of `JAZZTILE.PAS`.

## How this was made

By reading the machine code of the executable and writing Pascal and assembler that the original compiler turns
back into the same bytes. The work was done with AI models (Anthropic's Claude and OpenAI's Codex) under human
direction, and nothing was taken on trust: a routine counted as done only when the build's bytes equalled the
game's, and the project as done only when the whole file did. That check is `tools/build.py`, and anyone can run
it. No original source code was used, and none of another project's code.

## Credits

Jazz Jackrabbit was made by Epic MegaGames in 1994: programming by Arjan Brussee, design by Cliff Bleszinski,
art by Nick Stadler, music by Robert A. Allen. The executable also carries Joshua C. Jensen's MASI sound
interface, with its own copyright text. This repository exists because their game is worth understanding.

The decompilation is by [Digiex](https://digiex.net) ([github.com/Digiex](https://github.com/Digiex)), given
freely to the Jazz Jackrabbit community that has kept these games alive.

## Legal

Jazz Jackrabbit belongs to Epic Games. This is an unofficial fan project for preservation and study; it is not
affiliated with or endorsed by Epic Games. See [NOTICE.md](NOTICE.md).
