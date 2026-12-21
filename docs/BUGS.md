# Bugs in the original program

Reading every routine of `JAZZ.EXE` turned up mistakes made in 1994, by its authors and, in three places, in the
MASI sound library it links. They are part of the program, so the sources keep them: fixing one would change the
bytes. Each has a comment in the sources, at the line, in the routine's header or at the variable, and this page
collects them.

An entry is here only if the instructions alone show it. Anything that would depend on what a level or data file
holds was left out, and so was anything that could be an artefact of how these sources declare a variable. None
of this was tested in play: the entries say what the code does. Names are this project's; addresses are
segment:offset in the executable.

## The ones worth a look

What a player could meet, and one that is only fun to know.

- **The end-of-level percentages never count up.** The enemies and items percentages appear at their final value
  at once, while the counting sound plays as if they were climbing. In `LEVEL.PAS`, Tally (5:547A): the tally
  counts KillTally and ItemTally up toward KillPercent and ItemPercent (and plays the tally sound while they
  count), but it prints `Str(KillPercent, S)` and `Str(ItemPercent, S)`, so the two percentages show their final
  values from the first frame, and the counters are never shown.
- **A story scene that prints your score shows ten times it.** In `CUTSCENE.PAS`, ExpandCodes (7:1496):
  GameScore holds the score in tens. The tally prints it with one nought added (`S + '0'`), and the high-score
  table stores `GameScore * 10`. A scene's score code adds two (`Num := Num + '00'`), so the scene shows ten
  times the score the tally and the table give. End scenes play inside PlayGame, before the `* 10`; an ending
  replayed from the episode menu after a game (F10, F11 and F12 together) comes after it, and shows a hundred
  times the score.
- **The "now approaching" scene starts its sound again on every frame.** The effect was meant to play once as
  the planet zooms in. In `PLANET.PAS`, Approach (4:0E0E): once Frame passes $15E, `if Frame <> $2BD then` sets
  Frame to $2BD and calls `PlayEffect(1)`, meant once; but `Inc(Frame)` at the loop's end makes it $2BE, so the
  test holds again every frame and effect 1 is started anew on every frame of the zoom (PlayEffect takes the
  next of four voices each call).
- **An enemy shot dead can burst with another weapon's blast and sound.** The blast is looked up by the enemy's
  kind instead of by the weapon that hit it. In `JAZZPLAY.PAS`, MoveShots (9:1442): when a player's shot hits an
  object, the blast effect and sound come from `Weapons[Kind and $1F]`. Inside `with Objects[J]`, Kind is the
  object's kind, not the shot's weapon. Everywhere else the routine uses `Weapons[ShotFlags and $1F]`.
- **Finishing more than 27 bonus stages in one go makes the average time wrong.** In `MENUS.PAS`, BonusRounds
  (2:259B): the routine plays every BONUSMAP from 000 to 060 that exists, with no limit on their number, but its
  frame keeps room for 27 times. From the 28th finished stage on, `Times[Count] := SavedTime` writes over the
  string S beside them in the stack frame, and the average then adds S's bytes (by then the gem count's text) as
  times. The CD-ROM release has 30 bonus maps.
- **"HAC.KED" in the high scores.** A high-score file edited by hand to hold a negative score is shown as the
  word HACKED, and the table then puts its thousands point into the word. In `MENUS.PAS`, ShowHiScores (2:398C):
  a negative score is replaced by `S := 'HACKED'`, and the point goes in as into a number (`Copy(S, 1, W - 3) +
  '.' + ...`), so the table shows 'HAC.KED'. Nothing in play makes a score negative.

## For people reading the code

Most of what follows would be hard to see in play, or shows only when something else has already gone wrong. It
is listed because it is there.

### Bugs

- **LEVEL.PAS, PauseGame (5:6271), the HOCUS cheat.** The search for a warp spot makes up to 1,001 tries (`until
  (I > $3E8) or ...`) but keeps the spot only `if I < $3E8`, so a spot found on the 1,000th or 1,001st try is
  dropped.
