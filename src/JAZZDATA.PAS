{ JazzData: Jazz Jackrabbit 1.3's sine scalers, data files and fatal errors (JAZZ.EXE, 6:39F0-3D2E,
initialization 6:3CD7), and the data the game's units share, in the exe's order (data segment 0AF0-1625 and from 78D4).
Reconstructed from the executable's code. }
unit JazzData;

{$F+,G+,S-,R-,I-}
{$C MOVEABLE PRELOAD PERMANENT}

interface

type
  TLevelMap = array[0..32767] of Byte;
  TLevelBytes = array[0..255, 0..63, 0..1] of Byte;   { LevelMap seen as bytes }
  TMarks = array[0..255, 0..63] of Byte;              { SpawnMarks: the places whose objects are out }
  TEventData = array[0..8255] of Byte;
  TSineTable = array[0..1023] of Integer;
  TRGB = array[0..2] of Byte;
  TColors = array[0..255] of TRGB;
  TShades = array[0..255] of record R, G, B: Byte end;
  TParticle = record
    PX, PY: Integer;
    PDX, PDY: ShortInt;
    PKind, PFrame, PMode: Byte;         { PKind 0: free }
  end;
  TSpark = record
    SX, SY: Integer;
    SKind: Word;
    SMode: Byte;                        { 0 to 3: its pixel within the four; from $80: how it is drawn }
    SColor: Byte                        { its colour (0: its own); bit 7: drawn after the others }
  end;
  TShot = record
    ShotX, ShotY: Integer;
    ShotDX, ShotDY: ShortInt;
    ShotFuse: Byte;                     { a lying shot's time to burst (only ever set to 0) }
    ShotBounces: Byte;                  { its bounces so far (0: it does not bounce; it ends past 16) }
    ShotKind: Byte;                     { 0: free }
    ShotFlags: Byte                     { its weapon (bits 0-4), $20 the player's, $40 and $80 the barrel's Style }
  end;
  TWeapon = record
    Shot: array[0..3] of Byte;          { what each of the four barrels fires; 0: none }
    DX, DY: array[0..3] of ShortInt;
    Style: array[0..3] of Byte;         { 4: the barrel throws an object; else added into ShotFlags }
    WeaponBlast: Byte;                  { the effect (an event) its shots leave where they end }
    WeaponBlastSound: Byte;             { the sound of its shots ending or bouncing }
    Kind, Sound: Byte
  end;
  TEvents = array[0..128] of array[0..63] of Byte;   { EventData as rows of bytes; TEventList as TEvent records }
  TLevelWords = array[0..255, 0..63] of Word;     { LevelMap seen as words, 64 to a column }
  { an object in play: a template's 32 bytes, then its place }
  TObject = record
    Level: Byte;                        { the template's, not read in an object }
    Traits: array[1..3] of Byte;        { [1] its shots left, [2] its colour, [3] the particle when taken }
    Kind: Byte;                         { 7, $15 and $18 are handled apart when shot }
    Sprite, SpriteRight: Byte;          { its event facing left (Dir < 0), and facing right }
    ObjFrame: Byte;                     { its frame (a swinging kind: its pixel within the four) }
    Dir, Energy: ShortInt;
    Role: Byte;                         { 0 an enemy, 6 a platform, 8 a boss, $D a warp, else a pickup or a push }
    Points: Byte;
    Pacing: array[$0C..$11] of Byte;    { weapon, fire gap and count, step gap and count, frame delay }
    FrameTicks: Byte;                   { frames its frame has shown (Pacing[$11] is the limit) }
    Unread13: Byte;                     { read by nothing }
    Slot, Sound: Byte;
    ParamA, ParamB, ParamC, ParamD, ParamE, ParamF: Byte;   { each kind's own: a timer, a count, a sprite, a stage }
    BurstLeft, BurstRight: Byte;        { the effect it leaves when it ends, facing left and right; 0: none }
    FireSprites: array[$1E..$1F] of Byte;   { its events while firing, facing left and right }
    TileX, TileY: Byte;
    ObjX, ObjY: Word;                   { where the level placed it }
    NowX, NowY: Word                    { where it is now }
  end;
  { an object as the level places it (Templates): 32 bytes, copied into a TObject }
  TTemplate = record
    Level: Byte;                        { 3: easy and turbo, 4: medium, 5: easy and medium, else from that difficulty }
    Traits: array[1..3] of Byte;        { [1] its shots (0: no end), [2] its colour, [3] the particle when taken }
    Kind: Byte;                         { 7, $15 and $18 are handled apart when shot }
    Sprite, SpriteRight: Byte;          { its event facing left (Dir < 0), and facing right }
    ObjFrame: Byte;                     { its frame (a swinging kind: its pixel within the four) }
    Dir, Energy: ShortInt;
    Role: Byte;                         { 0 an enemy, 6 a platform, 8 a boss, $D a warp, else a pickup or a push }
    Points: Byte;
    Pacing: array[$0C..$11] of Byte;    { weapon, fire gap and count, step gap and count, frame delay }
    FrameTicks: Byte;                   { frames its frame has shown (Pacing[$11] is the limit) }
    Unread13: Byte;                     { read by nothing }
    Slot, Sound: Byte;
    ParamA, ParamB, ParamC, ParamD, ParamE, ParamF: Byte;   { each kind's own: a timer, a count, a sprite, a stage }
    BurstLeft, BurstRight: Byte;        { the effect it leaves when it ends, facing left and right; 0: none }
    FireSprites: array[$1E..$1F] of Byte    { its events while firing, facing left and right }
  end;
  { one of EventData's 64-byte records: an animation's frames and what goes with them }
  TEvent = record
    EFireX, EFireY: Byte;               { where its shots leave (or a part, an egg), from its own place }
    ENext: Byte;                        { the event drawn with this one; 0: none }
    ENextX, ENextY: Byte;               { where that one goes }
    EHeight: Byte;                      { an object stands with its top this far above its foot }
    EFrames: Byte;                      { its frame count }
    EParts: array[0..18] of Byte;       { each frame's sprite; $FF: none }
    EPartX, EPartY: array[0..18] of Byte   { each frame's sprite's place, across and down }
  end;
  { Sprites reads the same 64 bytes as its TSignedEvent: one record under two names. That one has ShortInt for ENextX,
    ENextY, EPartX and EPartY, where TEvent has Byte, and the code using each depends on its signedness. }
  TEventList = array[0..128] of TEvent;   { EventData as events }
  { what a sprite covered in the play area, to be put back the frame after next }
  TSaved = record
    Wd, Ht: Byte;                       { in fours of pixels, and lines }
    SX, SY: Integer;                    { in the level }
    Ofs1, Ofs2: Word                    { in the page drawn on, and in the one shown }
  end;

const
  { Round(Sin(I * 2 * Pi / 1024) * 32767) }
  Sine: array[0..1023] of Integer = (
    0, 201, 402, 603, 804, 1005, 1206, 1407, 1608, 1809, 2009, 2210,
    2410, 2611, 2811, 3012, 3212, 3412, 3612, 3811, 4011, 4210, 4410, 4609,
    4808, 5007, 5205, 5404, 5602, 5800, 5998, 6195, 6393, 6590, 6786, 6983,
    7179, 7375, 7571, 7767, 7962, 8157, 8351, 8545, 8739, 8933, 9126, 9319,
    9512, 9704, 9896, 10087, 10278, 10469, 10659, 10849, 11039, 11228, 11417, 11605,
    11793, 11980, 12167, 12353, 12539, 12725, 12910, 13094, 13279, 13462, 13645, 13828,
    14010, 14191, 14372, 14553, 14732, 14912, 15090, 15269, 15446, 15623, 15800, 15976,
    16151, 16325, 16499, 16673, 16846, 17018, 17189, 17360, 17530, 17700, 17869, 18037,
    18204, 18371, 18537, 18703, 18868, 19032, 19195, 19357, 19519, 19680, 19841, 20000,
    20159, 20317, 20475, 20631, 20787, 20942, 21096, 21250, 21403, 21554, 21705, 21856,
    22005, 22154, 22301, 22448, 22594, 22739, 22884, 23027, 23170, 23311, 23452, 23592,
    23731, 23870, 24007, 24143, 24279, 24413, 24547, 24680, 24811, 24942, 25072, 25201,
    25329, 25456, 25582, 25708, 25832, 25955, 26077, 26198, 26319, 26438, 26556, 26674,
    26790, 26905, 27019, 27133, 27245, 27356, 27466, 27575, 27683, 27790, 27896, 28001,
    28105, 28208, 28310, 28411, 28510, 28609, 28706, 28803, 28898, 28992, 29085, 29177,
    29268, 29358, 29447, 29534, 29621, 29706, 29791, 29874, 29956, 30037, 30117, 30195,
    30273, 30349, 30424, 30498, 30571, 30643, 30714, 30783, 30852, 30919, 30985, 31050,
    31113, 31176, 31237, 31297, 31356, 31414, 31470, 31526, 31580, 31633, 31685, 31736,
    31785, 31833, 31880, 31926, 31971, 32014, 32057, 32098, 32137, 32176, 32213, 32250,
    32285, 32318, 32351, 32382, 32412, 32441, 32469, 32495, 32521, 32545, 32567, 32589,
    32609, 32628, 32646, 32663, 32678, 32692, 32705, 32717, 32728, 32737, 32745, 32752,
    32757, 32761, 32765, 32766, 32767, 32766, 32765, 32761, 32757, 32752, 32745, 32737,
    32728, 32717, 32705, 32692, 32678, 32663, 32646, 32628, 32609, 32589, 32567, 32545,
    32521, 32495, 32469, 32441, 32412, 32382, 32351, 32318, 32285, 32250, 32213, 32176,
    32137, 32098, 32057, 32014, 31971, 31926, 31880, 31833, 31785, 31736, 31685, 31633,
    31580, 31526, 31470, 31414, 31356, 31297, 31237, 31176, 31113, 31050, 30985, 30919,
    30852, 30783, 30714, 30643, 30571, 30498, 30424, 30349, 30273, 30195, 30117, 30037,
    29956, 29874, 29791, 29706, 29621, 29534, 29447, 29358, 29268, 29177, 29085, 28992,
    28898, 28803, 28706, 28609, 28510, 28411, 28310, 28208, 28105, 28001, 27896, 27790,
    27683, 27575, 27466, 27356, 27245, 27133, 27019, 26905, 26790, 26674, 26556, 26438,
    26319, 26198, 26077, 25955, 25832, 25708, 25582, 25456, 25329, 25201, 25072, 24942,
    24811, 24680, 24547, 24413, 24279, 24143, 24007, 23870, 23731, 23592, 23452, 23311,
    23170, 23027, 22884, 22739, 22594, 22448, 22301, 22154, 22005, 21856, 21705, 21554,
    21403, 21250, 21096, 20942, 20787, 20631, 20475, 20317, 20159, 20000, 19841, 19680,
    19519, 19357, 19195, 19032, 18868, 18703, 18537, 18371, 18204, 18037, 17869, 17700,
    17530, 17360, 17189, 17018, 16846, 16673, 16499, 16325, 16151, 15976, 15800, 15623,
    15446, 15269, 15090, 14912, 14732, 14553, 14372, 14191, 14010, 13828, 13645, 13462,
    13279, 13094, 12910, 12725, 12539, 12353, 12167, 11980, 11793, 11605, 11417, 11228,
    11039, 10849, 10659, 10469, 10278, 10087, 9896, 9704, 9512, 9319, 9126, 8933,
    8739, 8545, 8351, 8157, 7962, 7767, 7571, 7375, 7179, 6983, 6786, 6590,
    6393, 6195, 5998, 5800, 5602, 5404, 5205, 5007, 4808, 4609, 4410, 4210,
    4011, 3811, 3612, 3412, 3212, 3012, 2811, 2611, 2410, 2210, 2009, 1809,
    1608, 1407, 1206, 1005, 804, 603, 402, 201, 0, -201, -402, -603,
    -804, -1005, -1206, -1407, -1608, -1809, -2009, -2210, -2410, -2611, -2811, -3012,
    -3212, -3412, -3612, -3811, -4011, -4210, -4410, -4609, -4808, -5007, -5205, -5404,
    -5602, -5800, -5998, -6195, -6393, -6590, -6786, -6983, -7179, -7375, -7571, -7767,
    -7962, -8157, -8351, -8545, -8739, -8933, -9126, -9319, -9512, -9704, -9896, -10087,
    -10278, -10469, -10659, -10849, -11039, -11228, -11417, -11605, -11793, -11980, -12167, -12353,
    -12539, -12725, -12910, -13094, -13279, -13462, -13645, -13828, -14010, -14191, -14372, -14553,
    -14732, -14912, -15090, -15269, -15446, -15623, -15800, -15976, -16151, -16325, -16499, -16673,
    -16846, -17018, -17189, -17360, -17530, -17700, -17869, -18037, -18204, -18371, -18537, -18703,
    -18868, -19032, -19195, -19357, -19519, -19680, -19841, -20000, -20159, -20317, -20475, -20631,
    -20787, -20942, -21096, -21250, -21403, -21554, -21705, -21856, -22005, -22154, -22301, -22448,
    -22594, -22739, -22884, -23027, -23170, -23311, -23452, -23592, -23731, -23870, -24007, -24143,
    -24279, -24413, -24547, -24680, -24811, -24942, -25072, -25201, -25329, -25456, -25582, -25708,
    -25832, -25955, -26077, -26198, -26319, -26438, -26556, -26674, -26790, -26905, -27019, -27133,
    -27245, -27356, -27466, -27575, -27683, -27790, -27896, -28001, -28105, -28208, -28310, -28411,
    -28510, -28609, -28706, -28803, -28898, -28992, -29085, -29177, -29268, -29358, -29447, -29534,
    -29621, -29706, -29791, -29874, -29956, -30037, -30117, -30195, -30273, -30349, -30424, -30498,
    -30571, -30643, -30714, -30783, -30852, -30919, -30985, -31050, -31113, -31176, -31237, -31297,
    -31356, -31414, -31470, -31526, -31580, -31633, -31685, -31736, -31785, -31833, -31880, -31926,
    -31971, -32014, -32057, -32098, -32137, -32176, -32213, -32250, -32285, -32318, -32351, -32382,
    -32412, -32441, -32469, -32495, -32521, -32545, -32567, -32589, -32609, -32628, -32646, -32663,
    -32678, -32692, -32705, -32717, -32728, -32737, -32745, -32752, -32757, -32761, -32765, -32766,
    -32767, -32766, -32765, -32761, -32757, -32752, -32745, -32737, -32728, -32717, -32705, -32692,
    -32678, -32663, -32646, -32628, -32609, -32589, -32567, -32545, -32521, -32495, -32469, -32441,
    -32412, -32382, -32351, -32318, -32285, -32250, -32213, -32176, -32137, -32098, -32057, -32014,
    -31971, -31926, -31880, -31833, -31785, -31736, -31685, -31633, -31580, -31526, -31470, -31414,
    -31356, -31297, -31237, -31176, -31113, -31050, -30985, -30919, -30852, -30783, -30714, -30643,
    -30571, -30498, -30424, -30349, -30273, -30195, -30117, -30037, -29956, -29874, -29791, -29706,
    -29621, -29534, -29447, -29358, -29268, -29177, -29085, -28992, -28898, -28803, -28706, -28609,
    -28510, -28411, -28310, -28208, -28105, -28001, -27896, -27790, -27683, -27575, -27466, -27356,
    -27245, -27133, -27019, -26905, -26790, -26674, -26556, -26438, -26319, -26198, -26077, -25955,
    -25832, -25708, -25582, -25456, -25329, -25201, -25072, -24942, -24811, -24680, -24547, -24413,
    -24279, -24143, -24007, -23870, -23731, -23592, -23452, -23311, -23170, -23027, -22884, -22739,
    -22594, -22448, -22301, -22154, -22005, -21856, -21705, -21554, -21403, -21250, -21096, -20942,
    -20787, -20631, -20475, -20317, -20159, -20000, -19841, -19680, -19519, -19357, -19195, -19032,
    -18868, -18703, -18537, -18371, -18204, -18037, -17869, -17700, -17530, -17360, -17189, -17018,
    -16846, -16673, -16499, -16325, -16151, -15976, -15800, -15623, -15446, -15269, -15090, -14912,
    -14732, -14553, -14372, -14191, -14010, -13828, -13645, -13462, -13279, -13094, -12910, -12725,
    -12539, -12353, -12167, -11980, -11793, -11605, -11417, -11228, -11039, -10849, -10659, -10469,
    -10278, -10087, -9896, -9704, -9512, -9319, -9126, -8933, -8739, -8545, -8351, -8157,
    -7962, -7767, -7571, -7375, -7179, -6983, -6786, -6590, -6393, -6195, -5998, -5800,
    -5602, -5404, -5205, -5007, -4808, -4609, -4410, -4210, -4011, -3811, -3612, -3412,
    -3212, -3012, -2811, -2611, -2410, -2210, -2009, -1809, -1608, -1407, -1206, -1005,
    -804, -603, -402, -201);
  SineTable: ^TSineTable = @Sine;
  { y * 84: a line's offset in the play area's video pages (84 bytes a line in each plane) }
  RowTable: array[0..199] of Word = (
    0, 84, 168, 252, 336, 420, 504, 588, 672, 756,
    840, 924, 1008, 1092, 1176, 1260, 1344, 1428, 1512, 1596,
    1680, 1764, 1848, 1932, 2016, 2100, 2184, 2268, 2352, 2436,
    2520, 2604, 2688, 2772, 2856, 2940, 3024, 3108, 3192, 3276,
    3360, 3444, 3528, 3612, 3696, 3780, 3864, 3948, 4032, 4116,
    4200, 4284, 4368, 4452, 4536, 4620, 4704, 4788, 4872, 4956,
    5040, 5124, 5208, 5292, 5376, 5460, 5544, 5628, 5712, 5796,
    5880, 5964, 6048, 6132, 6216, 6300, 6384, 6468, 6552, 6636,
    6720, 6804, 6888, 6972, 7056, 7140, 7224, 7308, 7392, 7476,
    7560, 7644, 7728, 7812, 7896, 7980, 8064, 8148, 8232, 8316,
    8400, 8484, 8568, 8652, 8736, 8820, 8904, 8988, 9072, 9156,
    9240, 9324, 9408, 9492, 9576, 9660, 9744, 9828, 9912, 9996,
    10080, 10164, 10248, 10332, 10416, 10500, 10584, 10668, 10752, 10836,
    10920, 11004, 11088, 11172, 11256, 11340, 11424, 11508, 11592, 11676,
    11760, 11844, 11928, 12012, 12096, 12180, 12264, 12348, 12432, 12516,
    12600, 12684, 12768, 12852, 12936, 13020, 13104, 13188, 13272, 13356,
    13440, 13524, 13608, 13692, 13776, 13860, 13944, 14028, 14112, 14196,
    14280, 14364, 14448, 14532, 14616, 14700, 14784, 14868, 14952, 15036,
    15120, 15204, 15288, 15372, 15456, 15540, 15624, 15708, 15792, 15876,
    15960, 16044, 16128, 16212, 16296, 16380, 16464, 16548, 16632, 16716);
  ExplosionEffect: Word = $79;        { the effect (an event) explosions leave; a pickup can change it }
  Unread1486: Word = 0;                 { set to 0 at a level's start and in the main menu; written, never read }
  HadError: Boolean = False;            { FatalError stopped the game: the exit handler waits for a key }
  Detail: Word = 2;                     { graphics detail: 0 low, 1 medium, 2 high }
  LoadedLevel: Byte = $50;              { set with LoadedWorld, never read }

const
  LoadedWorld: Byte = $50;              { the world whose planet was last shown }
  ScreenName: String[12] = 'SCREEN-0.LBM';
  FontId: String[19] = 'Digital Dimensions'#26;   { a font file's header (Cutscene) }
  LevelId: String[18] = 'gamepackage v 3.00';  { a level file's header }
  Unread14C6: Word = 0;                 { never used; kept for the exe's layout }
  MaxStepX: Integer = $C;              { the fastest step across, of the player and the view (by difficulty) }
  MaxStepY: Integer = 8;                { the view's fastest step down or up (by difficulty) }
  ErrorText: array[0..12] of String[25] = (
    'Too much sprite mem alloc', 'File not found:', 'Error in script',
    'Error in font', 'Error in sprite', 'Wrong file format', 'Out of memory heap',
    'Too much video mem alloc', 'read error', 'writing error', 'gamelogic',
    'PSM load error', '');
  TextActive: Boolean = True;
const
  VideoMode: Byte = 0;                  { 0 text, 1 mode 13h, 2 unchained (VgaMode) }
const
  FullUnchain: Boolean = False;
const
  QuickModeX: Boolean = False;

var
  PackedSelector: Word;
  ParticleIndex: Integer;
  { the level's map and events, read packed from its file (LoadLevel); EventData has 64 spare bytes after the
    8192 from the file }
  LevelMap: ^TLevelMap;
  EventData: ^TEventData;
  SpawnMarks: Pointer;                  { by tile, the places whose objects are out: 1 out, 2 gone for good }
  BonusGems: Word;                      { gems taken }
  RowShade: array[0..2047] of Byte;     { by line of the level: the colour the tiles' colour $7F takes there }
  TileMasks: array[0..253] of array[0..7] of Byte; { the tiles' masks, 8 bytes each }
  ClearMask: array[0..7] of Byte;       { tile 254's mask: no bit set, nothing solid }
  SolidMask: array[0..7] of Byte;       { tile 255's mask: every bit set, all solid }
  ShapeSprites: array[0..127] of Word;  { bonus: each shape's first sprite; level: a byte per tile (KeepAsIs) }
  TilePtrs: array[0..255] of Pointer;
  CpuName: String[9];
  DrawMap: Pointer;
  Unread8DF4: array[1..4] of Byte;
  FacePics: Pointer;                    { the faces }
  MaskOffset: Word;
  TileSelector: Word;                   { buffer 3's selector (the tiles' pictures); only copied to unused locals }
  BlockSlotUsed: array[0..15] of Byte;  { 1 where a destructible block's slot (tile $F0 + slot) is taken }
  BlockTilePtrs: array[0..15] of Pointer; { each block slot's tile picture, put back when the block goes }
  DrawOffset: Word;                     { where the view starts in the three video pages }
  PageStart: Word;                      { where the page drawn this frame starts in video memory }
  SpriteMasks: array[0..$124] of LongInt; { each sprite's mask, or nil; $100 up are the font's }
  SpritePixels: array[0..$124] of Pointer; { each sprite's pixels as read from its file, or nil }
  Compiled: array[0..$124] of Pointer;  { each sprite's compiled drawing routine, or nil }
  Glyphs: array[0..127] of Pointer;     { the big font's letters, each a routine }
  CharWidths: array[0..$43] of Byte;
  SpriteKinds: array[0..$124] of Word;  { each sprite's form: 0 plain, 1 planes, 3 font, else its video offset }
  Widths: array[0..$125] of Byte;       { each sprite's width; $100 up are the font's }
  Heights: array[0..$125] of Byte;      { each sprite's height }
  SpriteOffsetX: array[0..$125] of Byte; { each sprite's offset across, $FF with $FF in Y for none }
  SpriteOffsetY: array[0..$125] of Byte; { each sprite's offset down, $FF with $FF in X for none }
  PathData: array[0..$FFF] of Word;     { the paths objects follow, $2000 bytes of the level file (ACTORS' Paths);
                                          in the bonus stage, the floor rows' distances }
  PlayerFrame: Word;                    { the player's animation frame }
  ShadeChanged: Boolean;                { the view moved up or down or was redrawn: the row shading is redone }
var
  Gravis: Boolean;                      { a Gravis gamepad: its other buttons }
var
  SkipConfig: Byte;                     { 1 when CONFIG or SETUP is given: the defaults, not CONFIG.000 }
  UnreadC53E: Word;                     { set to 0 when sprites load; written, never read }
  SpriteVideoBytes: Word;               { video memory taken by sprites kept there, never read }
  UnreadC542: Boolean;                  { set to False at start; written, never read }
  ViewPixelX: Word;                     { the view's X in pixels (ViewX times 4 plus the plane) }
  ViewX: Word;                          { the view's left edge, in fours of pixels }
  ViewY: Integer;                       { the view's top line }
  DrawPlane: Word;                      { the plane the view is being drawn into }
  Templates: array[0..$7E] of array[0..31] of Byte;   { the level's objects, $7F of them (TTemplate) }
  ObjectUsed: array[0..47] of Byte;
  Objects: array[0..47] of TObject;
  HitTimers: array[0..47] of Byte;      { 4 when an object is hit, down one a frame: its colour is lifted meanwhile }
  SampleRates: array[1..32] of Word;
  Shots: array[0..15] of TShot;
  Weapons: array[0..31] of TWeapon;     { the level file fills all 32; shots use 0 to 15 }
  Particles: array[0..7] of TParticle;
  { the 16 effects (AddEffect): an event's frames shown once at a place; EffectKind 0 free, bit 7 given to PutSprite }
  EffectX: array[0..15] of Integer;
  EffectY: array[0..15] of Integer;
  EffectKind: array[0..15] of Byte;
  EffectFrame: array[0..15] of Byte;
  SpriteTotal: Word;                    { sprites in SPRITES.nnn (or BONUS.000) }
  FontBase: Word;                       { the first font sprite ($100 in a level); in the bonus, from its file }
  Kills: Word;                          { enemies killed this level }
  TimeAllowed: Word;                    { the level's time at its start, by difficulty }
  WaterViewY: Integer;                  { the view's Y from which the whole view is under water }
  WaterStart: Integer;                  { the water's level at the level's start, back for a new life }
  WaterLevel: Integer;
  WaterBase: Integer;                   { the water's level without the wave, moving toward its target }
  PlayerPixelX: Integer;                { the player's X in pixels (PlayerX times 4 plus the plane) }
  PlayerX: Integer;                     { in fours of pixels }
  PlayerY: Integer;
  FrameCount: Word;
  GameScore: LongInt;                   { the score, in tens }
  BossCountdown: Word;                  { the boss's dying countdown; $FFF6 once it ended }
  BossEnergy: Word;                     { the boss's energy, shown as the bar; 0 for no bar }
  BossIndex: Word;                      { the boss's object }
  BossBarFrame: Byte;                   { the frame of the sprite on the boss's bar, run when it is hit }
var
  BossHasEggs: Boolean;                 { the egg-laying boss has eggs left: a hit does not end it }
  FireFrame: Word;                      { FrameCount when fire was last pressed }
  KillTally: Integer;                   { the tally's kill percentage counted so far }
  ItemTally: Integer;                   { the tally's item percentage counted so far }
  UnreadE1A0: Integer;                  { set to 0 at a level's end; written, never read }
  KillPercent: Integer;                 { enemies killed, in percent of the level's }
  ItemPercent: Integer;                 { items taken, in percent of the level's }
  PerfectBonus: Integer;                { 1000 for each 100 percent, counted into the score }
  TallyFrames: Integer;                 { frames since the tally began }
  TallyTick: Word;                      { counts to 3: the tally steps every third frame }
  TimeBonus: Integer;                   { the time bonus, counted into the score }
  CompiledBytes: LongInt;               { bytes of the compiled sprites, never read }
  SpriteBytes: LongInt;                 { bytes of buffers the sprites take, never read }
  AllocatedBytes: LongInt;              { memory allocated, shown in Kb at start }
  ViewMovedX: Integer;                  { how far the view moved across this frame }
  ViewMovedY: Integer;                  { how far the view moved down this frame }
  ClipRight: Integer;                   { the view's last column, 79 or 80 by the plane }
  ClipEnd: Integer;                     { one past the view's last column }
  MaxHealth: Byte;                      { the health a full bar holds, by difficulty }
  ShownHealth: Integer;                 { the health bar's length shown }
  LivesLeft: Integer;                   { the lives left }
  PlayerHealth: Integer;                { the player's health }
  ItemsTaken: Integer;                  { the counted items picked up this level, for the tally's items percent }
  ItemTotal: Word;                      { the counted items the level holds (its header), for the tally }
  EnemyTotalEasy: Word;                 { the level's enemies on easy (header, -1 read as 100), for the tally }
  EnemyTotalMedium: Word;               { the level's enemies on medium (header, -1 read as 100), for the tally }
  EnemyTotalHard: Word;                 { the level's enemies on hard and turbo (header), for the tally }
  CurrentWorld: Integer;                { the world played: the www of LEVELl.www }
  CurrentLevel: Integer;                { the level of the world played (0 or 1); the panel shows it plus one }
  Episode: Integer;                     { SOUNDS.00n's digit and the high score row; 999 for the bonus rounds }
  PlanetNumber: Integer;                { the planet number the panel shows: one more for each new world }
  RespawnTime: Integer;                 { frames of fade left before the player goes back to the checkpoint }
  OnPlatform: Boolean;                  { the player stands on a platform (an object with Role 6) }
  PlatformEdge: Integer;                { -1 or 1 when the player hangs past the platform's left or right end }
  PlatformObject: Integer;              { the platform object stood on (AddObject also leaves its slot here) }
  PlatformSubStep: Integer;             { a swinging object's change of pixel within its four this frame }
  PlatformStepX: Integer;               { the platform's move across this frame, in pixels }
  PlatformStepY: Integer;               { the platform's move down this frame, carried to the player }
  Gravity: ShortInt;                    { 1 every fourth frame, else 0: added to falling speeds }
  IdleTime: Word;                       { frames since the player last did anything; the idle act at IdleDelay }
  JumpStyle: Word;                      { below 3 the rise is a spin: 1 when sped up, 8 when slow, else random }
  KeyedJump: Boolean;                   { the rise is a jump of the key's: letting go of it cuts it short }
  FacingRight: Boolean;                 { the player faces right }
  KnockedBack: Boolean;                 { the player was hit and is thrown back, out of the keys' control }
  KnockFacingRight: Boolean;            { the player faced right when hit (the thrown-back sprite's side) }
  HurtTime: Word;                       { frames the player blinks after a hit ($79); control back under $3C }
  BirdTrailPos: Word;                   { the bird's place in its ring of 32 past player places, kept at
                                          BufferSelectors[1]:$F000, an x and a y word each }
  BirdX: Integer;                       { the bird's x this frame, where its shots start }
  BirdY: Integer;                       { the bird's y this frame, where its shots start }
  JumpSpeed: Integer;                   { the jump's upward speed left (negative), the player's fall speed }
  PaletteActive: Boolean;
var
  OddFrame: Boolean;                    { flips each frame: the page drawn into, and the half-speed steps }
var
  DyingTime: Byte;                      { frames of dying left ($78); at 0 a life goes }
  InvincibleTime: Integer;              { frames left the player can't be hurt (stars trail behind) }
  InvincibleSound: Integer;             { the effect played when InvincibleTime nears its end }
  BirdState: Integer;                   { $457 while the bird follows; below 0 it flashes and leaves }
  FlyMode: Integer;                     { 0 walking, $457 flying (lost to a hit or pickup), $8AE flying for good }
  PowerUp: Word;                        { $457 while the power-up's two guards circle the player }
  PowerUpSprite: Byte;                  { the power-up's guards' sprite (the level's header) }
var
  SlowMotion: Boolean;
  TallyStage: Integer;                  { 0 playing, 1 view moves to the end, 2 tally counting, 3 tally done }
  DebugOption: Byte;                    { 2 when the command line's debug word was given; written, never read }
var
  Cheated: Byte;                        { a cheat was typed this game (saved; shows the cheat scene at the end) }
var
  KeyboardOn: Boolean;
var
  EffectLevel: Byte;                    { the effects' volume in use (the bars show it) }
  MusicLevel: Byte;                     { the music's volume in use, lowered as a level or bonus stage fades out }
  SparkCount: Word;
  BigFontBytes: LongInt;                { the bytes of the big font's routines }
  CheckpointX: Word;                    { where the player restarts, x in pixels }
  CheckpointY: Word;                    { where the player restarts, y }
  CheckpointViewX: Word;                { the view's x at the checkpoint, in pixels }
  CheckpointViewY: Word;                { the view's y at the checkpoint }
  StartX: Word;                         { where the player starts the level, x (the header's tile times 8) }
  StartY: Word;                         { where the player starts the level, y (the header's tile times 32) }
  JumpPower: Word;                      { a jump's first upward speed (header); some pickups make it stronger }
  FirePressed: Boolean;                 { the fire button (joystick or demo) is down }
  JumpPressed: Boolean;                 { the jump button (joystick or demo) is down }
  SwitchPressed: Boolean;               { the change-weapon button (joystick or demo) was pressed }
  Ammo: array[0..7] of Word;            { the shots left, by weapon }
  NextLevel: Byte;                      { the level played next (header, or a warp's) }
  NextWorld: Byte;                      { the world played next (header, or a warp's); $63 with $63 ends it }
  Windows: Boolean;                     { the game runs under Windows (a warning at start) }
var
  Debug: Boolean;
  LastSpriteSpark: Integer;             { the frame's last spark that is a sprite; the text's sparks follow }
  SpriteBuf: Word;                      { the buffer sprites go into (BufferSelectors' index), at SpriteSeg:SpriteOfs }
  SpriteOfs: Word;
  SpriteSeg: Word;
  BirdWeapon: Byte;                     { the kind of shot the bird fires (the level's header) }
  PlayerSprite: Byte;                   { the player's sprite this frame (first what he does, then its sprite) }
  PlayerSet: array[0..$57] of Byte;     { the player's sprites and shot places in use: one of PlayerSets }
  PlayerSets: array[0..351] of Byte;    { the level's four sets of the player's sprites, $58 bytes each }
  IdleDelay: Word;                      { frames standing idle before the idle act (the level's header) }
  StarEvent: Byte;                      { the event whose sprites are the stars and a hit boss's sparks }
var
  BossBarSprite: Byte;                  { the boss's energy bar's sprite (the level's header) }
  UnreadE411: Byte;                     { a header byte; written, never read }
  UnreadE412: Byte;                     { a header byte; written, never read }
var
  RapidFire: Byte;                      { holding fire repeats the shot (the rapid-fire pickup or a cheat) }
  FireDelay: Word;                      { frames between repeated shots with RapidFire ($F down to 6) }
  SpeedTime: Integer;                   { frames of the speed power-up left; -$600 for good (cheat) }
  LevelExit: Byte;                      { how the level ended: 1 quit, 2 done, 5 warp, 6 cheat, 9 to the bonus }
var
  Difficulty: Byte;                     { 0 easy, 1 medium, 2 hard, 3 turbo }
var
  Ducking: Boolean;                     { the player ducks (down on the ground) }
var
  UnreadE420: array[1..2] of Byte;
  BirdHasTarget: Boolean;               { an enemy is in front of the bird, so it fires }
  BirdShotFrame: Word;                  { the frame the bird last fired at (it fires every 16 frames at most) }
  JustHit: Boolean;                     { the player was hit this frame: no second hit, the sprite flashes }
var
  LevelKind: Byte;                      { header: picks the edge drawers, the row shading and the colour cycling }
  LevelStyle: Byte;                     { header: 1 a sprite atop the view; 3 or 4 another view; 2 nothing reads }
  CycleSprite: Byte;                    { header: the first of four sprites shown in turn (objects $2A, $2B) }
var
  ArmedWeapon: Byte;                    { the weapon the player fires (Ammo's index) }
var
  RestartRed: Byte;                     { header: 1 when a new life fades in from red, not from black }
var
  OnChain: Boolean;                     { the player stands on a chain's link this frame }
  Feeling: Boolean;                     { the player is in a pushing tile (template Role $1C or $20, Kind $25 or $26) }
  FeelTile: Word;                       { the template of the tile the player is in }
  FeelPushX: Integer;                   { that tile's push across (its Dir) }
  FeelPushY: Integer;                   { that tile's push down, negative upward }
  FeelFrame: Word;                      { the frame the player entered it: its sound repeats every 32 frames }
  FeelFixed: Word;                      { nonzero: the tile sets the player's speed outright }
  JumpEffect: Byte;                     { header: the sound of a jump }
  HurtEffect: Byte;                     { header: the sound when the player is hurt or bumps the ceiling }
  IdleEffect: Byte;                     { header: the sound when the player has stood still long enough }
  UnreadE43F: Byte;                     { header: a sound number never played }
  PushEffect: Byte;                     { header: the sound of pushing against a wall }
  TallyEffect: Byte;                    { header: the sound of the tally counting }
  TallyEndEffect: Byte;                 { header: the sound when the tally ends }
  UnreadE443: Byte;                     { header: a sound number never played }
  BirdLostEffect: Byte;                 { header: the sound when a hit takes the bird away }
  BonusEffect: Byte;                    { header: the sound of the bonus being found (and when it is taken) }
  UnreadE446: Byte;                     { header: a sound number never played }
  UnreadE447: Byte;                     { header: a sound number never played }
  BonusFound: Boolean;                  { the bonus item was picked up: the bonus stage follows the tally }
  BonusLevel: Word;                     { the bonus stage's number (BONUSMAP.0nn); $FFFF: a level, not a bonus }
  StartInBonus: Byte;                   { 1 when the command line asked for a bonus stage first }
var
  LastWeapon: Byte;                     { the weapon last frame; read only to be brought up to date }
var
  ShownFace: Byte;                      { the face shown (by weapon); above $F1 static counting down }
  FaceStep: Integer;                    { the face's scroll: below $1A while a new face scrolls in; -1 starts static }
  GuardSprite: Byte;                    { header: the guards' sprite }
  GuardCount: Integer;                  { the guards circling the player, 0 to 4: each hit takes one }
  UnreadE458: array[1..2] of Byte;
  ShownLives: Word;                     { the lives shown }
  ShownScore: LongInt;
  ShownTime: Word;                      { the time shown }
  EndViewX: Integer;                    { where the view moves across at the level's end, in pixels }
  EndViewY: Integer;                    { where the view moves down at the level's end }
  ShakeTime: Word;                      { the view shakes while this counts down (every 4 frames) }
  ShakeX: Integer;                      { the view's shake across, easing back to 0 }
  ShakeY: Integer;                      { the view's shake down, easing back to 0 }
  PlayerSpeedX: Integer;                { the player's speed across, negative to the left }
  PlayerSpeedY: Integer;                { the player's speed down, negative upward }
  BubbleLeft: Byte;                     { header: the bubble's sprite facing left (FlyMode $457) }
  BubbleRight: Byte;                    { header: the bubble's sprite facing right }
  BirdLeft: Byte;                       { header: the bird's sprite facing left; its shot's place too }
  BirdRight: Byte;                      { header: the bird's sprite facing right; its shot's place too }
  UnreadE474: Byte;                     { a header byte; written, never read }
var
  FourthWeaponKind: Byte;               { header: the kind of shot weapon 4 fires in this level }
var
  Icy: Byte;                            { header: 1 when the ground is slippery: slow to start, turn and stop }
var
  SongTempo: Byte;                      { the song's normal speed ($7D), given to SetTempo }
var
  FastTempo: Byte;                      { the song's speed while the speed-up lasts ($A0) }
  UnreadE47E: array[0..$1F] of Byte;    { 32 bytes of the level file; written, never read }
  ScrollLeft: procedure;                { draw the edge the view moved to }
  ScrollRight: procedure;
  ScrollUp: procedure;
  ScrollDown: procedure;
  ObjectCount: Word;                    { the objects in use last frame: fewer kept off-screen when many }
  ObjectsCounted: Integer;              { the objects in use, counted during this frame }
  SampleNames: array[1..32] of String[8];
  LevelSong: String[12];                { the level's or bonus stage's song file }
  StartScene: String[12];               { the cutscene before the level }
  UnreadE5EE: Word;                     { a word of the level file; written, never read }
  UnreadE5F0: Byte;                     { a byte of the level file; written, never read }
var
  UnreadE5F2: array[1..10] of Byte;
  EndScene: String[12];                 { the cutscene after the level (and before its bonus stage) }
  CodeSelectors: array[0..20] of Word;  { BufferSelectors' blocks as code aliases, 1 to 20 used }
  PlanetName: String[17];               { the planet's name, from PLANET.0nn }
  Version: String[5];                   { header: the BLOCKS file's extension; '999' (or '9.999') the world's own }
  ReadId: String[20];                   { the level file's header as read, checked against LevelId }
  StarSprite: Word;                     { low byte: the stars' first sprite (GAME's StarSpriteLo) }
  UnreadE664: Word;                     { never used; kept for the exe's layout }
  Ending: Byte;                         { nonzero once a level or bonus stage ends: counts up each frame to the exit }
  UnreadE667: Byte;                     { never used; kept for the exe's layout }
  Snowing: Boolean;                     { the menu's snow falls }
  UnreadE669: Byte;                     { never used; kept for the exe's layout }
  Sparks: array[0..127] of TSpark;      { the bonus stage lays its own 128 over them (BonusSparks) }
  LastSaved0: Integer;                  { the last box saved under page 0's sprites, -1 none }
  LastSaved1: Integer;                  { the last box saved under page 1's sprites, -1 none }
  Saved: array[0..255] of TSaved;       { by OddFrame: the frames' 128 each }

function SineScale(Value, Angle: Integer): Integer;
function CosineScale(Value, Angle: Integer): Integer;
procedure FatalError(Kind: Word; Name: String);
procedure WriteData(var F: File; var Buffer; Size: Word);
procedure ReadData(var F: File; var Buffer; Size: Word);
procedure SeekData(var F: File; Position: LongInt);
procedure OpenData(Name: String; var F: File);
function DataExists(const Name: String): Boolean;

implementation

uses Dos, VgaMode;

{ 6:39F0. Value * Sin(Angle), Angle in 1024ths of a turn: the high word of 2 * Value * Sine[Angle]. }
function SineScale(Value, Angle: Integer): Integer; assembler;
asm
  mov ax,Value
  add ax,ax
  les di,SineTable
  mov bx,Angle
  and bx,$3FF
  add bx,bx
  mov bx,es:[bx+di]
  imul bx
  mov ax,dx
end;

{ 6:3A10. Value * Cos(Angle) near enough: Sine a quarter turn on, less one step ($FF, not $100). }
function CosineScale(Value, Angle: Integer): Integer; assembler;
asm
  mov ax,Value
  add ax,ax
  les di,SineTable
  mov bx,Angle
  add bx,$FF
  and bx,$3FF
  add bx,bx
  mov bx,es:[bx+di]
  imul bx
  mov ax,dx
end;

{ 6:3A7C. The program's one fatal-error routine, for memory and the game's own faults as well as the disk: text
  mode, the message (ErrorText[Kind] and Name; past 12 Name alone), then a halt unless the program is already
  ending. }
procedure FatalError(Kind: Word; Name: String);
begin
  RestoreText;
  WriteLn('Fatal error. Game halted.');
  if Kind <= 12 then
    WriteLn(ErrorText[Kind] + ' ' + Name)
  else
    WriteLn(Name);
  WriteLn('Please run HELPME.EXE for more information.');
  if ExitCode = 0 then begin
    HadError := True;
    Halt(1)
  end
end;

{ 6:3B3B. A write error (9) when not all was written. }
procedure WriteData(var F: File; var Buffer; Size: Word);
var
  Written: Word;
begin
  BlockWrite(F, Buffer, Size, Written);
  if (Size <> Written) or (IOResult <> 0) then
    FatalError(9, '')
end;

{ 6:3B77. A read error (8) naming the file when not all was read. }
procedure ReadData(var F: File; var Buffer; Size: Word);
var
  Got: Word;
begin
  BlockRead(F, Buffer, Size, Got);
  if (Size <> Got) or (IOResult <> 0) then
    FatalError(8, Copy(FileRec(F).Name, 1, 12))
end;

{ 6:3BD3. A read error (8) naming the file when the seek fails. }
procedure SeekData(var F: File; Position: LongInt);
begin
  Seek(F, Position);
  if IOResult <> 0 then
    FatalError(8, Copy(FileRec(F).Name, 1, 12))
end;

{ 6:3C20. Opens Name to read; error 1 when it is missing or empty. }
procedure OpenData(Name: String; var F: File);
begin
  Assign(F, Name);
  FileMode := 0;
  Reset(F, 1);
  if (IOResult <> 0) or (FileSize(F) = 0) then
    FatalError(1, Name)
end;

{ 6:3C84. Name can be opened. }
function DataExists(const Name: String): Boolean;
var
  F: File;
begin
  Assign(F, Name);
  FileMode := 0;
  Reset(F, 1);
  Close(F);
  DataExists := (IOResult = 0) and (Name <> '')
end;

{ 6:3CD7. The level's buffers. }
begin
  New(LevelMap);
  DrawMap := @LevelMap^;
  New(EventData);
  MaskOffset := Ofs(TileMasks);
  AllocatedBytes := $A000;
  FillChar(PlayerSets, SizeOf(PlayerSets), 0);
  UnreadC542 := False
end.
