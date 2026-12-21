{ Jazz: Jazz Jackrabbit 1.3's main program (JAZZ.EXE, 1:0002-0052): the units' initializations, then the
game. Reconstructed from the executable's code. }
program Jazz;

{$F+,G+,S-,R-,I-}
{ The executable's module description, as the exe has it. }
{$D Game System by Digital Dimensions fax:+31-10-4667327, cserve:74101,1577}
{$M 16384,0,655360}

uses Crt, Menus, Game;

begin
  StartGame;
  MainMenu
end.
