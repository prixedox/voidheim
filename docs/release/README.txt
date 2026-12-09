OUTHOLD
A survival game about one cold moon and the people who kept it.

Your pod came down hard on Outhold, a dead moon the Holding Council abandoned eleven years ago. A beacon
still repeats on the long band. Out there the air is your suit's tank and nothing else. Mine, smelt, build
a room you can breathe in, and start the slow work of warming the moon: from a dead rock through haze, blue
sky, thaw, rain and grass to air you can breathe and a living world. Then build a ship, fly to the other
worlds, find the Holders' drawings and light their Beacon.


STARTING

Windows: unzip anywhere and run outhold.exe.
Linux:   unzip anywhere and run ./outhold.x86_64 (chmod +x it first if your unzip lost the flag).

Nothing to install. A 64-bit PC with a graphics card that runs Vulkan (most from 2016 on).

New World asks for a difficulty:
  Relaxed   air lasts longer, things cost less, fewer creatures; falling costs nothing
  Standard  falling leaves your pack where you fell, and you wake weakened for a while
  Hard      air runs out faster, everything costs more; fall again before you get your pack back and it's gone
  Custom    set each of those yourself
  Creative  build freely: nothing costs, nothing hurts, and the jet flies

The tutorial walks you through the first steps (F4 skips it; Settings turns it off). Goals at the top left
lead on from there.


KEYS (all can be changed in Settings > Controls; a gamepad works too)

  W A S D        move                     Space        jump
  Shift          sprint                   Alt          walk
  Left mouse     swing, mine, place       Right mouse  block (just in time: parry)
  E              use, board, talk         Tab          pack and crafting
  B              build                    X            take down
  R              rotate                   [ ]          previous / next piece
  G              build ships              P            production
  M              system map               U            ship's cargo (flying)
  F              eat                      H            patch the suit
  T              suit lamp                V            fire caster
  C              boost dodge              Q            lock on
  K              blueprint                O            players (co-op)
  F3             frame rate               Esc          pause, settings, save


PLAYING TOGETHER

Up to five players. One hosts (Play Together > Host a Game, port 24560 by default); the others pick Join
a Game and type the host's address. The world is the host's; each player's character, pack and gear go home with them. Across the
internet the host needs that port forwarded (UDP), or everyone joins one virtual LAN.


SAVES AND SETTINGS

The game saves itself every minute, and when you quit from the pause menu (Esc > Save and quit).
Windows: %APPDATA%\Godot\app_userdata\Outhold\
Linux:   ~/.local/share/godot/app_userdata/Outhold/
outhold.save is the world, settings.cfg the settings. Copy the folder to back them up.


CREDITS

Made by prixedox, in Godot Engine 4.7 (MIT licence). Every model is built by script in Blender.
Font: Oxanium (SIL Open Font Licence). Recorded sounds and music: CC0 works from Freesound and
OpenGameArt, listed with their authors in the game's credits.