- **MENUS.PAS, EpisodeMenu (2:6C21) and its PutPicture (2:66B9).** Each episode picture is read as $3888 bytes
  (134 by 108) but drawn as `$6E` rows of 134 (134 by 110), so its last two rows come from the buffer past the
  picture, which this routine never fills.
- **JAZZSFX.PAS, FindShared (6:31C6).** `if Other[0] = Name` compares the earlier sample's name length byte,
  taken as a one-letter string, with the whole name, so it never matches a real name; every sample meant to
  share an earlier one's data is loaded again (LoadSamples calls LoadSample whenever FindShared fails).
- **ACTORS.PAS, ClearObjects (8:3C31).** `FillBytes(@ObjectUsed, $2F, 0)` clears 47 flags, but every loop over
  the objects runs 0 to $2F (48), and StartLevel clears $30. After a life is lost (or a boss's end), object 47
  stays marked in use with its old state.
- **TILEDRAW.ASM, TopEdge4 (6:2184) and BottomEdge4 (6:21C9) with DrawRow4 (6:1EC4).** The row drawers mark a
  line as under water only when `WaterLevel - line` is negative (`and ax,80FFh`), so the line at WaterLevel
  itself is drawn as above water; DrawColumn4 (6:1AE6) and DrawViewLow (6:05DD) count that same line as under
  water (`WaterLevel <= ViewY + I`), so the water line's row comes out unshifted when it scrolls in from the top
  or bottom and shifted by $80 when drawn by columns or a full redraw.
- **GAME.PAS, GameExit (1:1C7C).** Buffers 1 and 2 are kept as `Ptr(Word(L), 0)`, the selector from
  GlobalDosAlloc in the pointer's segment word, but the exit procedure passes `BufferWords[ExitIndex].Lo`, the
  offset (always 0), to GlobalDosFree, so that call never frees the two DOS blocks.
- **GAME.PAS, SaveScreenshot (1:3C1B).** The header (LbmHeader, and the BODY chunk's length $FA00) says 320 by
  200, but the routine writes 202 rows: 167 of the view, 34 of the panel and a blank one (`for Row := 0 to $A6`,
  `for Row := 0 to $21`, then one more `WriteData(F, Line, $140)`). The last 640 bytes lie past the file's
  declared FORM.
- **MENUS.PAS, EpisodeMenu (2:6C21).** Each episode key clears the key it tested, but the Z branch tests
  `Keys[44]` and clears `Keys[11]` (the 0 key), so Z stays down.
- **LEVEL.PAS, Spawn (5:4682).** When an object of kind $15 (a destructible block) finds no free block slot, the
  search has left K at $10, so `ObjectUsed[K] := 0` frees object 16 instead of the object just taken. The taken
  object stays marked in use with no block set up, and object 16, if it was in use, is dropped.
- **JAZZPLAY.PAS, AddEffect (9:0883).** The search for a free effect is `repeat Inc(I) ... until I > 15`
  starting at -1, so it also tests I = 16. With all 16 effects in use, it reads `EffectKind[16]`, which is
  EffectFrame[0]. When that is 0, it writes the new effect over EffectY[0] (as EffectX[16]), EffectKind[0] and
  [1] (as EffectY[16]), EffectFrame[0] (as EffectKind[16]) and the low byte of SpriteTotal (as EffectFrame[16]).
- **LEVEL.PAS TouchObjects (5:369D) and Bomb (5:2CF9), ACTORS.PAS MoveObjects (8:3D2B), JAZZPLAY.PAS MoveShots
  (9:1442).** These read `Templates[Slot]` (`Templ[Objects[I].Slot]`) to get the object's template (a spring's
  jump, an object's energy back, its shot count); so do Plunge (8:118B), Crawl (8:2364) and Gunner (8:279E) in
  ACTORS.PAS, and Gunner also writes into it (ParamA, ParamB, ObjFrame). A level's own objects carry their
  template's number in Slot (LoadLevel writes it into each template), but AddObject (9:01C2) and PlaceObject
  (8:2DA0) set `Slot := I`, the object's own index among the 48. For those objects, the code reads whichever
  template has that number.
- **SPRITES.PAS, SlotMenu (4:2769), and MENUS.PAS, LoadMenu (2:5035).** The slot is `Ord(SR.Name[6]) - $30`
  (`S.Name` in LoadMenu), checked only `<= 3`. A file the 'SAVE.?' search finds with a last character below '0'
  (SAVE.! or SAVE.-) gives a negative index, and `BlockRead(F, Names[I][1], 16)` writes its name into the stack
  frame outside `Names`.
- **KEYBOARD.PAS, KeyInt (7:329E).** `mov byte ptr Keys[bx],1` (and `,0` on release) uses any scan code up to
  $7F as the index, but Keys holds $60 entries (every clear is `FillChar(Keys, $60, 0)`), so codes $60 to $7F,
  and controller replies with bit 7 set such as $FA (taken as the release of $7A), write into the variables
  after it, OldInt9 (the handler chained to while a name is typed) first.
- **BONUS.PAS, DrawSparks (3:1136).** `SpriteKinds[Sprite] <= 3` looks up the sprite's form by `Sprite`, the
  compiled frame number from ShapeSprites, while LoadSprites fills SpriteKinds by the file's sprite number;
  frame numbers run up to $1FF (LoadSprites allows that many), past SpriteKinds' $125 words, where the read
  falls into Widths and the tables after it. The test should have read `SpriteKinds[BKind]`.
- **JAZZTILE.PAS, CyclePalette (6:0002).** For LevelKind 11 the darkened colour $FF's blue is stored with `mov
  [si+$2FF],al` while si already points at BlendPalette[0][$180], so it lands $180 bytes past colour $FF's blue,
  in the second palette (the fade's blend buffer); colour $FF's stored blue is never updated, and in the Fading
  branch the value reaches nothing else.
- **GAME.PAS, StartLevel (1:2ED3), and LEVEL.PAS, LevelLoop (5:6828).** `FillBytes(@RowShade, $7FF, $7F)` fills
  2,047 bytes of the 2,048 the loops beside it fill (`for I := 0 to $7FF`), so for level kinds 0, 1 and 8 to 10
  RowShade[$7FF] keeps whatever an earlier level left (0 at first); ViewY reaches $759, so DrawViewHigh reads it
  for the map's last line, $7FF.
- **GAME.PAS, HeapFunc (1:1D5F).** The heap error function never sets its result. When FatalError returns
  instead of halting (once the program is already ending), the heap manager gets whatever was in the result's
  stack slot as its answer.
- **CUTSCENE.PAS, PutBlock (7:09B0).** The clipping at the top of the screen uses X where Y is meant (`add
  dx,word ptr X`, `mov ax,word ptr X` / `mul cx`) and multiplies by Pitch before Pitch is set (`mul word ptr
  Pitch`), so a block placed above the screen's top is cut by the wrong amount from the wrong place.
- **JAZZVGA.PAS, SetPalette (6:2766).** After sending Source to the DAC it copies the 768 bytes to
  CurrentPalette^ with `mov si,6` / `rep movsw`, so from offset 6 of Source's segment (the data segment, for
  both callers' `@MainPalette` and `@PaletteStorage`) instead of from Source.
- **CUTSCENE.PAS, PlayScene's ShowPage (7:223D), the space command (the text box filled with a colour).** Each
  row stores `(Right - Left) shr 1` words, then moves on by `$140 - (Right - Left)`; with an odd width each row
  writes one byte less than it moves past, so every row starts one pixel further left than the one above.
- **CUTSCENE.PAS, PlayScene's ShowPage (7:223D), command '('.** It reads a song name into `Song` and then calls
  `StartSong(S)`, playing whatever name `S` last held instead of the one just read.
- **CUTSCENE.PAS, DrawLine (7:196D).** Centred text gets `CursorX := (Right - Left + 1) div 2 - SaveX div 2`,
  centred on the box's width counted from column 0, not from Left; in a box that does not start at 0 it is off
  by Left (right alignment, `Right - SaveX`, has no such fault).
- **CUTSCENE.PAS, FreeFont (7:1D8D).** It moves the fonts after the freed one down by its size and moves their
  letters' offsets (GlyphOfs) with them, but leaves the moved fonts' FontStart, and FontBlock (where the next
  font is loaded), as they were, so a later FreeFont of a moved font moves memory from its old place, and the
  next LoadFont goes after the old end, never into the space freed.
- **VGAMODE.PAS, GraphicsMode (7:3A2B) with Unchain (7:39D7).** On the FullUnchain path it calls SetMode13
  (VideoMode 1) and then Unchain, which never sets VideoMode to 2 as the other two paths do (`mov VideoMode,2`
  after QuickUnchain, TweakMode's own), so GraphicsMode's `cmp VideoMode,2` never finds the mode on and redoes
  the switch and the clearing at every call.
- **SNDDRV.PAS, ReadSample (9:2696).** With OutputKind 2, when `AllocSampleMem` has no room (`Sample.Handle =
  -1`) it returns 2 without `MemFree(Data)`, and the only pointer to the loaded data is lost.

### Code that does nothing

Stored values nothing reads, branches that cannot run, statements repeated. Harmless: Borland Pascal does not
remove a dead store, and the ones in assembler are as their author wrote them.

- **LEVEL.PAS, Spawn (5:4682).** For an object of a kind other than $15 and $1C, `K :=
  Events^[Sprite].EParts[ObjFrame mod Events^[Sprite].EFrames]` stores a value nothing reads.
- **LEVEL.PAS, Bomb (5:2CF9).** After the red-flash loop, `mov ax,$3F3F` and `mov cx,$C0` load values that
  nothing reads before the call to StartPaletteTransition, a Pascal procedure that takes its arguments on the
  stack.
- **LEVEL.PAS, DrawPlayer (5:3DA6).** Under water in world $21, where objects of template $12 are let out, `if
  FacingRight then` chooses between two identical `AddObject($12, K + 2 + Random(2), PlayerY - $14 + Random(10),
  PlayerSpeedX)` calls.
- **LEVEL.PAS, DrawText (5:2903).** The digit branch (`C := $23`) never runs: the routine's only caller,
  DrawTallyText, passes the words 'Time ', 'enemies', 'items', 'perfect' and 'score'.
- **LEVEL.PAS, ReflectBox (5:0811).** `Unused1 := 0` stores a local that nothing reads.
- **JAZZPLAY.PAS, FireWeapon (9:0D72).** `if Dir >= 0 then PlayEffectAt(Weapons[W].Sound, $14) else
  PlayEffectAt(Weapons[W].Sound, $14)` has two identical branches.
- **ACTORS.PAS, MoveObjects (8:3D2B).** In `(ShotLimit = 0) or (ShotLimit <> 0) and (Objects[I].Traits[1] > 0)`,
  the `ShotLimit <> 0` test changes nothing.
- **JAZZPLAY.PAS, AimShots (9:0A48).** `DistX := PlayerX - X` and `FootDY := PlayerY + $1F - Y` are computed and
  never read.
- **ACTORS.PAS, Machine (8:2E8E).** `Spr := 0` and `Stage := 3` (2, 1) are stored and never read.
- **JAZZPLAY.PAS, MoveShots (9:1442).** ShotFuse is only ever set to 0 (FireWeapon) or left at the 0 that
  StartLevel clears it to (AimShots). So the waiting-shot branch (the `else` of `if ShotFuse <= 0`, with
  `Dec(ShotFuse)`) never runs, and the later `else if ShotFuse <= 0` is always true.
- **GAME.PAS, StartLevel (1:2ED3).** `else if LevelKind = 8 then` sits inside `if LevelKind in [3..7, $B]`, so
  its loop, which clears bit 15 of every map word, can never run.
- **GAME.PAS, StartLevel (1:2ED3).** `for I := WaterViewY div 3 - $FF to $FF do Gradient2[I] :=
  MainPalette[127]` is redone in full by the next loop, `for I := 0 to $FF do Gradient2[I] := MainPalette[127]`.
- **SPRITES.PAS, UpdateHud (4:329D).** Inside `if ShownScore > GameScore`, the test `ShownScore + 10 >
  GameScore` is always true, so `Dec(ShownScore)` never runs and the shown score always falls by 10.
- **SPRITES.PAS, HealthBar0, HealthBar1, HealthBar2 (4:2D50, 4:2E6B, 4:2F79).** `mov Health,cx` stores
  PlayerHealth in a local that nothing reads.
- **JAZZTILE.PAS, DrawViewLow (6:05DD).** `RowColor := RowShade[ViewY + I]` is computed for every line and never
  used; the routine shades with `Shade` instead (and its `Cycle` argument is never read either).
- **TILEDRAW.ASM, DrawColumn3 (6:13DE).** `and ax,ax` right after `and ax,1` changes nothing; the first `and`
  has already set the flags.
- **MENUS.PAS, ClearSettledSnow (2:08AA).** N is set to $44 and tested (`N > 0`) but never counted down; the `P
  > $140` test ends the climb by then anyway. `Unused4 := 0` stores a local nothing reads.
- **MENUS.PAS, ClearSnow (2:009F).** `Drift := Pos shr $A and $F - 8` is computed and never used.
- **MENUS.PAS, SetupJoystick (2:428D).** `Unused3 := 0` stores a local that nothing reads.
- **BONUS.PAS, Project (3:0F8C).** It first stores PX into ProjY and PY into ProjX (`mov ProjY,bx` with bx =
  PX); the only reader, DrawObjects, reads them only when Project returned 1, and that path stores them again
  the right way round, so the swapped stores are never read.
- **BONUS.PAS, MakeTables (3:0002).** Besides PathData it fills 342 bytes of TilePtrs from byte 5 and 600 words
  of TileMasks (from offset $A) made from TilePtrs' bytes 5 to 604; nothing in the stage reads either table, and
  the level reloads both when it starts.
- **PLANET.PAS, Approach (4:0E0E).** `Frame := $384` just before `Break` is never read, and the loop's `Frame >
  $384` exit can never hold (from $15F on Frame is $2BD or $2BE), so only Esc or that Break end the scene.
- **JAZZVGA.PAS, ApproachPalette (6:2972).** After `inc al` with al below ah (signed), `cmp al,ah` / `jle`
  always jumps, so the second `inc al` (and likewise the second `dec al`) can never run.
- **CUTSCENE.PAS, PlayScene (7:301E).** The local `MusicPaused` is only ever set to False, so both `if
  MusicPaused then StartSong(Song)` branches never run.
- **CUTSCENE.PAS, PlayScene (7:301E).** `Back` is set by command '>' and cleared by the page keys, never read.
- **CUTSCENE.PAS, Animate (7:08EC).** `LastTick := TimerTicks` (and `LastTick := 0` in ShowPage) is never read.
- **CUTSCENE.PAS, Encode (7:0B6F).** `HasCode` is set to 0 or 1 and never read.
- **JAZZVGA.PAS, SelectDrawBuffer (6:2794).** `DrawBuffer := Index` is never read.
- **JAZZVGA.PAS, StartPaletteTransition (6:29E8).** `RetraceCount := 0` is never read.
- **SNDDRV.PAS, AllocBlock (9:27B2).** The function's result is never set, and none of its six callers reads it.
- **SNDDRV.PAS, LoadSongFile (9:280E).** `LoadSongFile := Unused` comes right after `Exit` and can never run.
- **MASI.ASM (the linked MASI library), DecodeSample (9:3288).** `mov bx,8000h` is overwritten by `mov bx,es`
  before bx is ever read.
- **MASI.ASM (the linked MASI library), PlaySong (9:33FC).** `mov cx,es:[di]` is never read; ecx is loaded again
  (`mov ecx,es:[di+54h]`) before its next use.
- **MASI.ASM (the linked MASI library), PlaySong (9:33FC).** After the normal `retf 8` comes a second return
  path, `mov ax,1` ... `retf 8`, that no jump reaches.
- **MENUS.PAS, LoadMenu (2:5035).** `for I := 0 to 4 do SubMenu.Lines[I] := Names[I]` copies a fifth entry from
  past the four names, and the next statement, `SubMenu.Lines[4] := 'QUIT BACK TO MENU'`, writes over it.
- **MENUS.PAS, LoadConfig (2:4473).** `Name := 'END.0SC'` stores a local that nothing reads.
