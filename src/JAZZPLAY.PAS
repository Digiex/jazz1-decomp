{ JazzPlay: part of Jazz Jackrabbit 1.3's game play (JAZZ.EXE, 9:0002-21DA): the map's masks, the player
being hit, new objects, particles, effects and shots. Reconstructed from the executable's code. }
unit JazzPlay;

{$F+,G+,S-,R-,I-}

interface

function MaskClear(X, Y: Word): Boolean;
procedure HitPlayer;
procedure AddObject(Template: Integer; X, Y: Word; Flags: Integer);
procedure AddParticle2(X, Y: Integer; Kind: Word);
procedure AddParticle1(X, Y, DX, DY: Integer; Kind: Word);
procedure AddParticle4(X, Y: Integer; DX, DY: ShortInt; Kind: Word);
procedure AddParticle0(X, Y: Integer; DX, DY: ShortInt; Kind: Word);
procedure AddParticle3(X, Y: Integer; DX, DY: ShortInt; Kind: Word);
procedure MoveParticles;
procedure AddEffect(X, Y: Integer; Kind, Flags: Word);
procedure DrawEffects;
function AimShots(X, Y, Dir: Integer; W: Byte; Waiting: Boolean): Integer;
procedure FireWeapon(X, Y, Dir: Integer; W, ByPlayer: Byte);
procedure MoveShots;

implementation

uses JazzVga, Crt, JazzData, JazzSfx, Sprites, JazzTile;

var
  Events: ^TEventList absolute EventData;

{ 9:0002. True where the tile at X, Y (level units) has no mask bit there. }
function MaskClear(X, Y: Word): Boolean; assembler;
asm
  les si,DrawMap
  mov ax,X
  and ax,$7FF
  shr ax,3
  shl ax,7
  add si,ax
  mov ax,Y
  and ax,$7FF
  shr ax,5
  shl ax,1
  add si,ax
  mov bx,es:[si]
  xor bh,bh
  shl bx,3
  mov si,MaskOffset
  add si,bx
  mov bx,Y
  and bx,$1F
  shr bx,2
  add si,bx
  mov cx,X
  and cl,7
  mov al,1
  shl al,cl
  mov bl,[si]
  and bl,al
  mov al,1
  je @1
  xor al,al
@1:
end;

{ 9:0056. The player is hit, unless dying, coming back, invincible, just hit or Ending is set: knocked back
  (when no guard is left) and safe for $78 frames; the hit takes the bird (rewriting its trail so that it
  flies off), else the power-up, else a guard, else 8 of the health. }
procedure HitPlayer;
var
  TrailY, TrailX, I: Integer;
begin
  if (DyingTime > 0) or (RespawnTime > 0) or (InvincibleTime <> 0) or JustHit or (Ending <> 0) then
    Exit;
  if GuardCount < 1 then
  begin
    JustHit := True;
    JumpStyle := 10;
    IdleTime := 0;
    KnockedBack := True;
    KnockFacingRight := FacingRight;
    if FacingRight then
      PlayerSpeedX := -4
    else
      PlayerSpeedX := 4;
    JumpSpeed := -5;
    KeyedJump := False
  end;
  InvincibleTime := $78;
  HurtTime := $79;
  if BirdState <> 0 then
  begin
    if FacingRight then
      PlayEffectAt(BirdLostEffect, $14)
    else
      PlayEffectAt(BirdLostEffect, $3C);
    BirdState := -1;
    TrailX := MemW[BufferSelectors[1]:BirdTrailPos shl 2 + $F000];
    TrailY := MemW[BufferSelectors[1]:BirdTrailPos shl 2 + $F002];
    for I := 0 to $1F do
    begin
      BirdTrailPos := (BirdTrailPos + 1) and $1F;
      MemW[BufferSelectors[1]:BirdTrailPos shl 2 + $F000] := TrailX;
      MemW[BufferSelectors[1]:BirdTrailPos shl 2 + $F002] := TrailY;
      Dec(TrailX, 4);
      Dec(TrailY, 2)
    end
  end
  else if PowerUp <> 0 then
    PowerUp := 0
  else if GuardCount > 0 then
    Dec(GuardCount)
  else
  begin
    Dec(PlayerHealth, 8);
    if FacingRight then
      PlayEffectAt(HurtEffect, $14)
    else
      PlayEffectAt(HurtEffect, $3C)
  end
end;

{ 9:01C2. Template number Template at (X, Y), facing Flags, into the first free of the 48 objects; its slot is
  also left in PlatformObject, and in its Slot (a level's own objects keep the template's number there). Flags
  is not called Dir: inside the with below that name would be the object's own field. }
procedure AddObject(Template: Integer; X, Y: Word; Flags: Integer);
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
        Dir := Flags;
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

{ 9:02A4. AddParticleN puts a particle of mode N into the first free of the eight (none free: nothing);
  MoveParticles moves each mode its own way. Mode 2 starts at rest; modes 0, 3 and 4 drop bit 7 of Kind. }
procedure AddParticle2(X, Y: Integer; Kind: Word);
begin
  ParticleIndex := 0;
  repeat
    with Particles[ParticleIndex] do
      if PKind = 0 then
      begin
        PX := X;
        PY := Y;
        PDY := 0;
        PKind := Kind;
        PMode := 2;
        PFrame := 0;
        Exit
      end;
    Inc(ParticleIndex)
  until ParticleIndex > 7
end;

{ 9:02F3. Mode 1. }
procedure AddParticle1(X, Y, DX, DY: Integer; Kind: Word);
begin
  ParticleIndex := 0;
  repeat
    with Particles[ParticleIndex] do
      if PKind = 0 then
      begin
        PX := X;
        PY := Y;
        PDX := DX;
        PDY := DY;
        PKind := Kind;
        PMode := 1;
        PFrame := 0;
        Exit
      end;
    Inc(ParticleIndex)
  until ParticleIndex > 7
end;

{ 9:034B. Mode 4. }
procedure AddParticle4(X, Y: Integer; DX, DY: ShortInt; Kind: Word);
begin
  ParticleIndex := 0;
  repeat
    with Particles[ParticleIndex] do
      if PKind = 0 then
      begin
        PX := X;
        PY := Y;
        PDX := DX;
        PDY := DY;
        PKind := Kind and $7F;
        PMode := 4;
        PFrame := 0;
        Exit
      end;
    Inc(ParticleIndex)
  until ParticleIndex > 7
end;

{ 9:03A6. Mode 0. }
procedure AddParticle0(X, Y: Integer; DX, DY: ShortInt; Kind: Word);
begin
  ParticleIndex := 0;
  repeat
    with Particles[ParticleIndex] do
      if PKind = 0 then
      begin
        PX := X;
        PY := Y;
        PDX := DX;
        PDY := DY;
        PKind := Kind and $7F;
        PMode := 0;
        PFrame := 0;
        Exit
      end;
    Inc(ParticleIndex)
  until ParticleIndex > 7
end;

{ 9:0401. Mode 3. }
procedure AddParticle3(X, Y: Integer; DX, DY: ShortInt; Kind: Word);
begin
  ParticleIndex := 0;
  repeat
    with Particles[ParticleIndex] do
      if PKind = 0 then
      begin
        PX := X;
        PY := Y;
        PDX := DX;
        PDY := DY;
        PKind := Kind and $7F;
        PMode := 3;
        PFrame := 0;
        Exit
      end;
    Inc(ParticleIndex)
  until ParticleIndex > 7
end;

{ 9:045C. The particles move and are drawn: modes 0, 1, 3 and 4 fall and end below the view, mode 2 rises and
  ends above it; mode 1 is left as a spark instead (colour $80 on even frames only). Modes 0 and 2 step their
  frame on odd frames, mode 0 then ending after its last; mode 3 steps it every frame but takes gravity on odd
  frames only; mode 4 keeps its frame and is moved and drawn on odd frames only. }
procedure MoveParticles;
var
  Unused, I: Integer;
begin
  if OddFrame then
  begin
    for I := 0 to 7 do
      with Particles[I] do
        if PKind <> 0 then
          case PMode of
            0:
              begin
                Inc(PX, PDX);
                Inc(PY, PDY);
                if PDY < 6 then
                  Inc(PDY, Gravity);
                if ViewY + $A7 < PY then
                  PKind := 0
                else
                begin
                  PutSprite(PKind, PX, PY, PFrame, 0, $80);
                  Inc(PFrame);
                  if Events^[PKind].EFrames <= PFrame then
                    PKind := 0
                end
              end;
            1:
              begin
                Inc(PX, PDX);
                Inc(PY, PDY);
                if PDY < 6 then
                  Inc(PDY);
                if ViewY + $A7 < PY then
                  PKind := 0
                else
                begin
                  with Sparks[SparkCount] do
                  begin
                    SKind := PKind;
                    SX := PX;
                    SY := PY
                  end;
                  Inc(SparkCount)
                end
              end;
            2:
              begin
                Dec(PY, PDY);
                if PDY < 6 then
                  Inc(PDY, Gravity);
                if PY + 10 < ViewY then
                  PKind := 0
                else
                begin
                  PutSprite(PKind, PX, PY, PFrame, 0, $80);
                  Inc(PFrame)
                end
              end;
            3:
              begin
                Inc(PX, PDX);
                Inc(PY, PDY);
                if PDY < 4 then
                  Inc(PDY, Gravity);
                if ViewY + $A7 < PY then
                  PKind := 0
                else
                begin
                  PutSprite(PKind, PX, PY, PFrame, 0, $80);
                  Inc(PFrame)
                end
              end;
            4:
              begin
                Inc(PX, PDX);
                Inc(PY, PDY);
                if PDY < 6 then
                  Inc(PDY);
                if ViewY + $A7 < PY then
                  PKind := 0
                else
                  PutSprite(PKind, PX, PY, PFrame, 0, $80)
              end
          end
  end
  else
    for I := 0 to 7 do
      with Particles[I] do
        if PKind <> 0 then
          case PMode of
            0:
              begin
                Inc(PX, PDX);
                Inc(PY, PDY);
                if PDY < 6 then
                  Inc(PDY, Gravity);
                if ViewY + $A7 < PY then
                  PKind := 0
                else
                  PutSprite(PKind, PX, PY, PFrame, 0, $80)
              end;
            1:
              begin
                Inc(PX, PDX);
                Inc(PY, PDY);
                if PDY < 6 then
                  Inc(PDY);
                if ViewY + $A7 < PY then
                  PKind := 0
                else
                begin
                  with Sparks[SparkCount] do
                  begin
                    SKind := PKind;
                    SX := PX;
                    SY := PY;
                    SColor := $80
                  end;
                  Inc(SparkCount)
                end
              end;
            2:
              begin
                Dec(PY, PDY);
                if PDY < 6 then
                  Inc(PDY, Gravity);
                if PY + 10 < ViewY then
                  PKind := 0
                else
                  PutSprite(PKind, PX, PY, PFrame, 0, $80)
              end;
            3:
              begin
                Inc(PX, PDX);
                Inc(PY, PDY);
                if ViewY + $A7 < PY then
                  PKind := 0
                else
                begin
                  PutSprite(PKind, PX, PY, PFrame, 0, $80);
                  Inc(PFrame)
                end
              end
          end
end;

{ 9:0883. Kind with bit 7 set: six particles thrown; else into the first free of the 16 effects, Flags' bit 7
  kept with it. The search looks at a 17th, past the end (EffectFrame[0]), as in the exe. }
procedure AddEffect(X, Y: Integer; Kind, Flags: Word);
var
  I: Integer;
begin
  if Kind and $80 = $80 then
    for I := 0 to 5 do
      AddParticle0(X, Y, 1 - I mod 3, 3 - Random(6), Kind)
  else
  begin
    I := -1;
    repeat
      Inc(I);
      if EffectKind[I] = 0 then
      begin
        EffectFrame[I] := 0;
        EffectKind[I] := Flags and $80 + Kind;
        EffectX[I] := X;
        EffectY[I] := Y;
        Exit
      end
    until I > 15
  end
end;

{ 9:0921. The effects are drawn; on odd frames they also step their frame and end after the last. Those with
  bit 7 are drawn on odd frames only. }
procedure DrawEffects;
var
  Unused, I: Integer;
begin
  if OddFrame then
    for I := 0 to 15 do
    begin
      if EffectKind[I] > 0 then
      begin
        PutSprite(EffectKind[I] and $7F, EffectX[I], EffectY[I], EffectFrame[I], 0, EffectKind[I] and $80);
        Inc(EffectFrame[I]);
        if Events^[EffectKind[I] and $7F].EFrames <= EffectFrame[I] then
          EffectKind[I] := 0
      end
    end
  else
    for I := 0 to 15 do
      if (EffectKind[I] > 0) and (EffectKind[I] < $80) then
        PutSprite(EffectKind[I] and $7F, EffectX[I], EffectY[I], EffectFrame[I], 0, EffectKind[I] and $80)
end;

{ 9:0A48. An enemy at (X, Y) facing Dir aims weapon W at the player: below the player it only turns toward a
  player more than 40 away and returns Dir. Else barrels 0 and 1, when they point its way (any way if the weapon's
  kind is not 0 or Dir is 0) and Waiting is false, fire if their shot would meet the player; it returns the step
  (-1 to 1) that brings the nearer miss onto the player. The shots keep the slot's old ShotFuse and ShotBounces,
  and the player's distance across and the foot's distance down are worked out but never read. }
function AimShots(X, Y, Dir: Integer; W: Byte; Waiting: Boolean): Integer;
var
  BarrelDX, BarrelDY, DistX, DistY, Unused1, FootDY, Miss0, Miss1, Step, Unused2, Unused3, Free: Integer;
  Mask: Byte;

  { 9:0A13. The first free of the 16 shots, or $FF. }
  procedure FindShot; near;
  begin
    Free := 0;
    repeat
      if Shots[Free].ShotKind = 0 then
        Exit;
      Inc(Free)
    until Free > 15;
    Free := $FF
  end;

begin
  DistY := PlayerY - Y;
  FootDY := PlayerY + $1F - Y;
  DistX := PlayerX - X;
  if Y > PlayerY then
  begin
    if X - PlayerX < -40 then
      Dir := 1
    else if X - PlayerX > 40 then
      Dir := -1;
    AimShots := Dir;
    Exit
  end;
  if (Weapons[W].Kind <> 0) or (Dir = 0) then
    Mask := 0
  else
    Mask := $80;
  Dir := Mask and Dir;
  BarrelDX := Weapons[W].DX[0];
  BarrelDY := Weapons[W].DY[0];
  { no check for a barrel's DY of 0 (a division by zero), here or below }
  Miss0 := DistY * BarrelDX div BarrelDY;
  if not Waiting and (Weapons[W].Shot[0] <> 0) and (Weapons[W].DX[0] and Mask = Dir) then
  begin
    FindShot;
    if (Free <> $FF) and (X + Miss0 > PlayerX) and (X + Miss0 < PlayerX + 10) then
      with Shots[Free] do
      begin
        ShotX := X;
        ShotY := Y;
        ShotKind := Weapons[W].Shot[0];
        ShotDX := BarrelDX;
        ShotDY := BarrelDY;
        ShotFlags := Weapons[W].Style[0] + W
      end
  end;
  BarrelDX := Weapons[W].DX[1];
  BarrelDY := Weapons[W].DY[1];
  Miss1 := DistY * BarrelDX div BarrelDY;
  if not Waiting and (Weapons[W].Shot[1] <> 0) and (Weapons[W].DX[1] and Mask = Dir) then
  begin
    FindShot;
    if (Free <> $FF) and (X + Miss1 > PlayerX) and (X + Miss1 < PlayerX + 10) then
      with Shots[Free] do
      begin
        ShotX := X;
        ShotY := Y;
        ShotKind := Weapons[W].Shot[1];
        ShotDX := Weapons[W].DX[1];
        ShotDY := Weapons[W].DY[1];
        ShotFlags := Weapons[W].Style[1] + W
      end
  end;
  Miss0 := (X + Miss0 - (PlayerX + 4)) div 2;
  Miss1 := (X + Miss1 - (PlayerX + 4)) div 2;
  if Abs(Miss0) > Abs(Miss1) then
    Step := -Miss1
  else
    Step := -Miss0;
  if Step < -1 then
    Step := -1
  else if Step > 1 then
    Step := 1;
  AimShots := Step
end;

{ 9:0D72. Each barrel of weapon W that points along Dir (or straight up or down) fires a shot, or throws an
  object; ByPlayer 1 marks the shots the player's. Kinds 2 and 3 throw up one falling shot of a random barrel's kind
  (kind 3 straight up); kind 4's shots bounce, taking a quarter of the player's speed. }
procedure FireWeapon(X, Y, Dir: Integer; W, ByPlayer: Byte);
var
  Unused, Free: Integer;
  Bounce, Mask, Flags: Byte;

  { 9:0D3D. The first free of the 16 shots, or $FF. }
  procedure FindShot; near;
  begin
    Free := 0;
    repeat
      if Shots[Free].ShotKind = 0 then
        Exit;
      Inc(Free)
    until Free > 15;
    Free := $FF
  end;

begin
  Flags := ByPlayer shl 5 + W;
  if (Weapons[W].Kind <> 0) or (Dir = 0) then
    Mask := 0
  else
    Mask := $80;
  if Weapons[W].Kind in [2..3] then
  begin
    FindShot;
    if Free <> $FF then
      with Shots[Free] do
      begin
        ShotX := X;
        ShotY := Y;
        case Random(4) of
          0: ShotKind := Weapons[W].Shot[1];
          1: ShotKind := Weapons[W].Shot[2];
          2: ShotKind := Weapons[W].Shot[3];
        else
          ShotKind := Weapons[W].Shot[0]
        end;
        Dec(ShotX, Widths[ShotKind] shr 1);
        if Weapons[W].Kind = 3 then
          ShotDX := 0
        else
          ShotDX := Dir;
        ShotDY := -1 - Random(Abs(Weapons[W].DY[0]));
        ShotFlags := Flags + $40;
        ShotFuse := 0;
        ShotBounces := 0
      end
  end
  else
  begin
    if Weapons[W].Kind = 4 then
    begin
      Mask := $80;
      Bounce := 1
    end
    else
      Bounce := 0;
    Dir := Mask and Dir;
    if (Weapons[W].Shot[0] <> 0) and ((Weapons[W].DX[0] = 0) or (Weapons[W].DX[0] and Mask = Dir)) then
      if Weapons[W].Style[0] = 4 then
        AddObject(Weapons[W].Shot[0], X, Y, Dir)
      else
      begin
        FindShot;
        if Free <> $FF then
          with Shots[Free] do
          begin
            ShotX := X;
            ShotY := Y;
            ShotKind := Weapons[W].Shot[0];
            Dec(ShotY, Heights[ShotKind] shr 1);
            ShotDX := Weapons[W].DX[0];
            if ShotDX < 0 then
              Dec(ShotX, Widths[ShotKind]);
            ShotFlags := Weapons[W].Style[0] + Flags;
            ShotDY := Weapons[W].DY[0];
            ShotFuse := 0;
            ShotBounces := Bounce;
            if ShotBounces <> 0 then
              Inc(ShotDX, PlayerSpeedX div 4)
          end
      end;
    if (Weapons[W].Shot[1] <> 0) and ((Weapons[W].DX[1] = 0) or (Weapons[W].DX[1] and Mask = Dir)) then
      if Weapons[W].Style[1] = 4 then
        AddObject(Weapons[W].Shot[1], X, Y, Dir)
      else
      begin
        FindShot;
        if Free <> $FF then
          with Shots[Free] do
          begin
            ShotX := X;
            ShotY := Y;
            ShotKind := Weapons[W].Shot[1];
            Dec(ShotY, Heights[ShotKind] shr 1);
            ShotDX := Weapons[W].DX[1];
            if ShotDX < 0 then
              Dec(ShotX, Widths[ShotKind]);
            ShotDY := Weapons[W].DY[1];
            ShotFlags := Weapons[W].Style[1] + Flags;
            ShotFuse := 0;
            ShotBounces := Bounce;
            if ShotBounces <> 0 then
              Inc(ShotDX, PlayerSpeedX div 4)
          end
      end;
    if (Weapons[W].Shot[2] <> 0) and ((Weapons[W].DX[2] = 0) or (Weapons[W].DX[2] and Mask = Dir)) then
      if Weapons[W].Style[2] = 4 then
        AddObject(Weapons[W].Shot[2], X, Y, Dir)
      else
      begin
        FindShot;
        if Free <> $FF then
          with Shots[Free] do
          begin
            ShotX := X;
            ShotY := Y;
            ShotKind := Weapons[W].Shot[2];
            Dec(ShotY, Heights[ShotKind] shr 1);
            ShotDX := Weapons[W].DX[2];
            if ShotDX < 0 then
              Dec(ShotX, Widths[ShotKind]);
            ShotDY := Weapons[W].DY[2];
            ShotFlags := Weapons[W].Style[2] + Flags;
            ShotFuse := 0;
            ShotBounces := Bounce;
            if ShotBounces <> 0 then
              Inc(ShotDX, PlayerSpeedX div 4)
          end
      end;
    if (Weapons[W].Shot[3] <> 0) and ((Weapons[W].DX[3] = 0) or (Weapons[W].DX[3] and Mask = Dir)) then
      if Weapons[W].Style[3] = 4 then
        AddObject(Weapons[W].Shot[3], X, Y, Dir)
      else
      begin
        FindShot;
        if Free <> $FF then
          with Shots[Free] do
          begin
            ShotX := X;
            ShotY := Y;
            ShotKind := Weapons[W].Shot[3];
            Dec(ShotY, Heights[ShotKind] shr 1);
            ShotDX := Weapons[W].DX[3];
            if ShotDX < 0 then
              Dec(ShotX, Widths[ShotKind]);
            ShotDY := Weapons[W].DY[3];
            ShotFlags := Weapons[W].Style[3] + Flags;
            ShotFuse := 0;
            ShotBounces := Bounce;
            if ShotBounces <> 0 then
              Inc(ShotDX, PlayerSpeedX div 4)
          end
      end;
    if Dir >= 0 then  { both ways the same, as in the exe }
      PlayEffectAt(Weapons[W].Sound, $14)
    else
      PlayEffectAt(Weapons[W].Sound, $14)
  end
end;

{ 9:1442. The hit timers run down; then each shot is drawn as a spark and moves. A shot with flag bit 7 bursts
  at once (its fuse is only ever 0): its blast (the WeaponBlast event's first sprite) hurts the player it touches,
  and a player's shot then hits with the blast and ends. A player's shot (flag $20) ends out of sight, hits the
  first live object it touches, and bounces (ShotBounces, ending after 16) or ends on a masked tile; an enemy's
  shot (not while the tally counts) ends out of sight, hits the player or ends on a masked tile. Flag $40: it falls. }
procedure MoveShots;
var
  Unused2, J, I, Unused8, EX, EY: Integer;
  Hit: Boolean;
  K: Word;
  Left, Right, Top, Bottom: Boolean;
  Bounces: Byte;
begin
  asm
    mov di,OFFSET HitTimers
    xor ch,ch
    cld
    mov dx,48
@1: mov cl,[di]
    and cl,cl
    je @2
    dec cl
    mov [di],cl
@2: inc di
    dec dx
    jne @1
  end;
  for I := 0 to 15 do
    with Shots[I] do
      if ShotKind > 0 then
      begin
        with Sparks[SparkCount] do
        begin
          SKind := ShotKind;
          SX := ShotX;
          SY := ShotY
        end;
        Inc(SparkCount);
        K := 0;
        if ShotFlags and $C0 > $40 then
          if ShotFuse <= 0 then
          begin
            K := Events^[Weapons[ShotFlags and $1F].WeaponBlast].EParts[0];
            if K > 0 then
              if Touches(PlayerSprite, PlayerX, PlayerY, PlayerFrame, K, ShotX, ShotY) then
                HitPlayer;
            AddEffect(ShotX + Widths[ShotKind] shr 1, ShotY + Heights[ShotKind] shr 1,
              Weapons[ShotFlags and $1F].WeaponBlast, 0);
            PlayEffectAt(Weapons[ShotFlags and $1F].WeaponBlastSound, ShotX - ViewX)
          end
          else
          begin  { a lying shot waits out its fuse: never runs, the fuse being only ever set to 0, as in the exe }
            if FrameCount and 3 = 0 then
            begin
              Dec(ShotFuse);
              if (ShotDY > 0) and (ShotDY < 7) and (ShotFlags and $40 = $40) then
                Inc(ShotDY)
            end;
            if not MaskClear(ShotX + Widths[ShotKind] shr 1, ShotY + Heights[ShotKind] shr 1) then
              ShotDY := 0;
            if ShotDY > 3 then
              if not MaskClear(ShotX + Widths[ShotKind] shr 1, ShotY + 4 + Heights[ShotKind] shr 1) then
              begin
                ShotDY := 0;
                Inc(ShotY, 4)
              end;
            Inc(ShotY, ShotDY);
            Continue
          end;
        if ShotFlags and $20 = $20 then
        begin
          J := 0;
          if (ShotY + $20 < ViewY) or (ViewY + $A7 < ShotY) or (ShotX + 0 < ViewX) or
            (ShotX > ViewX + $50 - Widths[ShotKind]) then
            ShotKind := 0;
          repeat
            if (ObjectUsed[J] <> 0) and (Objects[J].Energy > 0) then
              with Objects[J] do
              begin
                if K > 0 then
                begin
                  if Dir < 0 then
                    Hit := Collide(Sprite, NowX, NowY, ObjFrame, K, ShotX, ShotY)
                  else
                    Hit := Collide(SpriteRight, NowX, NowY, ObjFrame, K, ShotX, ShotY)
                end
                else if Dir < 0 then
                  Hit := Collide(Sprite, NowX, NowY, ObjFrame, ShotKind, ShotX, ShotY)
                else
                  Hit := Collide(SpriteRight, NowX, NowY, ObjFrame, ShotKind, ShotX, ShotY);
                if Hit then
                begin
                  HitTimers[J] := 4;
                  if K = 0 then
                    ShotKind := 0;
                  Dec(Energy);
                  if Role = 8 then
                  begin
                    if BossHasEggs then
                      BossHasEggs := False
                    else
                      BossCountdown := $7E
                  end
                  else if Energy = 0 then
                  begin
                    if (Kind = 7) and (ParamB > 0) then  { ParamB more lives: it drops a part (ParamD) and goes on }
                    begin
                      if ShotDX > 0 then
                        AddParticle0(NowX, NowY, 1, 0, ParamD)
                      else
                        AddParticle0(NowX, NowY, -1, 0, ParamD);
                      Dec(ParamB);
                      ObjectUsed[J] := 1;
                      Energy := TTemplate(Templates[Slot]).Energy  { Slot: see AddObject }
                    end
                    else
                    begin
                      { Weapons[Kind and $1F] here and below: the object's kind taken as a weapon, not the shot's
                        weapon (ShotFlags), as in the exe }
                      if (Role = 0) or (Kind = $15) or (Role = 6) then
                      begin
                        if (Dir < 0) and (BurstLeft <> 0) then
                          AddEffect(NowX, NowY, BurstLeft, 0)
                        else if (Dir >= 0) and (BurstRight <> 0) then
                          AddEffect(NowX, NowY, BurstRight, 0)
                        else
                          AddEffect(ShotX + Widths[ShotKind], ShotY, Weapons[Kind and $1F].WeaponBlast, 0);
                        if Kind <> $15 then
                          Inc(Kills);
                        Inc(GameScore, Points);
                        ObjectUsed[J] := 0
                      end
                      else
                        AddEffect(ShotX + Widths[ShotKind], ShotY, Weapons[Kind and $1F].WeaponBlast, 0);
                      PlayEffectAt(Sound, ShotX - ViewX);
                      Energy := -99;
                      ObjFrame := 0;
                      FrameTicks := 0;
                      { its place in the map no longer makes it }
                      TLevelWords(LevelMap^)[TileX, TileY] := TLevelWords(LevelMap^)[TileX, TileY] and $80FF;
                      if Kind = $15 then
                      begin
                        BlockSlotUsed[ParamF] := 0;
                        TLevelWords(LevelMap^)[TileX, TileY] :=
                          ParamA + TLevelWords(LevelMap^)[TileX, TileY] and $FF00;
                        TilePtrs[ParamE] := BlockTilePtrs[ParamF];
                        with Sparks[SparkCount] do
                        begin
                          SKind := ParamA;
                          SX := ObjX;
                          SY := ObjY;
                          SMode := $FC
                        end;
                        Inc(SparkCount)
                      end
                      else if (Kind = $18) and (ParamF = 1) then  { it lives on once more, with 1 energy }
                      begin
                        ParamF := 0;
                        ObjectUsed[J] := 1;
                        Energy := 1
                      end
                    end
                  end
                  else if (Kind = $15) and (ParamB <> 0) then  { a block still standing shows tile ParamB }
                  begin
                    TilePtrs[ParamF + $F0] := TilePtrs[ParamB];
                    Move(TileMasks[ParamB], TileMasks[ParamF + $F0], 8);
                    with Sparks[SparkCount] do
                    begin
                      SKind := ParamB;
                      SX := ObjX;
                      SY := ObjY;
                      SMode := $FC
                    end;
                    Inc(SparkCount)
                  end
                  else
                  begin
                    AddEffect(ShotX + Widths[ShotKind], ShotY, Weapons[Kind and $1F].WeaponBlast, 0);
                    PlayEffectAt(Weapons[Kind and $1F].WeaponBlastSound, ShotX - ViewX)
                  end;
                  J := $2F;
                  Break
                end
              end;
            Inc(J)
          until (ShotKind = 0) or (J > $2F);
          if ShotBounces > 0 then
          begin
            Right := MaskClear(ShotX + Widths[ShotKind], ShotY);
            Left := MaskClear(ShotX, ShotY);
            Top := MaskClear(ShotX + Widths[ShotKind] shr 1, ShotY);
            Bottom := MaskClear(ShotX + Widths[ShotKind] shr 1, ShotY + Heights[ShotKind]);
            Bounces := ShotBounces;
            if (ShotDY < 0) and not Top then
            begin
              Inc(ShotBounces);
              ShotDY := -ShotDY
            end
            else if (ShotDY > 0) and not Bottom then
            begin
              Inc(ShotBounces);
              ShotDY := -ShotDY
            end;
            if (ShotDX < 0) and not Left then
            begin
              Inc(ShotBounces);
              ShotDX := -ShotDX
            end
            else if (ShotDX > 0) and not Right then
            begin
              Inc(ShotBounces);
              ShotDX := -ShotDX
            end;
            if Bounces <> ShotBounces then
              PlayEffectAt(Weapons[ShotFlags and $1F].WeaponBlastSound, ShotX - ViewX);
            if ShotBounces > $10 then
            begin
              if ShotDX > 0 then
                EX := ShotX + Widths[ShotKind]
              else
                EX := ShotX;
              if ShotDY > 0 then
                EY := ShotY + Heights[ShotKind]
              else
                EY := ShotY;
              AddEffect(EX, EY, Weapons[ShotFlags and $1F].WeaponBlast, 0);
              ShotKind := 0
            end;
            Inc(ShotX, ShotDX);
            Inc(ShotY, ShotDY)
          end
          else
          begin
            if ShotKind <> 0 then
            begin
              if ShotDX > 0 then
                EX := ShotX - 1 + Widths[ShotKind]
              else
                EX := ShotX + 1;
              if ShotDY > 0 then
                EY := ShotY - 1 + Heights[ShotKind]
              else
                EY := ShotY + 1;
              if not MaskClear(EX, EY) then
                if K = 0 then
                begin
                  AddEffect(EX, EY, Weapons[ShotFlags and $1F].WeaponBlast, 0);
                  PlayEffectAt(Weapons[ShotFlags and $1F].WeaponBlastSound, EX - ViewX);
                  ShotKind := 0
                end
                else
                  ShotDY := 0
            end;
            if K = 0 then
              Inc(ShotX, ShotDX + ViewMovedX div 4)
            else if ShotFuse <= 0 then  { always: the fuse is only ever 0 }
              ShotKind := 0;
            Inc(ShotY, ShotDY)
          end
        end
        else if TallyStage <> 2 then
        begin
          if (ShotY < 0) or (ShotY + $3C < ViewY) or (ViewY + $A7 + $3C < ShotY) or (ShotX + $14 < ViewX) or
            (ShotX > ViewX + $63) then
            ShotKind := 0;
          if ShotKind > 0 then
            if Touches(PlayerSprite, PlayerX, PlayerY, PlayerFrame, ShotKind, ShotX, ShotY) then
            begin
              HitPlayer;
              AddEffect(ShotX + Widths[ShotKind] shr 1, ShotY + Heights[ShotKind] shr 1,
                Weapons[ShotFlags and $1F].WeaponBlast, 0);
              PlayEffect(Weapons[ShotFlags and $1F].WeaponBlastSound);
              ShotKind := 0
            end
            else
            begin
              if ShotDX > 0 then
                EX := ShotX + Widths[ShotKind]
              else
                EX := ShotX;
              if ShotDY > 0 then
                EY := ShotY + Heights[ShotKind]
              else
                EY := ShotY;
              if not MaskClear(EX, EY) then
              begin
                AddEffect(EX, EY, Weapons[ShotFlags and $1F].WeaponBlast, 0);
                PlayEffectAt(Weapons[ShotFlags and $1F].WeaponBlastSound, EX - ViewX);
                ShotKind := 0
              end
            end;
          Inc(ShotX, ShotDX);
          Inc(ShotY, ShotDY)
        end;
        if OddFrame and (ShotFlags and $40 = $40) then
          Inc(ShotDY)
      end
end;

end.
