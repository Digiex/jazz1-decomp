{ Actors: Jazz Jackrabbit 1.3's objects at work in a level: the end of a level, the chains, the objects' moves
(JAZZ.EXE, 8:0002-6CCB). Reconstructed from the executable's code. }
unit Actors;
{$F+,G+,S-,R-,I-,V-}
interface

procedure EndLevel(Y, X: Integer);
procedure AddChain(N: Integer);
procedure ClearObjects;
procedure MoveObjects;

implementation

uses Sprites, JazzData, JazzSfx, JazzVga, JazzPlay, Keyboard, JazzTile, Level;

var
  Events: ^TEventList absolute EventData;
  { Templ[Slot]: an object's template, by its Slot. A level's own objects hold their template's number in
    Slot, but AddObject and PlaceObject put the object's index (0 to $2F) there, so for an object they made
    Templ[Slot] is whichever template has the object's number, as in the exe. }
  Templ: array[0..$7E] of TTemplate absolute Templates;
  Paths: array[0..15, 0..255] of Word absolute PathData;   { the paths objects follow: [0] the length; from [2]
    each step's X and Y offsets (high and low bytes) }

{ 8:0002. The level is done: the view moves to (X, Y) and the tally's percentages are worked out. }
procedure EndLevel(Y, X: Integer);
begin
  if SoundOn and not SpeakerOnly then
    PaletteActive := True;
  EndViewY := Y;
  EndViewX := X;
  if EndViewY < 0 then
    EndViewY := 0;
  if EndViewX < 0 then
    EndViewX := 0;
  TallyStage := 1;
  TallyFrames := 0;
  KillTally := 0;
  ItemTally := 0;
  UnreadE1A0 := 0;  { read by nothing }
  KillPercent := 0;
  if Kills > 0 then
    case Difficulty of
      0: if Integer(EnemyTotalEasy) > 0 then
           KillPercent := Kills * 100 div Integer(EnemyTotalEasy);
      1: if Integer(EnemyTotalMedium) > 0 then
           KillPercent := Kills * 100 div Integer(EnemyTotalMedium);
    else
      if Integer(EnemyTotalHard) > 0 then
        KillPercent := Kills * 100 div Integer(EnemyTotalHard)
    end;
  if Integer(ItemTotal) > 0 then
    ItemPercent := ItemsTaken * 100 div Integer(ItemTotal)
  else
    ItemPercent := 0;
  PerfectBonus := 0;
  if KillPercent >= 100 then
  begin
    Inc(PerfectBonus, 1000);
    KillPercent := 100
  end;
  if ItemPercent >= 100 then
  begin
    Inc(PerfectBonus, 1000);
    ItemPercent := 100
  end;
  if TimeLeft > $21C then
    TimeBonus := 1000
  else
    TimeBonus := TimeLeft div 60 * 100
end;

{ 8:0134. Object N becomes a chain: the first free of the four, its links hanging in a curve. }
procedure AddChain(N: Integer);
var
  Y, Angle, Step, K: Integer;
begin
  K := 0;
  while Chains[K].Used and (K < 3) do
    Inc(K);
  with Chains[K] do
    with Objects[N] do
    begin
      Role := 6;
      ParamF := K;
      ChainSprite := Events^[Sprite].EParts[0];
      Gap := ParamC;
      Height := Heights[ChainSprite];
      Used := True;
      ChainX := NowX;
      ChainY := NowY;
      Sag := 0;
      Count := ParamA - 1;
      if Count > $1F then
        Count := $1F;
      Step := $200 div Count;
      Angle := 0;
      Y := NowY;
      for K := 0 to Count do
        with Links[K] do
        begin
          LinkY := Y;
          LinkLow := SineScale(ParamB, Angle) + LinkY;
          Inc(Angle, Step)
        end
    end
end;

{ 8:0285. Frees object N's chain. }
procedure FreeChain(N: Integer); near;
begin
  Chains[Objects[N].ParamF].Used := False
end;

{ 8:029F. Object N's chain: the player standing on a link pushes it down and the rest follow in a curve; drawn as
  sparks. }
procedure MoveChain(N: Integer); near;
var
  Angle, Step, X, I, Span, Depth: Integer;
  Touched: Boolean;
begin
  with Chains[Objects[N].ParamF] do
  begin
    Touched := False;
    X := ChainX;
    for I := 1 to Count do
      with Links[I] do
      begin
        if (PlayerX <= X) and (PlayerX + 8 > X) and (PlayerY + $1F > LinkY) and (PlayerY + $1F <= Height + LinkY) then
        begin
          Sag := I;
          Touched := True;
          PlayerSpeedY := 0;
          Inc(LinkY);
          if LinkY > LinkLow then
            LinkY := LinkLow;
          PlayerY := Links[I].LinkY - $1E;
          OnChain := True;
          Break
        end;
        Inc(X, Gap)
      end;
    if OddFrame and not Touched then
      with Links[Sag] do
        if LinkY > ChainY then
          Dec(LinkY)
        else
          Sag := 0;
    if Sag > 0 then
    begin
      Span := Sag;
      Depth := Links[Sag].LinkY - ChainY;
      Step := $100 div Span;
      Angle := 0;
      for I := 0 to Sag - 1 do
        with Links[I] do
        begin
          LinkY := ChainY + SineScale(Depth, Angle);
          Inc(Angle, Step)
        end;
      Span := Count - Sag + 1;
      Step := $100 div Span;
      for I := Sag + 1 to Count do
        Links[I].LinkY := ChainY - SineScale(Depth, (I - Count) * Step)
    end;
    X := ChainX;
    for I := 0 to Count do
      with Links[I] do
        with Sparks[SparkCount] do
        begin
          SKind := ChainSprite;
          SX := X;
          SY := LinkY;
          SColor := ObjectColor;
          Inc(SparkCount);
          Inc(X, Gap)
        end
  end
end;

{ 8:059B. Object N goes round where it was placed: ParamA and ParamB the sizes across and down, ParamC and ParamD
  the speeds, ParamE and ParamF the start (the template's Dir below 0: the other way round); drawn as a spark. In
  this and the three below, ObjFrame is the pixel within the four and BurstLeft keeps last frame's. }
procedure GoRound(N: Integer); near;
var
  E, OldX, DY, DX, Unused, BaseX, BaseY: Integer;
begin
  with Objects[N] do
  begin
    if Templ[Objects[N].Slot].Dir < 0 then
    begin
      DX := SineScale(ParamA, -FrameCount * ParamC + ParamE * 4);
      DY := CosineScale(ParamB, -FrameCount * ParamD + ParamF * 4)
    end
    else
    begin
      DX := SineScale(ParamA, ParamC * FrameCount + ParamE * 4);
      DY := CosineScale(ParamB, ParamD * FrameCount + ParamF * 4)
    end;
    BaseX := ObjX;
    BaseY := ObjY;
    if DX < 0 then
    begin
      ObjFrame := 3 - -DX and 3;
      Dec(DX, 4)
    end
    else
      ObjFrame := DX and 3;
    PlatformSubStep := ObjFrame - BurstLeft;
    BurstLeft := ObjFrame;
    OldX := NowX;
    NowX := DX div 4 + BaseX;
    NowY := BaseY + DY;
    if Integer(NowX) > OldX then
    begin
      Dir := 1;
      E := SpriteRight
    end
    else
    begin
      Dir := -1;
      E := Sprite
    end;
    with Sparks[SparkCount] do
    begin
      SKind := Events^[E].EParts[0];
      SX := ShortInt(Events^[E].EPartX[0]) + Integer(NowX);
      SY := ShortInt(Events^[E].EPartY[0]) + Integer(NowY);
      SMode := ObjFrame;
      SColor := ObjectColor
    end;
    Inc(SparkCount);
    ObjectDrawn := 1
  end
end;

{ 8:07D9. Object N swings to and fro below where it hangs (a pendulum), ParamA and ParamB out, at the template's
  Dir + 1; drawn as a spark. }
procedure Swing(N: Integer); near;
var
  E, OldX, Unused1, DX, Angle, Unused2, Unused3, Unused4, BaseX, BaseY, Unused5: Integer;
begin
  with Objects[N] do
  begin
    Angle := SineScale($100, FrameCount * (Templ[Objects[N].Slot].Dir + 1) + ParamE * 4);
    BaseX := ObjX;
    BaseY := ObjY;
    DX := SineScale(ParamA, Angle);
    if DX < 0 then
    begin
      ObjFrame := 3 - -DX and 3;
      Dec(DX, 4)
    end
    else
      ObjFrame := DX and 3;
    PlatformSubStep := ObjFrame - BurstLeft;
    BurstLeft := ObjFrame;
    OldX := NowX;
    NowX := DX div 4 + BaseX;
    NowY := CosineScale(ParamB, Angle) + BaseY;
    if Integer(NowX) > OldX then
    begin
      Dir := 1;
      E := SpriteRight
    end
    else
    begin
      Dir := -1;
      E := Sprite
    end;
    with Sparks[SparkCount] do
    begin
      SKind := Events^[E].EParts[0];
      SX := ShortInt(Events^[E].EPartX[0]) + Integer(NowX);
      SY := ShortInt(Events^[E].EPartY[0]) + Integer(NowY);
      SMode := ObjFrame;
      SColor := ObjectColor
    end;
    Inc(SparkCount);
    ObjectDrawn := 1
  end
end;

{ 8:0987. Object N goes round where it was placed at the end of a line of sparks: the hub sprite ParamA, then
  ParamC of sprite ParamB, ParamD apart. }
procedure Wheel(N: Integer); near;
var
  E, OldX, Unused, DX, Angle, I, Radius: Integer;
begin
  with Objects[N] do
  begin
    Angle := FrameCount * (Templ[Objects[N].Slot].Dir + 1) + ParamE * 4;
    with Sparks[SparkCount] do
    begin
      SKind := ParamA;
      SX := ObjX;
      SY := ObjY;
      SColor := ObjectColor
    end;
    Inc(SparkCount);
    Radius := ParamD;
    for I := 1 to ParamC do
    begin
      with Sparks[SparkCount] do
      begin
        DX := SineScale(Radius, Angle);
        SKind := ParamB;
        SColor := ObjectColor;
        if DX < 0 then
        begin
          SMode := 3 - -DX and 3;
          Dec(DX, 4)
        end
        else
          SMode := DX and 3;
        SX := ObjX + DX div 4;
        SY := ObjY + CosineScale(Radius, Angle)
      end;
      Inc(SparkCount);
      Inc(Radius, ParamD)
    end;
    DX := SineScale(Radius, Angle);
    if DX < 0 then
    begin
      ObjFrame := 3 - -DX and 3;
      Dec(DX, 4)
    end
    else
      ObjFrame := DX and 3;
    PlatformSubStep := ObjFrame - BurstLeft;
    BurstLeft := ObjFrame;
    OldX := NowX;
    NowX := ObjX + DX div 4;
    NowY := ObjY + CosineScale(Radius, Angle);
    if Integer(NowX) > OldX then
    begin
      Dir := 1;
      E := SpriteRight
    end
    else
    begin
      Dir := -1;
      E := Sprite
    end;
    with Sparks[SparkCount] do
    begin
      SKind := Events^[E].EParts[0];
      SX := ShortInt(Events^[E].EPartX[0]) + Integer(NowX);
      SY := ShortInt(Events^[E].EPartY[0]) + Integer(NowY);
      SMode := ObjFrame;
      SColor := ObjectColor
    end;
    Inc(SparkCount);
    ObjectDrawn := 1
  end
end;

{ 8:0C60. Object N swings at the end of a line of sparks (a swinging ball on a chain): ParamC sparks ParamD
  apart. }
procedure SwingWheel(N: Integer); near;
var
  E, OldX, Unused, DX, Angle, LastX, LastY, I, BaseX, BaseY, Radius: Integer;
begin
  with Objects[N] do
  begin
    Angle := FrameCount * (Templ[Objects[N].Slot].Dir + 1) + ParamE * 4;
    Angle := SineScale($100, Angle);
    BaseX := ObjX;
    BaseY := ObjY;
    with Sparks[SparkCount] do
    begin
      SKind := ParamA;
      SX := BaseX;
      SY := BaseY;
      SColor := ObjectColor
    end;
    Inc(SparkCount);
    Radius := ParamD;
    for I := 1 to ParamC do
    begin
      with Sparks[SparkCount] do
      begin
        DX := SineScale(Radius, Angle);
        SKind := ParamB;
        SColor := ObjectColor;
        if DX < 0 then
        begin
          SMode := 3 - -DX and 3;
          Dec(DX, 4)
        end
        else
          SMode := DX and 3;
        SX := DX div 4 + BaseX;
        SY := CosineScale(Radius, Angle) + BaseY
      end;
      Inc(SparkCount);
      Inc(Radius, ParamD)
    end;
    LastX := NowX;
    LastY := NowY;
    DX := SineScale(Radius, Angle);
    if DX < 0 then
    begin
      ObjFrame := 3 - -DX and 3;
      Dec(DX, 4)
    end
    else
      ObjFrame := DX and 3;
    PlatformSubStep := ObjFrame - BurstLeft;
    BurstLeft := ObjFrame;
    OldX := NowX;
    ObjectDrawn := 1;
    NowX := DX div 4 + BaseX;
    NowY := CosineScale(Radius, Angle) + BaseY;
    if Integer(NowX) > OldX then
    begin
      Dir := 1;
      E := SpriteRight
    end
    else
    begin
      Dir := -1;
      E := Sprite
    end;
    with Sparks[SparkCount] do
    begin
      SKind := Events^[E].EParts[0];
      SX := ShortInt(Events^[E].EPartX[0]) + Integer(NowX);
      SY := ShortInt(Events^[E].EPartY[0]) + Integer(NowY);
      SMode := ObjFrame;
      SColor := ObjectColor
    end;
    Inc(SparkCount)
  end
end;

{ 8:0F25. Object N follows path ParamA, a step every Pacing[$0F] frames, with a train behind it ParamE steps
  apart: ParamB of sprite ParamD, and one of sprite ParamC at the end. }
procedure FollowPath(N: Integer); near;
var
  Unused, BaseX, BaseY, K, I, LastX, LastY: Integer;
begin
  with Objects[N] do
  begin
    if Pacing[$10] > Pacing[$0F] then
    begin
      Pacing[$10] := 0;
      Inc(ParamF);
      if ParamF >= Paths[ParamA][0] then
        ParamF := 2
    end;
    BaseX := ObjX;
    BaseY := ObjY;
    K := ParamF - (ParamB + 2) * ParamE;
    if K < 0 then
      K := Paths[ParamA][0] + K;
    if K < 2 then
      K := 2;
    PutSprite(ParamC, ShortInt(Paths[ParamA][K] shr 8) + BaseX, ShortInt(Paths[ParamA][K] and $FF) + BaseY, ObjFrame,
      0, ObjectColor);
    for I := ParamB downto 1 do
    begin
      K := ParamF - (I + 1) * ParamE;
      if K < 0 then
        K := Paths[ParamA][0] + K;
      if K < 2 then
        K := 2;
      PutSprite(ParamD, ShortInt(Paths[ParamA][K] shr 8) + BaseX, ShortInt(Paths[ParamA][K] and $FF) + BaseY,
        ObjFrame, 0, ObjectColor)
    end;
    LastX := NowX;
    LastY := NowY;
    NowX := ShortInt(Paths[ParamA][ParamF] shr 8) + BaseX;
    NowY := ShortInt(Paths[ParamA][ParamF] and $FF) + BaseY;
    if Integer(NowX) > LastX then
      Dir := 1
    else if Integer(NowX) < LastX then
      Dir := -1
  end
end;

{ 8:118B. Object N (W its sprite): while it has more than half its energy it flies a figure of eight; then it
  takes its second look (BurstLeft and BurstRight, here sprites), dropping a part, and walks to and fro, falling and
  bouncing. Landing on row 14 where the tile is not yet 5, it bobs for 20 frames, then makes it 5 with a burst of
  particles. }
procedure Plunge(N, W, Unused: Integer); near;
var
  DX, DY, Off: Integer;
begin
  with Objects[N] do
    if Energy > Templ[Slot].Energy div 2 then
    begin
      DX := CosineScale(ParamA, ParamC * 4);
      DY := SineScale(ParamB, ParamC * 8);
      Inc(ParamC);
      NowX := ObjX + DX;
      NowY := ObjY + DY;
      if ParamC < $80 then
        Dir := -1
      else
        Dir := 1
    end
    else
    begin
      if BurstLeft and $7F <> Sprite then
      begin
        if Dir < 0 then
          AddParticle3(ShortInt(Events^[Sprite].ENextX) + Integer(NowX),
            ShortInt(Events^[Sprite].ENextY) + Integer(NowY), -1, 1, Events^[Sprite].ENext)
        else
          AddParticle3(ShortInt(Events^[SpriteRight].ENextX) + Integer(NowX),
            ShortInt(Events^[SpriteRight].ENextY) + Integer(NowY), 1, 1, Events^[SpriteRight].ENext);
        Sprite := BurstLeft and $7F;
        FireSprites[$1E] := BurstLeft and $7F;
        SpriteRight := BurstRight and $7F;
        FireSprites[$1F] := BurstRight and $7F
      end;
      if ParamF = 0 then
      begin
        if Dir = -1 then
        begin
          Dec(NowX);
          if not MaskClear(NowX, NowY + $A) then
            Dir := 1
        end
        else
        begin
          Inc(NowX);
          if not MaskClear(Widths[W] + NowX, NowY + $A) then
            Dir := -1
        end;
        Pacing[$0E] := 0;
        Inc(NowY, ShortInt(ParamE));
        if (FrameCount and 3 = 0) and (ShortInt(ParamE) < 7) then
          Inc(ParamE);
        if Integer(NowY) >= $1A2 then
        begin
          if Dir < 0 then
            Off := 7
          else
            Off := $D;
          if TLevelBytes(LevelMap^)[(Integer(NowX) + Off) shr 3, $E, 0] <> 5 then
            ParamF := 1;
          ParamE := $F9
        end
      end
      else
      begin
        Inc(ParamF);
        Pacing[$0E] := 0;
        if ParamF > $14 then
        begin
          if Dir < 0 then
            Off := 7
          else
            Off := $D;
          TLevelWords(LevelMap^)[(Integer(NowX) + Off) shr 3, $E] := 5;
          with Sparks[SparkCount] do
          begin
            SKind := 5;
            SX := (Integer(NowX) + Off) shr 3 shl 3;
            SY := $1C0;
            SMode := $FC
          end;
          Inc(SparkCount);
          for ParticleIndex := 0 to 7 do
            AddParticle1(Integer(NowX) + Off + Random(5), Integer(NowY) + $1E + Random($14), Random(4) + -1,
              Random($10) + -8, Events^[$2C].EParts[ParticleIndex]);
          ParamF := 0;
          Dec(NowY, 8)
        end
        else
        begin
          ParticleIndex := FrameCount and 3 shr 1;  { the shared particle index, used here as a scratch }
          if ParticleIndex = 0 then
            Dec(NowY)
          else
            Inc(NowY)
        end
      end
    end
end;

{ 8:1554. Object N (a boss): three loops of a figure of eight round where it was placed (ParamD 0 to 2); it walks
  toward the player's column twice (ParamD 4 and 5), stands facing the player while it fires (6 to 9), walks back
  (ParamD $A) and starts again. }
procedure Boss(N: Integer); near;
var
  OldX, OldY, Unused, DX, DY, Off: Integer;
begin
  with Objects[N] do
    if ParamD < 3 then
    begin
      Pacing[$0E] := 0;
      if CosineScale($80, ParamC * 4 + $100) > 0 then
        Dir := 1
      else
        Dir := -1;
      DX := SineScale($50, ParamC * 4 + $100);
      DY := $14 - SineScale($28, ParamC * 8 + $300);
      Inc(ParamC);
      if ParamC and $7F = 0 then
        Inc(ParamD);
      NowX := ObjX + DX;
      NowY := ObjY + DY
    end
    else
    begin
      if ParamD = 3 then
      begin
        ParamC := 0;
        ParamD := 4
      end;
      if (ParamC = 0) and ((ParamD = 4) or (ParamD = 5)) then
      begin
        ParamC := 0;
        ParamE := (PlayerPixelX + $10) shr 5
      end;
      if (ParamC = 0) and (ParamD = $A) then
      begin
        DX := $50;
        ParamE := (ObjX + DX) shr 3
      end;
      if ParamD in [4..5, $A] then
      begin
        Pacing[$0E] := 1;
        OldX := NowX;
        OldY := NowY;
        if ParamC < $80 then
        begin
          NowX := Integer(NowX) - (Integer(NowX) - ParamE * 8) * ParamC div $80;
          if Integer(NowX) < OldX then
          begin
            Dir := -1;
            Off := 0
          end
          else
          begin
            if Integer(NowX) > OldX then
              Dir := 1;
            Off := $E
          end;
          if not MaskClear(Integer(NowX) + Off, NowY + $14) and
            not MaskClear(Integer(NowX) + Off, NowY + $28) then
            ParamC := $80
          else
            Inc(ParamC)
        end;
        if ParamC > $7F then
        begin
          ParamC := 0;
          Inc(ParamD);
          if ParamD > $A then
            ParamD := 0;
          if ParamD = 6 then
            Pacing[$0E] := Pacing[$0D] - 1
        end
      end
      else
      begin
        if PlayerX < Integer(NowX) then
          Dir := -1
        else
          Dir := 1;
        if Pacing[$0E] = 0 then
          Inc(ParamD)
      end
    end
end;

{ 8:17DB. Object N (a boss drawn in Color), ParamF the stage and ParamE its time: walks left, leaps to the left
  edge and back (each landing shakes the view), stamps and stands drawing a player low enough toward it, then walks
  back to its place. }
procedure Stomper(N: Integer; Color: Word); near;
var
  Spr: Integer;
begin
  Spr := 0;
  with Objects[N] do
  begin
    FrameTicks := 0;
    case ParamF of
      0:
        begin
          if ParamE = 0 then
          begin
            ParamE := 1;
            NowX := ObjX;
            NowY := ObjY + $20 - ShortInt(Events^[1].EHeight);
            Dir := -1
          end;
          Dec(NowX);
          if FrameCount mod 5 = 0 then
            Inc(ObjFrame);
          Spr := 1;
          if Integer(NowX) < $28 then
          begin
            ParamE := 0;
            ParamF := 1
          end
        end;
      1:
        begin
          if ParamE = 0 then
          begin
            ParamD := $F7;
            Dir := -1
          end;
          if Dir = -1 then
          begin
            Inc(NowY, ShortInt(ParamD));
            if Integer(NowX) > 0 then
              Dec(NowX);
            if ParamE and 3 = 0 then
              Inc(ParamD);
            if ShortInt(ParamD) < 0 then
            begin
              Spr := $C;
              ObjFrame := 0
            end
            else
            begin
              Spr := $C;
              ObjFrame := 1
            end
          end;
          if (NowX = 0) and not MaskClear(NowX, ShortInt(Events^[$C].EHeight) + Integer(NowY)) then
          begin
            if Dir = -1 then
              ParamC := 5;
            Dir := 1;
            Spr := 4;
            ObjFrame := 0
          end
          else
            Pacing[$0E] := 0;
          Inc(ParamE);
          if ParamE > $C8 then
          begin
            ParamE := 0;
            ParamF := 2
          end
        end;
      2:
        begin
          if ParamE = 0 then
            ParamD := $FD;
          Pacing[$0E] := 0;
          Inc(NowY, ShortInt(ParamD));
          if Integer(NowX) < $50 then
            Inc(NowX);
          if ParamE and 3 = 0 then
            Inc(ParamD);
          if ShortInt(ParamD) < 0 then
          begin
            Spr := $C;
            ObjFrame := 0
          end
          else
          begin
            Spr := $D;
            ObjFrame := 1
          end;
          if (Integer(NowY) > ObjY - $64) and not MaskClear(NowX, ShortInt(Events^[$D].EHeight) + Integer(NowY)) then
          begin
            ParamE := $C8;
            ParamC := 4
          end;
          Inc(ParamE);
          if ParamE > $C8 then
          begin
            ParamE := 0;
            ParamF := 3
          end
        end;
      3:
        begin
          if ParamE < 4 then
            ShakeY := Random($14) + -$A;
          NowY := ObjY + $20 - ShortInt(Events^[1].EHeight);
          if Integer(NowX) + 8 < PlayerX then
          begin
            Dir := 1;
            Spr := $11;
            ObjFrame := 0;
            if PlayerY > ObjY - $20 then
              if PlayerSpeedX < -2 then
                Inc(PlayerSpeedX)
              else if PlayerSpeedX > -2 then
                Dec(PlayerSpeedX)
          end
          else
          begin
            Dir := -1;
            Spr := $10;
            ObjFrame := 0;
            if (PlayerY > ObjY - $20) and (PlayerX < Integer(NowX)) then
              if PlayerSpeedX < 2 then
                Inc(PlayerSpeedX)
              else if PlayerSpeedX > 2 then
                Dec(PlayerSpeedX)
          end;
          Inc(ParamE);
          if ParamE > $C8 then
          begin
            ParamE := 0;
            ParamF := 4
          end
        end;
      4:
        begin
          if ParamE = 0 then
            Dir := 1;
          Inc(NowX);
          if FrameCount mod 5 = 0 then
            Inc(ObjFrame);
          Spr := 2;
          if Integer(NowX) >= ObjX then
          begin
            ParamE := 0;
            ParamF := 0
          end
        end
    end;
    if ParamC > 0 then
    begin
      Dec(ParamC);
      ShakeY := Random($14) + -$A
    end;
    PutSprite(Spr, NowX, NowY, ObjFrame, 0, Color);
    ObjectDrawn := 1
  end
end;

{ 8:1BC2. Object N (an egg the boss drops, H high): falls, landing with a small shake, lies there, hatches into
  particles, and what hatched flies to the boss and circles round it. }
procedure Egg(H, N: Integer); near;
var
  Angle, I: Integer;
begin
  with Objects[N] do
  begin
    case ParamF of
      0:
        begin
          Role := 0;
          if FrameCount and 3 = 0 then
            Inc(ParamB);
          Inc(NowY, ParamB);
          ObjFrame := 0;
          if not MaskClear(NowX + 3, Integer(NowY) + H) then
          begin
            ParamF := 1;
            ParamE := 0;
            ParamC := 4
          end
        end;
      1:
        begin
          Role := 7;
          Inc(ParamE);
          if ParamE < $3C then
            ObjFrame := 0
          else if ParamE < $78 then
            ObjFrame := 1
          else if ParamE < $B4 then
            ObjFrame := 2
          else
          begin
            ParamF := 2;
            ParamE := 0
          end
        end;
      2:
        begin
          Role := 7;
          ParamE := 1;
          for I := 0 to 5 do
            AddParticle1(Integer(NowX) + Random(5), Integer(NowY) + Random($14), Random(4) + -1, Random($10) + -8,
              Events^[ParamA].EParts[I]);
          ParamF := 3
        end;
      3:
        begin
          Role := 0;
          if Integer(NowY) < BossY then
            Inc(NowY)
          else if Integer(NowY) > BossY then
            Dec(NowY);
          if Integer(NowX) < BossX then
            Dir := 1
          else if Integer(NowX) > BossX then
            Dir := -1
          else
            Dir := 0;
          if BossY + $40 > Integer(NowY) then
            Inc(NowX, Dir);
          if Dir < 0 then
            PutSprite($2A, NowX, NowY, FrameCount shr 2, 0, ObjectColor)
          else
            PutSprite($2B, NowX, NowY, FrameCount shr 2, 0, ObjectColor);
          ObjectDrawn := 1;
          Inc(ParamE);
          if ParamE > $80 then
          begin
            ParamE := 0;
            ParamF := 4
          end
        end;
      4:
        begin
          Angle := FrameCount * -8 + N mod 5 * $CD;
          NowX := BossX + 4 + SineScale($10, Angle);
          NowY := BossY + $18 + CosineScale($2D, Angle);
          if BossDir = 0 then
            if BossY + $18 > Integer(NowY) then
              PutSprite($2B, NowX, NowY, FrameCount shr 2, 0, ObjectColor)
            else
              PutSprite($2A, NowX, NowY, FrameCount shr 2, 0, ObjectColor)
          else if BossDir < 0 then
            PutSprite($2A, NowX, NowY, FrameCount shr 2, 0, ObjectColor)
          else
            PutSprite($2B, NowX, NowY, FrameCount shr 2, 0, ObjectColor);
          ObjectDrawn := 1
        end
    end;
    if ParamC > 0 then
    begin
      Dec(ParamC);
      ShakeY := Random($A) + -5
    end
  end
end;

{ 8:1F2F. Object N (the egg-laying boss): walks to the player's column (not too near its own place), lays an egg,
  walks back and rests; after five eggs it paces to and fro. While any egg is left to lay, BossHasEggs keeps a hit
  from setting its dying countdown (MoveShots). }
procedure Layer(N: Integer); near;
var
  Unused1, Part, Spr: Integer;
  Unused2: array[0..4] of Integer;
begin
  Spr := 0;
  Part := 0;
  with Objects[N] do
  begin
    Pacing[$0E] := 0;
    FrameTicks := 0;
    case ParamF of
      0:
        begin
          Eggs := 5;
          ParamF := 1
        end;
      1:
        begin
          if ParamE = 0 then
          begin
            ParamE := 1;
            TargetX := PlayerX;
            if (TargetX > ObjX - $10) and (TargetX < ObjX) then
              TargetX := ObjX - $10
            else if (TargetX < ObjX + $20) and (TargetX >= ObjX) then
              TargetX := ObjX + $20;
            NowX := ObjX;
            NowY := ObjY + $20 - ShortInt(Events^[1].EHeight);
            Dir := -1
          end;
          Part := 0;
          if Integer(NowX) > TargetX then
          begin
            Dec(NowX);
            Dir := -1;
            Spr := Sprite;
            Part := FireSprites[$1E]
          end
          else if Integer(NowX) < TargetX then
          begin
            Inc(NowX);
            Dir := 1;
            Spr := SpriteRight;
            Part := FireSprites[$1F]
          end;
          if (Part <> 0) and (ParamA < 5) then
            PutSprite(Part, ShortInt(Events^[Spr].EFireX) + Integer(NowX),
              ShortInt(Events^[Spr].EFireY) + Integer(NowY), ParamD, 0, Traits[2]);
          if Integer(NowX) = TargetX then
          begin
            ParamF := 2;
            ParamE := 0
          end;
          if FrameCount mod 5 = 0 then
            Inc(ObjFrame)
        end;
      2:
        if ParamA < 5 then
        begin
          Dec(Eggs);
          Inc(ParamA);
          AddObject(4, ShortInt(Events^[Spr].EFireX) + Integer(NowX),
            Integer(NowY) + $14 + ShortInt(Events^[Spr].EFireY), Traits[2]);
          ParamF := 3;
          Dir := 0
        end
        else
          ParamF := 5;
      3:
        begin
          if Integer(NowX) > ObjX then
          begin
            Dir := -1;
            Dec(NowX);
            Spr := Sprite
          end
          else if Integer(NowX) < ObjX then
          begin
            Dir := 1;
            Inc(NowX);
            Spr := SpriteRight
          end;
          if FrameCount mod 5 = 0 then
            Inc(ObjFrame);
          if Integer(NowX) = ObjX then
          begin
            ParamE := 0;
            ParamF := 4
          end
        end;
      4:
        begin
          ObjFrame := 1;
          Spr := Sprite;
          Inc(ParamE);
          if ParamE > $C8 then
          begin
            ParamE := 0;
            ParamF := 1
          end
        end;
      5:
        begin
          if Dir < 0 then
          begin
            Dir := -1;
            Dec(NowX);
            Spr := Sprite;
            if Integer(NowX) < $18 then
              Dir := 1
          end
          else if Dir = 1 then
          begin
            Dir := 1;
            Inc(NowX);
            Spr := SpriteRight;
            if Integer(NowX) > ObjX + $10 then
              Dir := -1
          end;
          if FrameCount mod 5 = 0 then
            Inc(ObjFrame)
        end
    end;
    if Eggs > 0 then
      BossHasEggs := True;
    if ParamC > 0 then
    begin
      Dec(ParamC);
      ShakeY := Random($14) + -$A
    end;
    BossX := NowX;
    BossY := NowY;
    BossDir := Dir;
    PutSprite(Spr, NowX, NowY, ObjFrame, 0, ObjectColor);
    ObjectDrawn := 1
  end
end;

{ 8:2364. Object N (W its sprite, H high) crawls to and fro, a step every Pacing[$0F] frames, turning at what
  blocks it; each time its fire count is 0 it changes weapon (4 or 9) and firing events (the template's, or its
  ParamC and ParamD). }
procedure Crawl(W, H, N: Integer); near;
begin
  with Objects[N] do
  begin
    if Pacing[$0E] = 0 then
      if Pacing[$0C] = 4 then  { Templ[Slot]: an added crawler reads the template numbered as its index }
      begin
        Pacing[$0C] := 9;
        FireSprites[$1E] := Templ[Slot].FireSprites[$1E];
        FireSprites[$1F] := Templ[Slot].FireSprites[$1F]
      end
      else
      begin
        Pacing[$0C] := 4;
        FireSprites[$1E] := Templ[Slot].ParamC;
        FireSprites[$1F] := Templ[Slot].ParamD
      end;
    if Pacing[$10] > Pacing[$0F] then
    begin
      Pacing[$10] := 0;
      if Dir = -1 then
        if MaskClear(NowX - 1, Integer(NowY) + 2 + H shr 1) and (Integer(NowX) > 1) then
          Dec(NowX)
        else
          Dir := 1
      else if MaskClear(Widths[W] + NowX, Integer(NowY) + 2 + H shr 1) then
        Inc(NowX)
      else
        Dir := -1
    end
  end
end;

{ 8:2481. Object N (a boss): walks to the wall, turns to face the player and leaps that way in an arc, landing
  with a shake, then walks back to its place. ParamD takes the player's column, but the leap does not use it. }
procedure Leaper(N, Unused: Integer); near;
var
  Spr, Unused2: Integer;
begin
  Spr := 0;
  with Objects[N] do
  begin
    FrameTicks := 0;
    case ParamF of
      0:
        begin
          if ParamE = 0 then
          begin
            ParamE := 1;
            NowX := ObjX;
            NowY := ObjY + $20 - ShortInt(Events^[1].EHeight);
            if PlayerX < Integer(NowX) then
              Dir := -1
            else
              Dir := 1
          end;
          if Dir < 0 then
          begin
            Dec(NowX);
            Spr := Sprite;
            if Integer(NowX) < $18 then
            begin
              ParamE := 0;
              ParamF := 1
            end
          end
          else
          begin
            Inc(NowX);
            Spr := SpriteRight;
            if not MaskClear(NowX + $14, ObjY) then
            begin
              ParamE := 0;
              ParamF := 1
            end
          end;
          if FrameCount and 3 = 0 then
            Inc(ObjFrame)
        end;
      1:
        begin
          ParamD := PlayerX shr 3;
          if ParamD < Integer(NowX) shr 3 then
            Dir := -1
          else
            Dir := 1;
          ParamF := 3
        end;
      2:
        begin
          if ParamE = 0 then
          begin
            ParamE := 1;
            NowY := ObjY + $20 - ShortInt(Events^[1].EHeight);
            if ObjX < Integer(NowX) then
              Dir := -1
            else
              Dir := 1
          end;
          if ObjX < Integer(NowX) then
          begin
            Dir := -1;
            Dec(NowX);
            Spr := Sprite
          end
          else if ObjX > Integer(NowX) then
          begin
            Dir := 1;
            Inc(NowX);
            Spr := SpriteRight
          end
          else
          begin
            ParamE := 0;
            ParamF := 0
          end;
          if FrameCount and 3 = 0 then
            Inc(ObjFrame)
        end;
      3:
        begin
          Pacing[$0E] := 0;
          if Dir < 0 then
          begin
            if Integer(NowX) > $18 then
              Dec(NowX);
            Spr := Sprite
          end
          else if Dir > 0 then
          begin
            if Integer(NowX) < $80 then
              Inc(NowX);
            Spr := SpriteRight
          end;
          Inc(ParamE);
          NowY := ObjY + $20 - ShortInt(Events^[1].EHeight) - SineScale($78, ParamE * 8);
          if ParamE = $3E then
            ParamC := 5;
          if ParamE > $3F then
          begin
            ParamE := 0;
            ParamF := 2
          end;
          if FrameCount and $F = 0 then
            Inc(ObjFrame)
        end
    end;
    if ParamC > 0 then
    begin
      Dec(ParamC);
      ShakeY := Random($14) + -$A
    end;
    PutSprite(Spr, NowX, NowY, ObjFrame, 0, ObjectColor);
    ObjectDrawn := 1
  end
end;

{ 8:279E. Object N (a gunner boss): stands at one side firing across (on hard it turns to fire at a player behind
  it who is not ducking), then goes to the other side, by turns walking or by events 3 and 4; the template keeps its
  frame (ObjFrame) and which way it went last (ParamA and ParamB). }
procedure Gunner(N: Integer); near;
var
  Frame, Spr, Unused: Integer;
begin
  Spr := 0;
  with Objects[N] do
  begin
    Pacing[$0E] := 0;
    FrameTicks := 0;
    Frame := Templ[Slot].ObjFrame;  { kept in a template (an added gunner: the one numbered as its index) }
    case ParamF of
      0:
        begin
          if ParamE = 0 then
          begin
            ParamE := 1;
            NowX := ObjX;
            NowY := ObjY + $20 - $2C;
            Frame := 0;
            Dir := -1
          end;
          if ParamD > 0 then
            if (Difficulty > 1) and (PlayerX > Integer(NowX)) and not Ducking then
            begin
              Spr := $7F;
              Dec(ParamD);
              if ParamD = 0 then
                Frame := 4
              else
                Frame := FrameCount and 1;
              if FrameCount and 7 = 0 then
              begin
                AddParticle0(NowX + 6, NowY + $10, 0, 0, $7C);
                FireWeapon(NowX + 6, NowY + $16, 1, Pacing[$0C], 0)
              end
            end
            else
            begin
              Spr := $7E;
              Dec(ParamD);
              if ParamD = 0 then
                Frame := 4
              else
                Frame := FrameCount and 1;
              if FrameCount and 7 = 0 then
              begin
                AddParticle0(NowX + 2, NowY + $10, 0, 0, $7D);
                FireWeapon(NowX, NowY + $16, -1, Pacing[$0C], 0)
              end
            end
          else
          begin
            if FrameCount and 3 = 0 then
              Inc(Frame);
            if (ParamD = 0) and (Frame = 3) then
            begin
              ParamD := $20;
              Spr := $7E;
              Frame := 0
            end
            else
              Spr := 5;
            if Frame = 6 then
            begin
              if Templ[Slot].ParamB = 1 then
              begin
                ParamF := 1;
                Templ[Slot].ParamB := 0
              end
              else
              begin
                ParamF := 3;
                Templ[Slot].ParamB := 1
              end;
              ParamE := 0;
              Frame := 5
            end
          end
        end;
      1:
        begin
          if ParamE = 0 then
          begin
            ParamE := 1;
            Frame := 0
          end;
          Spr := 3;
          if FrameCount and 3 = 0 then
            Inc(Frame);
          if Events^[Spr].EFrames = Frame then
          begin
            ParamE := 0;
            ParamF := 2;
            Dec(Frame)
          end
        end;
      2:
        begin
          if ParamE = 0 then
          begin
            ParamE := 1;
            Frame := 0;
            NowX := $10
          end;
          Spr := 4;
          if FrameCount and 3 = 0 then
            Inc(Frame);
          if Events^[Spr].EFrames = Frame then
          begin
            ParamE := 0;
            ParamF := 4;
            Dec(Frame)
          end
        end;
      3:
        begin
          Spr := 1;
          Dec(NowX);
          if FrameCount and 3 = 0 then
            Inc(Frame);
          if NowX = $10 then
          begin
            ParamE := 0;
            ParamF := 4
          end
        end;
      4:
        begin
          if ParamE = 0 then
          begin
            ParamE := 1;
            Frame := 0;
            Dir := 1
          end;
          if ParamD > 0 then
            if (Difficulty > 1) and (PlayerX < Integer(NowX)) and not Ducking then
            begin
              Spr := $7E;
              Dec(ParamD);
              if ParamD = 0 then
                Frame := 4
              else
                Frame := FrameCount and 1;
              if FrameCount and 7 = 0 then
              begin
                AddParticle0(NowX + 2, NowY + $10, 0, 0, $7D);
                FireWeapon(NowX, NowY + $16, -1, Pacing[$0C], 0)
              end
            end
            else
            begin
              Spr := $7F;
              Dec(ParamD);
              if ParamD = 0 then
                Frame := 4
              else
                Frame := FrameCount and 1;
              if FrameCount and 7 = 0 then
              begin
                AddParticle0(NowX + 6, NowY + $10, 0, 0, $7C);
                FireWeapon(NowX + 6, NowY + $16, 1, Pacing[$0C], 0)
              end
            end
          else
          begin
            if FrameCount and 3 = 0 then
              Inc(Frame);
            if (ParamD = 0) and (Frame = 3) then
            begin
              ParamD := $20;
              Spr := $7F;
              Frame := 0
            end
            else
              Spr := 6;
            if Frame = 6 then
            begin
              if Templ[Slot].ParamA = 0 then
              begin
                ParamF := 5;
                Templ[Slot].ParamA := 1
              end
              else
              begin
                ParamF := 7;
                Templ[Slot].ParamA := 0
              end;
              ParamE := 0;
              Frame := 5
            end
          end
        end;
      5:
        begin
          if ParamE = 0 then
          begin
            ParamE := 1;
            Frame := 0
          end;
          Spr := 3;
          if FrameCount and 3 = 0 then
            Inc(Frame);
          if Events^[Spr].EFrames = Frame then
          begin
            ParamE := 0;
            ParamF := 6;
            Dec(Frame)
          end
        end;
      6:
        begin
          if ParamE = 0 then
          begin
            ParamE := 1;
            Frame := 0;
            NowX := ObjX
          end;
          Spr := 4;
          if FrameCount and 3 = 0 then
            Inc(Frame);
          if Events^[Spr].EFrames = Frame then
          begin
            ParamE := 0;
            ParamF := 0;
            Dec(Frame)
          end
        end;
      7:
        begin
          Spr := 2;
          Inc(NowX);
          if FrameCount and 3 = 0 then
            Inc(Frame);
          if Integer(NowX) = ObjX then
          begin
            ParamE := 0;
            ParamF := 0
          end
        end
    end;
    PutSprite(Spr, NowX, NowY, Frame, 0, ObjectColor);
    Templ[Slot].ObjFrame := Frame;
    ObjectDrawn := 1
  end
end;

{ 8:2D4D. Puts Tile at (X, Y) in the map, drawn there as a spark this frame. }
procedure SetTile(X, Y, Tile: Integer); near;
begin
  with Sparks[SparkCount] do
  begin
    SKind := Tile;
    SX := X shl 3;
    SY := Y shl 5;
    SMode := $FC
  end;
  Inc(SparkCount);
  TLevelWords(LevelMap^)[X, Y] := Tile
end;

{ 8:2DA0. AddObject with ParamB and ParamA given in place of Dir: template number Template at (X, Y) into the
  first free of the 48 objects, its slot also left in PlatformObject and in its Slot. }
procedure PlaceObject(Template, X, Y, NewParamB, NewParamA: Integer); near;
var
  I: Integer;
begin
  if (Template > 0) and (Template < $7A) then
  begin
    I := -1;
    repeat
      Inc(I);
      if I > $2F then
        Break
    until ObjectUsed[I] = 0;
    if I <= $2F then
    begin
      ObjectUsed[I] := 1;
      CopyBytes(@Templates[Template], @Objects[I], $20);
      with Objects[I] do
      begin
        Slot := I;
        PlatformObject := I;
        ObjFrame := 0;
        ParamA := NewParamA;
        ParamB := NewParamB;
        Dir := 0;
        ObjX := X;
        ObjY := Y;
        NowX := ObjX;
        NowY := ObjY + $20 - ShortInt(Events^[Sprite].EHeight);
        TileX := X shr 3;
        TileY := Y shr 5
      end
    end
  end
end;

{ 8:2E8E. Object N (the last boss's machine): a third of its energy gone at a time it shows another face and
  breaks a tile of its wall; when no swooper (Kind $3D) is out it sends three (template $74), and works its parts. }
procedure Machine(N: Integer); near;
var
  Spr, I, Stage, Frame, K, Count: Integer;  { Spr and Stage are set and never read, as in the exe }
begin
  Spr := 0;
  with Objects[N] do
  begin
    Pacing[$0E] := 0;
    FrameTicks := 0;
    if ParamD < Energy then  { ParamD keeps the most energy it has had: its full energy }
    begin
      ParamD := Energy;
      Eggs := 0;
      for I := 0 to 2 do
        Unread3DC0[I] := 0  { read by nothing }
    end;
    if Energy > ParamD * 2 div 3 then
    begin
      Stage := 3;
      NowX := $80;
      NowY := $E0;
      Dir := -1;
      Sprite := $1D;
      ObjFrame := 0;
      PutSprite(Sprite, NowX, NowY, ObjFrame, 0, ObjectColor)
    end
    else if Energy > ParamD div 3 then
    begin
      if TLevelWords(LevelMap^)[$10, 7] = $A3 then
      begin
        AddParticle1($80, $E0, 1, -3, Events^[$1D].EParts[0]);
        SetTile($10, 7, $A0)
      end;
      Stage := 2;
      NowX := $95;
      NowY := $E0;
      Dir := -1;
      Sprite := $1E;
      ObjFrame := 0;
      PutSprite(Sprite, NowX, NowY, ObjFrame, 0, ObjectColor)
    end
    else
    begin
      if TLevelWords(LevelMap^)[$12, 7] = $A5 then
      begin
        AddParticle1($95, $E0, -1, -3, Events^[$1E].EParts[0]);
        SetTile($12, 7, $A2)
      end;
      Stage := 1;
      NowX := $82;
      NowY := $E0;
      Dir := -1;
      Sprite := $1F;
      ObjFrame := 0;
      PutSprite(Sprite, NowX, NowY, ObjFrame, 0, ObjectColor)
    end;
    Frame := FrameCount and $3F shr 3;
    PutSprite(3, $A4, $B0, Frame, 0, 0);
    if Frame = 4 then
    begin
      Count := 0;
      for K := 0 to $2F do
        if (ObjectUsed[K] <> 0) and (Objects[K].Kind = $3D) then
        begin
          Inc(Count);
          Break
        end;
      if Count = 0 then
      begin
        PlaceObject($74, $A8, $BE, N, 0);
        PlaceObject($74, $A8, $BE, N, 0);
        PlaceObject($74, $A8, $BE, N, 0)
      end
    end;
    if ParamC = 0 then
    begin
      if (FrameCount and $3F = 0) and (Random(4) = 0) then
        ParamC := 1;
      PutSprite(1, $88, $83, 0, 0, 0)
    end
    else
    begin
      Frame := (ParamC - 1) shr 3;
      PutSprite(2, $88, $83, Frame, 0, 0);
      Inc(ParamC);
      if ParamC > $60 then
        ParamC := 0
    end;
    if ParamB = 0 then
    begin
      if HitTimers[N] > 0 then
        ParamB := 1;
      PutSprite(4, $98, $8C, FrameCount shr 3, 0, 0)
    end
    else
    begin
      with Sparks[SparkCount] do
      begin
        SKind := $F0;
        SX := ShortInt(Events^[4].EPartX[0]) + $98;
        SY := ShortInt(Events^[4].EPartY[0]) + $8C;
        SMode := 0;
        SColor := 0
      end;
      Inc(SparkCount);
      Inc(ParamB);
      if ParamB > $F then
        ParamB := 0
    end;
    ObjectDrawn := 1
  end
end;

{ 8:31F0. Object N (a swooper the last boss's machine sends out, ParamB the machine): flies a figure of eight
  round the player, at first about as wide as it was far away, narrowing to $A0 (ObjY); faster on hard. Its X is
  in quarter pixels in ObjX; it dies with the machine. }
procedure Swooper(N: Integer); near;
var
  Unused1, Unused2, Unused3, Unused4, DX, DY, TX, TY: Integer;
begin
  with Objects[N] do
  begin
    if ParamF = 0 then
    begin
      if Energy > 1 then
        Energy := 1;
      ObjX := NowX shl 2;
      DX := PlayerPixelX - ObjX;
      DY := PlayerY - Integer(NowY);
      if DX > DY then
        ObjY := Abs(DX) + Abs(DY) div 2
      else
        ObjY := Abs(DY) + Abs(DX) div 2;
      Inc(ObjY, Random($64));
      ParamD := Random($40) + $C0;
      ParamF := 1
    end;
    if Objects[ParamB].Energy <= 0 then
      Energy := 0;
    TX := PlayerPixelX - SineScale(ObjY shr 2, ParamD * 8);
    TY := PlayerY + $A - CosineScale(ObjY div 3, ParamD * 4);
    DX := TX - ObjX;
    if DX < 0 then
    begin
      Dir := -1;
      if Difficulty <= 1 then
        Dec(ObjX)
      else
      begin
        if DX < -2 then
          DX := -2;
        if MaskClear((ObjX - 2) shr 2, NowY) then
          Inc(ObjX, DX)
        else
          Dec(ObjX)
      end
    end
    else if DX > 0 then
    begin
      Dir := 1;
      if Difficulty <= 1 then
        Inc(ObjX)
      else
      begin
        if DX > 2 then
          DX := 2;
        if MaskClear((ObjX + 2) shr 2, NowY) then
          Inc(ObjX, DX)
        else
          Inc(ObjX)
      end
    end;
    DY := TY - Integer(NowY);
    if DY < 0 then
      Dec(NowY)
    else if DY > 0 then
      Inc(NowY);
    Inc(ParamD);
    if ObjY > $A0 then
      Dec(ObjY);
    NowX := ObjX shr 2;
    if Dir < 0 then
      PutSprite(Sprite, NowX, NowY, ObjFrame, ObjX and 3, 0)
    else
      PutSprite(SpriteRight, NowX, NowY, ObjFrame, ObjX and 3, 0);
    ObjectDrawn := 1
  end
end;

{ 8:3481. Object N (the water boss): puts Difficulty + 3 objects round itself (template $74, which circle it:
  Orbiter); then by turns swims to and fro along the water's surface for 256 frames, and stays 1024 frames blowing
  a column of bubbles (new ones for the first 900) that draws in a player under water nearby. Chains[0] and [1]
  hold the bubbles; its X is in quarter pixels in ObjX, ObjY counts the stage's frames, ParamC is the ring's size. }
procedure Blower(N: Integer); near;
var
  Speed, I: Integer;
  Unused: array[0..4] of Integer;
  X, K: Integer;
begin
  with Objects[N] do
  begin
    if ParamD = 0 then
    begin
      for I := 0 to Difficulty + 2 do
        PlaceObject($74, NowX, NowY, N, LongInt(I shl 8) div (Difficulty + 3));
      FillChar(Chains[0].Links, $80, 0);
      ObjX := NowX shl 2;
      ObjY := 0;
      ParamD := 1
    end;
    case ParamF of
      0:
        begin
          ObjX := TileX shl 5 + SineScale($A0, FrameCount);
          ParamC := SineScale($14, FrameCount) + $3C;
          if Integer(NowY) + $22 > WaterLevel then
            Dec(NowY)
          else if Integer(NowY) + $24 < WaterLevel then
            Inc(NowY);
          PutSprite(4, (ObjX + $B) shr 2, NowY + $2E, FrameCount div $C, (ObjX + $B) and 3, ObjectColor);
          Inc(ObjY);
          if ObjY >= $100 then
          begin
            ParamF := 1;
            ParamE := 0;
            ObjY := 0
          end
        end;
      1:
        begin
          if ParamE = 0 then
          begin
            ParamE := 1;
            ParamB := $C0;
            for I := 0 to $1F do
              with Chains[0].Links[I] do
              begin
                LinkY := I shl 7 + Random($50);
                LinkLow := Random($C) + $E
              end;
            for I := 0 to $1F do
              with Chains[1].Links[I] do
                LinkY := I * 2 + -$64
          end;
          if ObjY < $384 then
          begin
            if ParamB > $10 then
              Dec(ParamB);
            ParamC := SineScale($14, FrameCount) + $3C;
            if Integer(NowY) + $22 > WaterLevel then
              Dec(NowY)
            else if Integer(NowY) + $24 < WaterLevel then
              Inc(NowY);
            Speed := ParamB shr 4;
            PutSprite(4, (ObjX + $B) shr 2, NowY + $2E, FrameCount div Speed, (ObjX + $B) and 3, ObjectColor);
            Speed := $E - Speed;
            if (Speed > 8) and (PlayerPixelX > ObjX - $78) and (PlayerPixelX < ObjX + $78) and
              (PlayerY > WaterLevel) then
              if PlayerPixelX < ObjX then
                Inc(PlayerPixelX)
              else if PlayerPixelX > ObjX then
                Dec(PlayerPixelX);
            Chains[0].ChainY := Objects[N].NowY + $2E + 6 + $40;
            for I := 0 to $1F do
              with Chains[0].Links[I] do
              begin
                Dec(LinkY, Speed);
                with Chains[1].Links[I] do
                begin
                  Inc(LinkY);
                  if LinkY > $3F then
                    LinkY := 0;
                  K := LinkY
                end;
                X := ObjX + $13 + SineScale(LinkLow - K shr 3, LinkY * 2);
                PutSprite(2, X shr 2, Integer(Chains[0].ChainY) - K, 0, X and 3, 0)
              end
          end
          else
          begin
            if ParamB < $C0 then
              Inc(ParamB);
            ParamC := SineScale($14, FrameCount) + $3C;
            if Integer(NowY) + $22 > WaterLevel then
              Dec(NowY)
            else if Integer(NowY) + $24 < WaterLevel then
              Inc(NowY);
            Speed := ParamB shr 4;
            PutSprite(4, (ObjX + $B) shr 2, NowY + $2E, FrameCount div Speed, (ObjX + $B) and 3, ObjectColor);
            Speed := $E - Speed;
            Chains[0].ChainY := Objects[N].NowY + $2E + 6 + $40;
            for I := 0 to $1F do
              if Chains[1].Links[I].LinkY < $3F then
                with Chains[0].Links[I] do
                begin
                  Dec(LinkY, Speed);
                  Chains[1].Links[I].LinkY := (Chains[1].Links[I].LinkY + 1) and $3F;
                  K := Chains[1].Links[I].LinkY;
                  X := ObjX + $13 + SineScale(LinkLow - K shr 3, LinkY * 2);
                  PutSprite(2, X shr 2, Chains[0].ChainY - K, 0, X and 3, 0)
                end
          end;
          Inc(ObjY);
          if ObjY >= $400 then
          begin
            ParamF := 0;
            ParamE := 0;
            ParamB := 8;
            ObjY := 0
          end
        end
    end;
    NowX := ObjX shr 2;
    PutSprite(Sprite, NowX, NowY, FrameCount shr 3, ObjX and 3, ObjectColor);
    ObjectDrawn := 1
  end
end;

{ 8:3A3C. Object N (one of the ring round the water boss, ParamB the boss, ParamA its place in the ring): circles
  the boss the boss's ParamC out; once the boss is dead it falls, leaving objects of template $12 behind. }
procedure Orbiter(N: Integer); near;
var
  X, I, Angle: Integer;
begin
  with Objects[N] do
    if ParamD = 1 then
    begin
      Inc(ParamC, Byte(OddFrame));
      if ParamC > 0 then
        for I := 0 to ParamC - 1 do
          if MaskClear(NowX, NowY + $A) then
            Inc(NowY)
          else
            Break;
      if Random($A) < 3 then
        AddObject($12, NowX + 2, NowY - $14, 0);
      PutSprite(Sprite, NowX, NowY, 0, ObjX and 3, 0);
      ObjectDrawn := 1
    end
    else
    begin
      if (Objects[ParamB].Energy <= 0) and (Energy > 0) then
      begin
        Energy := 0;
        Role := 7;
        ParamC := 0;
        ParamD := 1
      end;
      Dir := Objects[ParamB].Dir;
      Angle := (Difficulty + 2) * (FrameCount * Dir) + ParamA * 4;
      X := Objects[ParamB].ObjX + $E + SineScale(Objects[ParamB].ParamC, Angle);
      NowY := Integer(Objects[ParamB].NowY) + $E + CosineScale(Objects[ParamB].ParamC, Angle);
      NowX := X shr 2;
      PutSprite(Sprite, NowX, NowY, 0, X and 3, 0);
      ObjX := X;
      ObjectDrawn := 1
    end
end;

{ 8:3C31. Puts back what the objects changed in the map (a destructible block's tile and its sprite) and frees the
  chains; every object but the last is let go and every place may make its object again. }
procedure ClearObjects;
var
  I: Integer;
begin
  for I := 0 to $2F do
    if ObjectUsed[I] <> 0 then
      with Objects[I] do
        if Kind = $15 then
        begin
          BlockSlotUsed[ParamF] := 0;
          TilePtrs[ParamE] := BlockTilePtrs[ParamF];
          TLevelWords(LevelMap^)[TileX, TileY] := ParamE + TLevelWords(LevelMap^)[TileX, TileY] and $FF00
        end
        else if Kind = $1C then
          FreeChain(I);
  FillBytes(@SpawnMarks^, $4000, 0);
  FillBytes(@ObjectUsed, $2F, 0)  { 47 bytes: the last object's flag is left, as in the exe }
end;

{ 8:3D2B. Every object at work for a frame: the last boss's machine dying and the level's end, a dead boss
  falling and bursting, the hurt ones flashing, firing, what each kind does, letting go of those far out of view,
  and the sprite drawn. Being shot is in MoveShots. }
procedure MoveObjects;
label                                   { KNN: the code for Kind $NN, the table's entry NN }
  K00, K01, K02, K03, K04, K06, K07, K08, K0B, K0C, K0D, K0E, K0F, K10, K14, K15, K16, K18, K1A, K1B, K1C, K1D,
  K1E, K1F, K20, K21, K22, K23, K24, K27, K29, K2A, K2B, K2C, K2E, K2F, K30, K31, K32, K33, K34, K35, K36, K37, K38,
  K39, K3A, K3B, K3C, K3D, K3E, K3F, Animate, Done;
var
  I: Word;
  K, R, Unused1, OldX, OldY: Integer;
  Unused2: array[0..5] of Integer;
  ShotLimit, YOff, Frm: Integer;
  Sel: Word;
begin
  BossHasEggs := False;
  BossEnergy := 0;
  BirdHasTarget := False;
  OnChain := False;
  ObjectsCounted := 0;
  PlatformStepX := 0;
  PlatformStepY := 0;
  for I := 0 to $2F do
    if ObjectUsed[I] <> 0 then
      with Objects[I] do
      begin
        PlatformSubStep := 0;
        Inc(ObjectsCounted);
        ObjectDrawn := 0;
        ObjectSubX := 0;
        ObjectColor := Traits[2];
        if HitTimers[I] > 0 then
          Inc(ObjectColor, HitTimers[I]);
        { the last boss's machine: alive, it works at K3C; dead, its room's tiles change once, the player is put in
          place, and its countdown runs to the level's end, the loop stopping here each frame }
        if Kind = $3C then
        begin
          if Energy > 0 then
          begin
            BossIndex := I;
            BossEnergy := Energy;
            goto K3C
          end;
          if TLevelWords(LevelMap^)[$13, 6] = $9C then
          begin
            SetTile($14, 5, $6E);
            SetTile($15, 5, $36);
            SetTile($13, 6, $AA);
            SetTile($14, 6, $AB);
            SetTile($15, 6, $AC);
            SetTile($11, 7, $A1);
            PlayerX := $88;
            PlayerPixelX := PlayerX shl 2;
            PlayerY := $100
          end;
          if Integer(BossCountdown) > $50 then
          begin
            with Sparks[SparkCount] do
            begin
              SKind := $F0;
              SX := ShortInt(Events^[4].EPartX[0]) + $98;
              SY := ShortInt(Events^[4].EPartY[0]) + $8C;
              SMode := 0;
              SColor := 0
            end;
            Inc(SparkCount);
            NowX := $98
          end
          else
          begin
            Dec(NowX);
            if Integer(NowX) >= -$A then
              PutSprite(6, NowX, $8C, FrameCount shr 2, 0, 0)
          end;
          if Integer(NowX) <= $7C then
          begin
            if Integer(NowX) > -$14 then
              PutSprite(5, NowX + $C, $83, FrameCount shr 2, 0, 0)
          end
          else
            PutSprite(1, $88, $83, 0, 0, 0);
          if Integer(BossCountdown) > $5A then
          begin
            AddEffect(Random($10) + $98, Random($20) + $C0, 8, 0);
            AddEffect(Random($10) + $98, Random($20) + $C0, $79, 0)
          end;
          if FrameCount and 3 = 0 then
          begin
            Dec(BossCountdown);
            if BossCountdown = 0 then
            begin
              ClearObjects;
              BossCountdown := $FFF6;
              Inc(Kills);
              Inc(GameScore, Points);
              PlayEffectAt(Sound, Integer(NowX) - ViewX);
              EndLevel(ViewY, ViewPixelX);
              ObjectUsed[I] := 0;
              TMarks(SpawnMarks^)[TileX, TileY] := 2
            end
          end;
          Break
        end;
        { a boss: with no energy left it falls slowly, flashing, bursting and shaking the view, until its countdown
          ends the level }
        if Role = 8 then
        begin
          if Energy <= 0 then
          begin
            if Dir < 0 then
              with Events^[Sprite] do
              begin
                ObjFrame := ObjFrame mod EFrames;
                Frm := EParts[ObjFrame];
                YOff := ShortInt(EHeight)
              end
            else
              with Events^[SpriteRight] do
              begin
                ObjFrame := ObjFrame mod EFrames;
                Frm := EParts[ObjFrame];
                YOff := ShortInt(EHeight)
              end;
            IdleTime := 0;
            if OddFrame then
            begin
              Dec(BossCountdown);
              if BossCountdown = 0 then
              begin
                if Dir < 0 then  { FrameTicks (its frame count) holds the particle's event for this call }
                  FrameTicks := Sprite
                else
                  FrameTicks := SpriteRight;
                Particles[0].PKind := 0;
                Particles[1].PKind := 0;
                AddParticle4(NowX, NowY, 0, -$A, FrameTicks);
                ClearObjects;
                BossCountdown := $FFF6;
                Inc(Kills);
                Inc(GameScore, Points);
                PlayEffectAt(Sound, Integer(NowX) - ViewX);
                EndLevel(NowY - $64, NowX shl 2 - $94);
                ObjectUsed[I] := 0;
                TMarks(SpawnMarks^)[TileX, TileY] := 2
              end
            end;
            if MaskClear(Widths[Frm] shr 1 + NowX, Integer(NowY) + YOff) then
              Inc(NowY, Byte(OddFrame));
            if (TallyStage = 0) and Odd(FrameCount shr 2) then
            begin
              if Dir < 0 then
                PutSprite(Sprite, NowX, NowY, ObjFrame, 0, 0)
              else
                PutSprite(SpriteRight, NowX, NowY, ObjFrame, 0, 0);
              if Frm <> 0 then
              begin
                ShakeX := Random(8) + -4;
                ShakeY := Random(8) + -4;
                R := Random(3);
                case R of
                  0: AddEffect(Integer(NowX) - 3 + Random(Widths[Frm]), Integer(NowY) - 8 + Random(Heights[Frm]),
                       ExplosionEffect, $80);
                  1: AddParticle0(Integer(NowX) - 3 + Random(Widths[Frm]), Integer(NowY) - 8 + Random(Heights[Frm]),
                       2 - Random(5), 3 - Random($A), StarEvent);
                  2: AddEffect(Integer(NowX) + Random(Widths[Frm]), Integer(NowY) + Random(Heights[Frm]), $7A, $80)
                end
              end
            end;
            Continue
          end;
          BossIndex := I;
          BossEnergy := Energy
        end;
        Inc(Pacing[$10]);
        if (BirdY - $10 < Integer(NowY)) and (BirdY + $20 + $10 > Integer(NowY)) and
          (FacingRight and (BirdX < Integer(NowX)) or not FacingRight and (BirdX > Integer(NowX))) and
          (Role in [0, 8, $15]) then
          BirdHasTarget := True;
        if (Role = 6) and (PlatformObject = I) then
        begin
          PlatformStepX := NowX;  { the platform stood on: its place before it moves (see Done) }
          PlatformStepY := NowY
        end;
        { firing: once its count reaches Pacing[$0D], while Traits[1] lasts (the template's Traits[1] 0: no end), it
          plays its firing event and fires at that event's last frame but one; with no firing event of its own it
          fires at once }
        if (Pacing[$0D] > 0) and (Objects[I].Kind <> 8) then
        begin
          Inc(Pacing[$0E]);
          ShotLimit := Templ[Objects[I].Slot].Traits[1];  { an added object: the template numbered as its index }
          if Pacing[$0E] >= Pacing[$0D] then
            if (ShotLimit = 0) or (ShotLimit <> 0) and (Objects[I].Traits[1] > 0) then  { redundant <> 0: the exe's }
            begin
              Dec(Objects[I].Traits[1]);
              if Pacing[$0E] = Pacing[$0D] then
                ObjFrame := 0;
              if Dir < 0 then
                if Sprite <> FireSprites[$1E] then
                begin
                  if (Kind <> $15) and (Kind <> $1C) then
                  begin
                    Inc(FrameTicks);
                    if FrameTicks > Pacing[$11] then
                    begin
                      Inc(ObjFrame);
                      FrameTicks := 0
                    end;
                    if Events^[FireSprites[$1E]].EFrames <= ObjFrame then
                    begin
                      ObjFrame := 0;
                      Pacing[$0E] := 0;
                      goto Animate
                    end;
                    K := Events^[FireSprites[$1E]].EFrames - 2;
                    if K < 0 then
                      K := 0;
                    if ObjFrame = K then
                    begin
                      FireWeapon(ShortInt(Events^[FireSprites[$1E]].EFireX) + Integer(NowX),
                        ShortInt(Events^[FireSprites[$1E]].EFireY) + Integer(NowY), Dir, Pacing[$0C], 0);
                      Inc(ObjFrame)
                    end;
                    PutSprite(FireSprites[$1E], NowX, NowY, ObjFrame, 0, ObjectColor);
                    ObjectDrawn := 1;
                    goto Done
                  end
                end
                else
                begin
                  FireWeapon(ShortInt(Events^[Sprite].EFireX) + Integer(NowX),
                    ShortInt(Events^[Sprite].EFireY) + Integer(NowY), Dir, Pacing[$0C], 0);
                  Pacing[$0E] := 0
                end
              else if SpriteRight <> FireSprites[$1F] then
              begin
                if (Kind <> $15) and (Kind <> $1C) then
                begin
                  Inc(FrameTicks);
                  if FrameTicks > Pacing[$11] then
                  begin
                    Inc(ObjFrame);
                    FrameTicks := 0
                  end;
                  if Events^[FireSprites[$1F]].EFrames <= ObjFrame then
                  begin
                    ObjFrame := 0;
                    Pacing[$0E] := 0;
                    goto Animate
                  end;
                  K := Events^[FireSprites[$1F]].EFrames - 2;
                  if K < 0 then
                    K := 0;
                  if ObjFrame = K then
                  begin
                    FireWeapon(ShortInt(Events^[FireSprites[$1F]].EFireX) + Integer(NowX),
                      ShortInt(Events^[FireSprites[$1F]].EFireY) + Integer(NowY), Dir, Pacing[$0C], 0);
                    Inc(ObjFrame)
                  end;
                  PutSprite(FireSprites[$1F], NowX, NowY, ObjFrame, 0, ObjectColor);
                  ObjectDrawn := 1;
                  goto Done
                end
              end
              else
              begin
                FireWeapon(ShortInt(Events^[SpriteRight].EFireX) + Integer(NowX),
                  ShortInt(Events^[SpriteRight].EFireY) + Integer(NowY), Dir, Pacing[$0C], 0);
                Pacing[$0E] := 0
              end
            end
        end;
      Animate:
        Inc(FrameTicks);
        if FrameTicks > Pacing[$11] then
        begin
          FrameTicks := 0;
          Inc(ObjFrame)
        end;
        if (Kind = $1A) and (Events^[ParamA].EFrames <= ObjFrame) then  { its event ParamA played out (K1A) }
        begin
          Sprite := SpriteRight;
          ObjFrame := 1;
          ParamB := 0
        end;
        if Dir < 0 then
          with Events^[Sprite] do
          begin
            ObjFrame := ObjFrame mod EFrames;
            Frm := EParts[ObjFrame];
            YOff := ShortInt(EHeight)
          end
        else
          with Events^[SpriteRight] do
          begin
            ObjFrame := ObjFrame mod EFrames;
            Frm := EParts[ObjFrame];
            YOff := ShortInt(EHeight)
          end;
        { What each kind does (Frm is the frame's sprite, YOff the event's height): the exe jumps through a table of
          the arms' addresses here, while every case statement elsewhere in this program compiles to a chain of
          compares and branches, so this dispatch is written in assembler. Kinds above $3F and those with Done in
          the table do nothing of their own. }
        Sel := Kind;
        asm
          mov bx,Sel
          cmp bx,$3F
          jbe @1
          jmp Done
        @1:
          mov bx,Sel
          add bx,bx
          jmp word ptr cs:@Table[bx]
        @Table:
          dw K00, K01, K02, K03, K04, Done, K06, K07
          dw K08, Done, Done, K0B, K0C, K0D, K0E, K0F
          dw K10, Done, Done, Done, K14, K15, K16, Done
          dw K18, K15, K1A, K1B, K1C, K1D, K1E, K1F
          dw K20, K21, K22, K23, K24, Done, Done, K27
          dw Done, K29, K2A, K2B, K2C, Done, K2E, K2F
          dw K30, K31, K32, K33, K34, K35, K36, K37
          dw K38, K39, K3A, K3B, K3C, K3D, K3E, K3F
        end;
      K00:  { faces the player }
        if Integer(NowX) < PlayerX then
          Dir := 1
        else if Integer(NowX) > PlayerX then
          Dir := -1
        else
          Dir := 0;
        goto Done;
      K01:  { falls a step at a time; with ParamA, back to the view's top once below it }
        if Pacing[$10] > Pacing[$0F] then
        begin
          Inc(NowY);
          if (ParamA > 0) and (ViewY + $A7 < Integer(NowY)) then
            NowY := ViewY;
          Pacing[$10] := 0
        end;
        goto Done;
      K02:  { walks to and fro on its ledge, turning at walls and edges }
        if Pacing[$10] > Pacing[$0F] then
        begin
          Pacing[$10] := 0;
          if Dir = -1 then
            if MaskClear(NowX - 1, Integer(NowY) + 2 + YOff shr 1) and
              not MaskClear(NowX - 1, Integer(NowY) + 2 + YOff) and (Integer(NowX) > 1) then
              Dec(NowX)
            else
              Dir := 1
          else if MaskClear(Widths[Frm] + NowX, Integer(NowY) + 2 + YOff shr 1) and
            not MaskClear(Widths[Frm] + NowX, Integer(NowY) + 2 + YOff) and (Integer(NowX) < $FA6) then
            Inc(NowX)
          else
            Dir := -1
        end;
        goto Done;
      K03:  { walks toward the player, not past walls or edges }
        if Pacing[$10] > Pacing[$0F] then
        begin
          Pacing[$10] := 0;
          if PlayerX + $A < Integer(NowX) then
          begin
            if MaskClear(NowX - 1, YOff shr 1 + Integer(NowY)) and
              not MaskClear(NowX - 1, Integer(NowY) + YOff + 2) and (Integer(NowX) > 1) then
            begin
              Dec(NowX);
              Dir := -1
            end
          end
          else if Integer(NowX) + $A < PlayerX then
            if MaskClear(Widths[Frm] + NowX, YOff shr 1 + Integer(NowY)) and
              not MaskClear(Widths[Frm] + NowX, Integer(NowY) + 2 + YOff) and (Integer(NowX) < $FA6) then
            begin
              Inc(NowX);
              Dir := 1
            end
        end;
        goto Done;
      K04:  { walks to and fro, turning at walls and falling off edges (ParamA the fall) }
        begin
          if ParamA > 0 then
          begin
            if ParamA = 1 then
              Inc(NowX, Dir);
            Inc(ParamA, Ord(OddFrame));
            if ParamA > 3 then
              ParamA := 3;
            Inc(NowY, ParamA);
            if not MaskClear(Widths[Frm] shr 1 + NowX, Integer(NowY) + 2 + YOff) then
              ParamA := 0
          end;
          if Pacing[$10] > Pacing[$0F] then
          begin
            Pacing[$10] := 0;
            if Dir = -1 then
              if MaskClear(Widths[Frm] shr 1 + NowX, Integer(NowY) + 2 + YOff) then
              begin
                if ParamA = 0 then
                  ParamA := 1
              end
              else
              begin
                ParamA := 0;
                if MaskClear(NowX, YOff shr 1 + Integer(NowY)) and (Integer(NowX) > 1) then
                  Dec(NowX)
                else
                  Dir := 1
              end
            else if MaskClear(Widths[Frm] shr 1 + NowX, Integer(NowY) + 2 + YOff) then
            begin
              if ParamA = 0 then
                ParamA := 1
            end
            else
            begin
              ParamA := 0;
              if MaskClear(Widths[Frm] + NowX, YOff shr 1 + Integer(NowY)) and (Integer(NowX) < $FA6) then
                Inc(NowX)
              else
                Dir := -1
            end
          end
        end;
        goto Done;
      K06:  { follows path ParamA, a step every Pacing[$0F] frames }
        if (Pacing[$10] > Pacing[$0F]) or (ParamF < 2) or (ParamF > Paths[ParamA, 0]) then
        begin
          Pacing[$10] := 0;
          OldX := NowX;
          OldY := NowY;
          if ParamF >= Paths[ParamA, 0] then
            ParamF := 2
          else if ParamF < 2 then
            ParamF := 2
          else
            Inc(ParamF);
          NowX := Objects[I].ObjX + ShortInt(Paths[ParamA, ParamF] shr 8);
          NowY := Objects[I].ObjY + ShortInt(Paths[ParamA, ParamF] and $FF);
          if Integer(NowX) > OldX then
            Dir := 1
          else if Integer(NowX) < OldX then
            Dir := -1
        end;
        goto Done;
      K07: FollowPath(I);
        goto Done;
      K08:  { walks to where its shots would meet the player, firing them (AimShots) }
        begin
          Inc(Pacing[$0E]);
          if Pacing[$0E] > Pacing[$0D] then
            Pacing[$0E] := 0;
          if Dir < 0 then
            Dir := AimShots(ShortInt(Events^[Sprite].EFireX) + Integer(NowX),
              ShortInt(Events^[Sprite].EFireY) + Integer(NowY), Dir, Pacing[$0C], Boolean(Pacing[$0E]))
          else
            Dir := AimShots(ShortInt(Events^[SpriteRight].EFireX) + Integer(NowX),
              ShortInt(Events^[SpriteRight].EFireY) + Integer(NowY), Dir, Pacing[$0C], Boolean(Pacing[$0E]));
          if Pacing[$10] > Pacing[$0F] then
          begin
            Pacing[$10] := 0;
            NowX := Dir + Integer(NowX)
          end
        end;
        goto Done;
      K0B:  { falls while nothing is under it, else faces the player }
        begin
          if MaskClear(Widths[Frm] shr 1 + NowX, Integer(NowY) + 2 + YOff) then
            ParamA := 1
          else
            ParamA := 0;
          if ParamA > 0 then
          begin
            Inc(ParamA, Ord(OddFrame));
            if ParamA > 3 then
              ParamA := 3;
            Inc(NowY, ParamA);
            if not MaskClear(Widths[Frm] shr 1 + NowX, Integer(NowY) + 2 + YOff) then
              ParamA := 0
          end
          else if Integer(NowX) < PlayerX then
            Dir := 1
          else if Integer(NowX) > PlayerX then
            Dir := -1
          else
            Dir := 0
        end;
        goto Done;
      K0C:  { walks to and fro, turning at walls only }
        if Pacing[$10] > Pacing[$0F] then
        begin
          Pacing[$10] := 0;
          if Dir = -1 then
            if MaskClear(NowX - 1, YOff shr 1 + Integer(NowY)) then
            begin
              if Integer(NowX) > 1 then
                Dec(NowX)
            end
            else
              Dir := 1
          else if MaskClear(Widths[Frm] + NowX + 1, YOff shr 1 + Integer(NowY)) then
          begin
            if Widths[Frm] + Integer(NowX) < $7AF then
              Inc(NowX)
          end
          else
            Dir := -1
        end;
        goto Done;
      K0D:  { goes up and down, turning at what blocks it }
        if Pacing[$10] > Pacing[$0F] then
        begin
          Pacing[$10] := 0;
          if Dir = -1 then
            if MaskClear(NowX + 4, NowY - 1) and (Integer(NowY) > 1) then
              Dec(NowY)
            else
              Dir := 1
          else if MaskClear(NowX + 4, Integer(NowY) + YOff + 1) and (Integer(NowY) + YOff < $7FF) then
            Inc(NowY)
          else
            Dir := -1
        end;
        goto Done;
      K0E:  { paces the template's ParamA either side of where it was placed, through anything }
        if Pacing[$10] > Pacing[$0F] then
        begin
          Pacing[$10] := 0;
          if Dir = -1 then
          begin
            Dec(NowX);
            Inc(ParamF);
            if ParamF > ParamA then  { Templ[Slot]: an added object reads the template numbered as its index }
            begin
              NowX := Objects[I].ObjX - Templ[Objects[I].Slot].ParamA;
              ParamA := Templ[Objects[I].Slot].ParamA shl 1;
              ParamF := 0;
              Dir := 1
            end
          end
          else
          begin
            Inc(NowX);
            Inc(ParamF);
            if ParamF > ParamA then
            begin
              NowX := Templ[Objects[I].Slot].ParamA + Objects[I].ObjX;
              ParamA := Templ[Objects[I].Slot].ParamA shl 1;
              ParamF := 0;
              Dir := -1
            end
          end
        end;
        goto Done;
      K0F:  { goes up or down toward the player's height, facing the player }
        begin
          if Pacing[$10] > Pacing[$0F] then
          begin
            Pacing[$10] := 0;
            if Integer(NowY) > PlayerY then
            begin
              if MaskClear(NowX + 3, NowY - 1) and (Integer(NowY) > 1) then
                Dec(NowY)
            end
            else if Integer(NowY) < PlayerY then
              if MaskClear(NowX + 3, Integer(NowY) + YOff + 1) and (Integer(NowY) + YOff < $7FF) then
                Inc(NowY)
          end;
          if Integer(NowX) > PlayerX then
            Dir := -1
          else
            Dir := 1
        end;
        goto Done;
      K10:  { flies along Dir; let go once well out of view, its place free to make it again }
        if Pacing[$10] > Pacing[$0F] then
        begin
          Inc(NowX, Dir);
          if (Integer(NowX) > ViewX + $9F) or (Integer(NowX) + $50 < ViewX) then
          begin
            ObjectUsed[I] := 0;
            TMarks(SpawnMarks^)[TileX, TileY] := 0
          end;
          Pacing[$10] := 0
        end;
        goto Done;
      K14:  { nothing but its step count }
        if Pacing[$10] > Pacing[$0F] then
          Pacing[$10] := 0;
        goto Done;
      K15: ObjectDrawn := 1;
        goto Done;
      K16:  { falls 4 a frame, back near its place once below the view; drops shots from the view's top near it }
        begin
          if Pacing[$10] > Pacing[$0F] then
          begin
            Pacing[$10] := 0;
            FireWeapon(Integer(NowX) - 8 + Random($40), ViewY + 4, 0, Pacing[$0C], 0)
          end;
          Inc(NowY, 4);
          if ViewY + $A7 < Integer(NowY) then
          begin
            NowX := Random($40) + ObjX;
            NowY := ObjY
          end
        end;
        goto Done;
      K18:  { falls 2 where it can and walks along Dir, climbing 4 and turning at what blocks it,
          ever slower; still while ParamF is set }
        if (Pacing[$10] > Pacing[$0F]) and (ParamF = 0) then
        begin
          Pacing[$10] := 0;
          if MaskClear(NowX + 1, Integer(NowY) + YOff) then
            Inc(NowY, 2);
          if TimerTicks and $7F = 0 then
            Inc(Pacing[$0F]);
          if Dir = -1 then
            if MaskClear(NowX, NowY + 6) then
              Dec(NowX)
            else
            begin
              Dec(NowY, 4);
              Dir := 1
            end
          else if Dir = 1 then
            if MaskClear(NowX + 2, NowY + 6) then
              Inc(NowX)
            else
            begin
              Dec(NowY, 4);
              Dir := -1
            end
        end;
        goto Done;
      K1A:  { while ParamB is 1 it shows event ParamA once through (see Animate), else SpriteRight }
        if ParamB = 1 then
          Sprite := ParamA
        else
          Sprite := SpriteRight;
        goto Done;
      K1B:  { faces the player and keeps to the water's surface while that is in view, else to its place }
        begin
          if Integer(NowX) < PlayerX then
            Dir := 1
          else if Integer(NowX) > PlayerX then
            Dir := -1
          else
            Dir := 0;
          OldY := NowY;
          if (WaterLevel > ViewY) and (ViewY + $A7 > WaterLevel) then
          begin
            NowY := WaterLevel - YOff;
            if Integer(NowY) > OldY then
              NowY := OldY + 1
            else if Integer(NowY) < OldY then
              NowY := OldY - 1;
            if not MaskClear(NowX, Integer(NowY) + YOff) then
              NowY := OldY
          end
          else
            NowY := ObjY + $20 - YOff
        end;
        goto Done;
      K1C:
        begin
          MoveChain(I);
          ObjectDrawn := 1
        end;
        goto Done;
      K1D: Wheel(I);
        goto Done;
      K1E: SwingWheel(I);
        goto Done;
      K1F: GoRound(I);
        goto Done;
      K20: Swing(I);
        goto Done;
      K21:  { follows the player while the player faces away from it }
        if Pacing[$10] > Pacing[$0F] then
        begin
          Pacing[$10] := 0;
          if (PlayerX - $B > Integer(NowX)) and FacingRight then
          begin
            Inc(NowX);
            Dir := 1;
            if PlayerY - $20 > Integer(NowY) then
              Inc(NowY)
            else if PlayerY + $20 < Integer(NowY) then
              Dec(NowY)
          end
          else if (PlayerX + $A < Integer(NowX)) and not FacingRight then
          begin
            Dec(NowX);
            Dir := -1;
            if PlayerY - $20 > Integer(NowY) then
              Inc(NowY)
            else if PlayerY + $20 < Integer(NowY) then
              Dec(NowY)
          end
        end;
        goto Done;
      K22:  { jumps up from its place (ParamA the speed, ParamB the frames' rest between), with its sound }
        begin
          if Pacing[$10] > Pacing[$0F] then
          begin
            Pacing[$10] := 0;
            if ParamE = 1 then
            begin
              PlayEffectAt(Sound, Integer(NowX) - ViewX);
              ParamE := 0;
              Dir := -ParamA;
              ParamD := 0
            end
          end;
          Inc(ParamD);
          if ParamD and 3 = 0 then
            Inc(Dir);
          if Dir > 5 then
            Dir := 5;
          Inc(NowY, Dir);
          if Integer(NowY) >= ObjY then
          begin
            NowY := ObjY;
            if ParamB > 0 then
              Dec(ParamB)
            else
            begin
              ParamB := Templ[Slot].ParamB;
              ParamE := 1
            end
          end
        end;
        goto Done;
      K23:  { walks toward the player while the player faces away from it, not past walls or edges }
        if Pacing[$10] > Pacing[$0F] then
        begin
          Pacing[$10] := 0;
          if (PlayerX + $A < Integer(NowX)) and not FacingRight then
          begin
            if MaskClear(NowX - 1, YOff shr 1 + Integer(NowY)) and
              not MaskClear(NowX - 1, Integer(NowY) + YOff + 2) and (Integer(NowX) > 1) then
            begin
              Dec(NowX);
              Dir := -1
            end
          end
          else if (Integer(NowX) + $A < PlayerX) and FacingRight then
            if MaskClear(Widths[Frm] + NowX, YOff shr 1 + Integer(NowY)) and
              not MaskClear(Widths[Frm] + NowX, Integer(NowY) + 2 + YOff) and (Integer(NowX) < $FA6) then
            begin
              Inc(NowX);
              Dir := 1
            end
        end;
        goto Done;
      K24:  { as K04, but on the ground it turns toward a player more than $1E away }
        begin
          if ParamA > 0 then
          begin
            if ParamA = 1 then
              Inc(NowX, Dir);
            Inc(ParamA, Ord(OddFrame));
            if ParamA > 3 then
              ParamA := 3;
            Inc(NowY, ParamA);
            if not MaskClear(Widths[Frm] shr 1 + NowX, Integer(NowY) + 2 + YOff) then
              ParamA := 0
          end;
          if Pacing[$10] > Pacing[$0F] then
          begin
            Pacing[$10] := 0;
            if Dir = -1 then
              if MaskClear(Widths[Frm] shr 1 + NowX, Integer(NowY) + 2 + YOff) then
              begin
                if ParamA = 0 then
                  ParamA := 1
              end
              else
              begin
                if PlayerX - $1E > Integer(NowX) then
                  Dir := 1;
                ParamA := 0;
                if MaskClear(NowX, YOff shr 1 + Integer(NowY)) and (Integer(NowX) > 1) then
                  Dec(NowX)
                else
                  Dir := 1
              end
            else if MaskClear(Widths[Frm] shr 1 + NowX, Integer(NowY) + 2 + YOff) then
            begin
              if ParamA = 0 then
                ParamA := 1
            end
            else
            begin
              if PlayerX + $1E < Integer(NowX) then
                Dir := -1;
              ParamA := 0;
              if MaskClear(Widths[Frm] + NowX, YOff shr 1 + Integer(NowY)) and (Integer(NowX) < $FA6) then
                Inc(NowX)
              else
                Dir := -1
            end
          end
        end;
        goto Done;
      K27:  { while stood on (or the player is in line with it), after ParamA frames it sinks, ever faster to 6 }
        if (Role = 6) and OnPlatform and (PlatformObject = I) or
          (PlayerX - 4 < Integer(NowX)) and (PlayerX + 8 > Integer(NowX)) then
        begin
          if ParamB >= ParamA then
          begin
            if ParamB = ParamA then
              PlayEffectAt(Sound, Integer(NowX) - ViewX);
            if OddFrame then
            begin
              Inc(ParamC);
              if ParamC > 6 then
                ParamC := 6
            end;
            Inc(NowY, ParamC)
          end
          else
            Inc(ParamB)
        end
        else
          ParamB := 0;
        goto Done;
      K29: Plunge(I, Frm, YOff);
        goto Done;
      K2A:  { drawn as one of the level's four cycling sprites (CycleSprite), as a spark }
        begin
          with Sparks[SparkCount] do
          begin
            SKind := CycleSprite + ViewPixelX and 3;
            SX := NowX;
            SY := NowY - 2;
            SMode := $FA;
            SColor := ObjectColor
          end;
          Inc(SparkCount);
          ObjectDrawn := 1
        end;
        goto Done;
      K2B:  { the same, drawn in another mode }
        begin
          with Sparks[SparkCount] do
          begin
            SKind := CycleSprite + ViewPixelX and 3;
            SX := NowX;
            SY := NowY - 2;
            SMode := $F9;
            SColor := ObjectColor
          end;
          Inc(SparkCount);
          ObjectDrawn := 1
        end;
        goto Done;
      K2C: Boss(I);
        goto Done;
      K2E: Stomper(I, ObjectColor);
        goto Done;
      K2F:  { goes along Dir and is let go at a wall; while falling it is drawn with its firing events }
        begin
          if Dir < 0 then
            if MaskClear(Integer(NowX) - ShortInt(Events^[Sprite].EPartX[Frm]) - 1, NowY) then
              Dec(NowX)
            else
              ObjectUsed[I] := 0
          else if MaskClear(Widths[Frm] + NowX + 1, NowY) then
            Inc(NowX)
          else
            ObjectUsed[I] := 0;
          if MaskClear(NowX, Integer(NowY) + YOff + 4) then
          begin
            Inc(NowY, 4);
            if Dir < 0 then
              PutSprite(FireSprites[$1E] and $7F, NowX, NowY, ObjFrame, ObjectSubX, ObjectColor)
            else
              PutSprite(FireSprites[$1F] and $7F, NowX, NowY, ObjFrame, ObjectSubX, ObjectColor);
            ObjectDrawn := 1
          end
        end;
        goto Done;
      K30: Layer(I);
        goto Done;
      K31: Crawl(Frm, YOff, I);
        goto Done;
      K32:  { thrown: flies along Dir and bounces, each bounce lower and shaking the view; at a wall
          it bursts (BurstLeft) }
        begin
          if ParamF = 0 then
          begin
            ParamF := 1;
            ParamE := $F8;
            ParamA := $F8
          end;
          if OddFrame and (ShortInt(ParamA) < 8) then
            Inc(ParamA);
          Inc(NowY, ShortInt(ParamA));
          if not MaskClear(NowX + 4, NowY) then
          begin
            Inc(ParamE);
            ParamA := ParamE;
            ParamD := 2
          end;
          if Dir < 0 then
          begin
            Dec(NowX, Byte(OddFrame) + 1);
            if not MaskClear(NowX, NowY - $14) then
            begin
              ParamC := 2;
              ObjectUsed[I] := 0;
              AddEffect(NowX, NowY, BurstLeft, 0)
            end
          end
          else
          begin
            Inc(NowX, Byte(OddFrame) + 1);
            if not MaskClear(NowX + 6, NowY - $14) then
            begin
              ParamC := 2;
              ObjectUsed[I] := 0;
              AddEffect(NowX, NowY, BurstLeft, 0)
            end
          end;
          if ParamC > 0 then
          begin
            Dec(ParamC);
            ShakeX := Random($11) + -8
          end;
          if ParamD > 0 then
          begin
            Dec(ParamD);
            ShakeY := Random($11) + -8
          end
        end;
        goto Done;
      K33: Egg(YOff, I);
        goto Done;
      K34: Leaper(I, YOff);
        goto Done;
      K35:  { under water: walks to and fro on its ledge; out of it, still and drawn as ParamA or ParamB }
        if Integer(NowY) + YOff - 3 > WaterLevel then
        begin
          if Pacing[$10] > Pacing[$0F] then
          begin
            Pacing[$10] := 0;
            if Dir = -1 then
              if MaskClear(NowX - 1, Integer(NowY) + 2 + YOff shr 1) and
                not MaskClear(NowX - 1, Integer(NowY) + 2 + YOff) and (Integer(NowX) > 1) then
                Dec(NowX)
              else
                Dir := 1
            else if MaskClear(Widths[Frm] + NowX, Integer(NowY) + 2 + YOff shr 1) and
              not MaskClear(Widths[Frm] + NowX, Integer(NowY) + 2 + YOff) and (Integer(NowX) < $FA6) then
              Inc(NowX)
            else
              Dir := -1
          end
        end
        else
        begin
          if Dir < 0 then
            PutSprite(ParamA, NowX, NowY, ObjFrame, ObjectSubX, ObjectColor)
          else
            PutSprite(ParamB, NowX, NowY, ObjFrame, ObjectSubX, ObjectColor);
          ObjectDrawn := 1
        end;
        goto Done;
      K36:  { under water: follows path ParamC, not above the surface; out of it, drawn as ParamA or ParamB }
        if Integer(NowY) + YOff - 3 > WaterLevel then
        begin
          if (Pacing[$10] > Pacing[$0F]) or (ParamF < 2) or (ParamF > Paths[ParamC, 0]) then
          begin
            Pacing[$10] := 0;
            OldX := NowX;
            OldY := NowY;
            if ParamF >= Paths[ParamC, 0] then
              ParamF := 2
            else if ParamF < 2 then
              ParamF := 2
            else
              Inc(ParamF);
            NowX := Objects[I].ObjX + ShortInt(Paths[ParamC, ParamF] shr 8);
            NowY := Objects[I].ObjY + ShortInt(Paths[ParamC, ParamF] and $FF);
            if Integer(NowY) < WaterLevel then
              NowY := WaterLevel;
            if Integer(NowX) > OldX then
              Dir := 1
            else if Integer(NowX) < OldX then
              Dir := -1
          end
        end
        else
        begin
          if not MaskClear(Widths[Frm] shr 1 + NowX, Integer(NowY) + 2 + YOff) then
            Inc(NowY);
          if Dir < 0 then
            PutSprite(ParamA, NowX, NowY, ObjFrame, ObjectSubX, ObjectColor)
          else
            PutSprite(ParamB, NowX, NowY, ObjFrame, ObjectSubX, ObjectColor);
          ObjectDrawn := 1
        end;
        goto Done;
      K37:  { turns to face the player every ParamA frames }
        if ParamB < ParamA then
          Inc(ParamB)
        else
        begin
          ParamB := 0;
          if Integer(NowX) < PlayerX then
            Dir := 1
          else if Integer(NowX) > PlayerX then
            Dir := -1
          else
            Dir := 0
        end;
        goto Done;
      K38:  { faces the player; a player in its column just above it is drawn in and held ParamA
          frames, then thrown up with its sound; then it rests $C8 frames }
        begin
          if Integer(NowX) < PlayerX then
            Dir := 1
          else if Integer(NowX) > PlayerX then
            Dir := -1
          else
            Dir := 0;
          if ParamB = $FF then
          begin
            Dec(ParamF);
            if ParamF = 0 then
              ParamB := 0
          end
          else if ParamB = 0 then
          begin
            if ((PlayerX + 3) shr 2 = (Widths[Frm] shr 1 + Integer(NowX)) shr 2) and (Integer(NowY) - $40 < PlayerY)
              and (PlayerY < Integer(NowY)) then
            begin
              if PlayerX > Integer(NowX) then
                Dec(PlayerX)
              else if PlayerX < Integer(NowX) then
                Inc(PlayerX);
              PlayerSpeedX := 0;
              if PlayerY < Integer(NowY) then
                if ParamC + PlayerY > Integer(NowY) then
                begin
                  ParamB := ParamA;
                  PlayerY := NowY
                end
                else
                begin
                  Inc(PlayerY, 3);
                  PlayerSpeedY := 2
                end
            end
          end
          else
          begin
            PlayerY := NowY;
            PlayerX := NowX;
            PlayerSpeedX := 0;
            PlayerSpeedY := 0;
            Dec(ParamB);
            if ParamB = 0 then
            begin
              ParamB := $FF;
              ParamF := $C8;
              PlayerY := NowY - 6;
              JumpSpeed := -$F;
              KeyedJump := False;
              KnockedBack := False;
              IdleTime := 0;
              PlayEffect(Sound)
            end
          end
        end;
        goto Done;
      K39:  { out of the water: hidden and not firing; under water: faces the player and fires in
          bursts, ParamA frames long }
        if Integer(NowY) + YOff < WaterLevel then
        begin
          Pacing[$0E] := 0;
          ObjectDrawn := 1
        end
        else
        begin
          if Integer(NowX) < PlayerX then
            Dir := 1
          else if Integer(NowX) > PlayerX then
            Dir := -1
          else
            Dir := 0;
          Inc(ParamF);
          if Templ[Slot].Pacing[$0D] < ParamF then
          begin
            if OddFrame then
              Pacing[$0E] := Pacing[$0D] + 2
            else
              Pacing[$0E] := 0;
            if ParamF > Templ[Slot].Pacing[$0D] + ParamA then
              ParamF := 0
          end
          else
            Pacing[$0E] := 0
        end;
        goto Done;
      K3A:  { rises like a bubble, sliding round what is above it and wobbling; let go when stuck or at the surface }
        begin
          if ParamA = 0 then
          begin
            ObjX := NowX shl 2;
            ParamA := 1
          end;
          if (Integer(NowY) > 0) and MaskClear(ObjX shr 2, NowY - 1) then
            Dec(NowY)
          else if MaskClear((ObjX - 1) shr 2, NowY - 1) then
          begin
            Dir := -1;
            Dec(ObjX);
            Dec(NowY)
          end
          else if MaskClear((ObjX + 1) shr 2, NowY - 1) then
          begin
            Dir := 1;
            Inc(ObjX);
            Dec(NowY)
          end
          else
            ObjectUsed[I] := 0;
          OldX := SineScale(8, (FrameCount shl 4 + I shl 7) + Integer(NowY)) + ObjX;
          NowX := OldX shr 2;
          ObjectSubX := OldX and 3;
          if Integer(NowY) < WaterLevel then
            ObjectUsed[I] := 0
        end;
        goto Done;
      K3B: Gunner(I);
        goto Done;
      K3C: Machine(I);
        goto Done;
      K3D: Swooper(I);
        goto Done;
      K3E: Blower(I);
        goto Done;
      K3F: Orbiter(I);
      Done:
        { a platform stood on gives its move to the player; an object far enough out of view is let go, its place
          free to make it again: platforms at a range of their own, others at one that narrows the more objects were
          out last frame; a boss is kept in LevelStyle 3 and 4 }
        if (LevelStyle < 3) or (Role <> 8) then
          if Role = 6 then
          begin
            if PlatformObject = I then
            begin
              PlatformStepX := (Integer(NowX) - PlatformStepX) shl 2 + PlatformSubStep;
              PlatformStepY := Integer(NowY) - PlatformStepY
            end;
            { with Objects[I] again inside with Objects[I], here and in the blocks below, as Objects[I].Slot and
              the like spelt out inside it above: the exe loads the object's address afresh there, which this
              spelling reproduces }
            with Objects[I] do
              if (Integer(NowX) + $78 < ViewX) or (Integer(NowY) + $C0 < ViewY) or (Integer(NowX) > ViewX + $C8) or
                (ViewY + $180 < Integer(NowY)) or (Integer(NowY) > $7FF) or (Integer(NowX) > $7FF) then
                with Objects[I] do
                begin
                  ObjectUsed[I] := 0;
                  TMarks(SpawnMarks^)[TileX, TileY] := 0;
                  if Kind = $15 then
                  begin
                    BlockSlotUsed[ParamF] := 0;
                    TilePtrs[ParamE] := BlockTilePtrs[ParamF];
                    TLevelWords(LevelMap^)[TileX, TileY] := ParamE + TLevelWords(LevelMap^)[TileX, TileY] and $FF00
                  end
                  else if Kind = $1C then
                    FreeChain(I)
                end
          end
          else if Integer(ObjectCount) > $1E then
          begin
            with Objects[I] do
              if (Integer(NowX) + $20 < ViewX) or (Integer(NowY) + $60 < ViewY) or (Integer(NowX) > ViewX + $68) or
                (ViewY + $120 < Integer(NowY)) or (Integer(NowY) > $7FF) or (Integer(NowX) > $7FF) then
                with Objects[I] do
                begin
                  ObjectUsed[I] := 0;
                  TMarks(SpawnMarks^)[TileX, TileY] := 0;
                  if Kind = $15 then
                  begin
                    BlockSlotUsed[ParamF] := 0;
                    TilePtrs[ParamE] := BlockTilePtrs[ParamF];
                    TLevelWords(LevelMap^)[TileX, TileY] := ParamE + TLevelWords(LevelMap^)[TileX, TileY] and $FF00
                  end
                  else if Kind = $1C then
                    FreeChain(I)
                end
          end
          else if Integer(ObjectCount) > $14 then
          begin
            with Objects[I] do
              if (Integer(NowX) + $30 < ViewX) or (Integer(NowY) + $80 < ViewY) or (Integer(NowX) > ViewX + $80) or
                (ViewY + $120 < Integer(NowY)) or (Integer(NowY) > $7FF) or (Integer(NowX) > $7FF) then
                with Objects[I] do
                begin
                  ObjectUsed[I] := 0;
                  TMarks(SpawnMarks^)[TileX, TileY] := 0;
                  if Kind = $15 then
                  begin
                    BlockSlotUsed[ParamF] := 0;
                    TilePtrs[ParamE] := BlockTilePtrs[ParamF];
                    TLevelWords(LevelMap^)[TileX, TileY] := ParamE + TLevelWords(LevelMap^)[TileX, TileY] and $FF00
                  end
                  else if Kind = $1C then
                    FreeChain(I)
                end
          end
          else if Integer(ObjectCount) > $A then
          begin
            with Objects[I] do
              if (Integer(NowX) + $50 < ViewX) or (Integer(NowY) + $A0 < ViewY) or (Integer(NowX) > ViewX + $A0) or
                (ViewY + $140 < Integer(NowY)) or (Integer(NowY) > $7FF) or (Integer(NowX) > $7FF) then
                with Objects[I] do
                begin
                  ObjectUsed[I] := 0;
                  TMarks(SpawnMarks^)[TileX, TileY] := 0;
                  if Kind = $15 then
                  begin
                    BlockSlotUsed[ParamF] := 0;
                    TilePtrs[ParamE] := BlockTilePtrs[ParamF];
                    TLevelWords(LevelMap^)[TileX, TileY] := ParamE + TLevelWords(LevelMap^)[TileX, TileY] and $FF00
                  end
                  else if Kind = $1C then
                    FreeChain(I)
                end
          end
          else if Integer(ObjectCount) > $5 then
          begin
            with Objects[I] do
              if (Integer(NowX) + $A0 < ViewX) or (Integer(NowY) + $C0 < ViewY) or (Integer(NowX) > ViewX + $F0) or
                (ViewY + $180 < Integer(NowY)) or (Integer(NowY) > $7FF) or (Integer(NowX) > $7FF) then
                with Objects[I] do
                begin
                  ObjectUsed[I] := 0;
                  TMarks(SpawnMarks^)[TileX, TileY] := 0;
                  if Kind = $15 then
                  begin
                    BlockSlotUsed[ParamF] := 0;
                    TilePtrs[ParamE] := BlockTilePtrs[ParamF];
                    TLevelWords(LevelMap^)[TileX, TileY] := ParamE + TLevelWords(LevelMap^)[TileX, TileY] and $FF00
                  end
                  else if Kind = $1C then
                    FreeChain(I)
                end
          end
          else
            with Objects[I] do
              if (Integer(NowX) + $140 < ViewX) or (Integer(NowY) + $140 < ViewY) or (Integer(NowX) > ViewX + $190) or
                (ViewY + $200 < Integer(NowY)) or (Integer(NowY) > $7FF) or (Integer(NowX) > $7FF) then
                with Objects[I] do
                begin
                  ObjectUsed[I] := 0;
                  TMarks(SpawnMarks^)[TileX, TileY] := 0;
                  if Kind = $15 then
                  begin
                    BlockSlotUsed[ParamF] := 0;
                    TilePtrs[ParamE] := BlockTilePtrs[ParamF];
                    TLevelWords(LevelMap^)[TileX, TileY] := ParamE + TLevelWords(LevelMap^)[TileX, TileY] and $FF00
                  end
                  else if Kind = $1C then
                    FreeChain(I)
                end;
        if ObjectDrawn = 0 then
          if Dir < 0 then
            PutSprite(Sprite, NowX, NowY, ObjFrame, ObjectSubX, ObjectColor)
          else
            PutSprite(SpriteRight, NowX, NowY, ObjFrame, ObjectSubX, ObjectColor)
      end;
  ObjectCount := ObjectsCounted
end;

end.
