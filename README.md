# PunchLine (Godot 4.4 or newer, standard version)

## How to run

1. Install Godot 4.4 or newer (standard version, not .NET) from https://godotengine.org/download.
2. Open Godot, click Import, select this folder's `project.godot`, then Import & Edit.
3. Press F5 (or the Play button). The main scene is `main.tscn`.

Or from a terminal (use the path to your Godot program):

    godot --path .

## Starting a match

The game opens on the character select screen. Click **BLUE** or **RED** to say
whose fighter you are picking, click a fighter's card, pick the stage, choose
whether Red is the CPU or a second player, then press **FIGHT**. Click or tap, or
use `A` `D` (Blue), left / right (Red), `N` (stage), `P` (CPU) and `Enter`.
`Esc` during a match opens the pause menu, with the combo list, the controls
and the way back here. An online match goes on while it is open.

**Training** is an arena with no rounds or clock, where Red is a dummy that feels
every hit and loses nothing. It shows your combo's hits and damage, your best, and
the moves you just made. From the pause menu, set the dummy to stand, block, hop
or escape repeated moves, turn the full meter off, or change either fighter.

**CPU vs CPU** (on the select screen, or in the training pause menu) has the CPU
play both fighters, round after round, and keeps score. Change either fighter or
the stage from the pause menu.

The **Combo list** shows each fighter's moves on the left. Click one and it is
performed on a dummy on the right, with the key being pressed lit up.

A match is best of 3 rounds. The pips beside each health bar show rounds won.
Health, meters, items and hazards start fresh each round. A double knockout
scores nothing and the round is fought again. Winning a round without losing any
health is a **Perfect**.

The announcer plays clips from `assets/audio/announcer`, named `round_1`,
`round_2`, `final_round`, `fight`, `ko` and `perfect` (`.ogg`, `.wav` or `.mp3`).
A line with no clip is silent. The round intro and the break after a round are
timed to these clips, and a test fails if a replacement is too long.

## Project layout

| Folder | What is in it |
|---|---|
| `scripts/main.gd` | Menus, input and the tick |
| `scripts/sim` | The rules. Deterministic, with no drawing, since online play runs them on both computers |
| `scripts/fighters` | One folder for each fighter, and what they build on |
| `scripts/anim` | Poses and timing |
| `scripts/view` | Drawing: the stage, figures, HUD, effects and scenes |
| `scripts/ui` | Menus, the combo list and touch controls |
| `scripts/ai` | The CPU |
| `scripts/game` | Training, combo demos and key bindings |
| `scripts/net`, `scripts/audio` | Online play and sound |

### A fighter's folder

| File | What it decides |
|---|---|
| `kit.gd` | Numbers, select card, combo list and ground strings |
| `rules.gd` | Where its rules differ: its meter and powers |
| `look.gd` | Where its drawing and posing differ, and its line on the HUD |
| `bot.gd` | How the CPU uses its powers |
| `entrance.gd`, `victory.gd` | Its scenes before and after a match |
| `badge.gd` | Its picture on the select screen |

### Adding a fighter

1. Copy `scripts/fighters/brawler` to a new folder.
2. Add it to `ORDER` and `KITS` in `scripts/fighters/registry.gd`, and to `KITS`
   in `scripts/sim/roster.gd`.
3. Write its `kit.gd`. In the other files, override only what is different: the
   hooks are listed in `rules.gd`, `look.gd`, `entrance.gd` and `victory.gd` in
   `scripts/fighters`.
4. New moves go in `scripts/sim/moves.gd` and their poses in
   `scripts/anim/anim_data.gd`.

Press `F3` (or **FPS** in a phone's menu) for a frame-rate readout.

## Controls

| Action | Blue | Red |
|---|---|---|
| Move / jump / block | `A` `D` / `Space` / `S` | arrows: left, right / up / down |
| Punch / kick / Ki | `F` / `G` / `H` | `K` / `L` / `;` |

Change any of these under **Controls**, on the intro screen or the pause menu.
They are remembered. `Esc`, `Enter`, `R`, `N`, `P`, `M`, `1` and `2` are shortcuts
and cannot be bound. The key names in this file are the defaults; the **Combo
list** in the game shows yours.

`P` hands Red to the CPU, `R` restarts the match, `N` switches to the next stage,
and `1` / `2` cycle Blue's / Red's fighter.

## Phones

On Android and iOS the game shows touch controls: a direction pad on the left
(up jumps, down blocks) and Punch, Kick, Ki and Throw on the right. `MENU`
replaces the keyboard shortcuts. Choose **Move buttons** from MENU to drag the
pad and action buttons into place; tap **DONE** to save the layout. An offline
match pauses while the menu or the online panel is open. A phone plays against
the CPU or a friend online.

To try this layout on a computer, with the mouse as one finger:

    godot --path . -- --touch

There is no Android or iOS export preset yet.

## Playing online

Both players need the same version of the game. Press `M`.

1. One player presses **Host a match** and sends the friend the invite code (an IP address).
2. The friend pastes it into the box and presses **Join**.

On the same Wi-Fi or hotspot the friend can press **Find a nearby game** instead,
with no code to type.

**Two phones, no router:** one player turns on the phone's personal hotspot and
the other connects to it in Wi-Fi settings. Then one presses **Host a match** and
the other **Find a nearby game**. The game cannot switch the hotspot on itself. If
the joining phone cannot find the host, turn off its mobile data and try again.

The host is Blue and the guest is Red. Both use Blue's keys (`A` `D` `S`, `Space`,
`F` `G` `H`). `1` changes your own fighter; `R` restarts and `N` changes stage.

- **Same Wi-Fi:** use the `192.168.x.x` (or `10.x.x.x`) code. Allow Godot through the firewall.
- **Over the internet:** both install [Tailscale](https://tailscale.com), put
  both computers on one network, and use the host's `100.x.x.x` code. Or forward
  UDP port 8910 on the host's router and use the public IP address.

## Fighting

"Toward" and "away" mean relative to your opponent.

| Move | Input |
|---|---|
| Elbow / Knee | toward + punch / kick |
| Hammer (ground bounce) / Flip kick (launcher) | away + punch / kick |
| Dash / backdash | double-tap toward / away (a backdash starts invulnerable) |
| Rush punch / Slide | punch / kick during a forward dash |
| Throw | punch + kick together, up close |
| Block / parry | hold block / tap block just before the hit |
| Snowball (Frozen Lake only) | block + punch |
| Throw a kunai you are holding | punch, standing |
| Double jump (Ninja) | jump again in the air |
| Teleport behind them after your kunai (Ninja) | Ki just after it hits or is blocked |
| Petal Rain (Ninja) | jump twice, then Ki while above them |
| Rasengan (Ninja) | block + Ki to form it, then punch |
| Combo breaker | Ki while being hit (Brawler: costs 35 Ki; Ninja: once every 12 s) |

Throws beat blocking and parrying, strikes beat throws, and jumping avoids them.

### Kicker

Every strike is a kick and his throw is a leg throw; his hands only hold him up.

| Combo | Ending |
|---|---|
| P P P, K P P | Rising Heel, launches |
| P P K, K P K | Spinning Hook, knocks away |
| P K | Coffee Grinder, trips |
| K K K | Axe Kick, slams |
| K K P | Scorpion, pops up |
| toward+P K P | Skip Knee, Wheel Kick, Scorpion |
| toward+K K, toward+K P | Wheel Kick into Axe Kick or Scorpion |
| dash+P P | Scissor Kick into Rising Heel |
| air P K P | Bicycle, Pinwheel, Heel Drop |

| Move | Input |
|---|---|
| Leap (3 s cooldown) | block + jump (or jump just after blocking) |
| Heel Drop | kick near the top of a Leap, or on the way down |
| Barrage (35 Ki) | toward + Ki |
| Cyclone (30 Ki) | Ki; ducks high shots |
| Guillotine (25 Ki) | Ki in the air; front flip into a heel that slams and bounces them |
| Eclipse (100 Ki) | block + Ki; finisher cutscene ending in a one-inch punch. Cannot be blocked or parried, so jump the first kick. 30 damage |
| Ricochet (40 Ki; 30 with a wall close behind him) | away + Ki; hops back, kicks off the air behind him and flies forward; knocks down on a hit, shoves them back through a block. In the air it dives down at them. Jump just after a clean hit (15 Ki more) to pop them back up and follow with an air combo |

A Heel Drop or Ricochet that misses or is blocked, or a Guillotine that misses, leaves him stuck
for a moment.

**Temper** is his Ki. A kick that hits builds 9 and a blocked one 3; the Brawler can
charge instead. Signature hits build 6 (3 a hit for Barrage and Cyclone, which land
several), and nothing when blocked.

### Combo strings

Press the next button after a hit lands.

| String | Ends in |
|---|---|
| P P P | Uppercut |
| P P K | Roundhouse |
| P K | Sweep |
| K K K | Axe kick |
| K K P | Hammer |
| K P P / K P K | Uppercut / Roundhouse |
| toward+P, K, P | Elbow, knee, hammer |
| toward+K, P | Knee, hammer |
| toward+K, K | Knee, axe kick |
| dash+P, P | Rush, uppercut |

A ground string is capped at 7 hits: the seventh knocks the victim clear. Hitstun
also shrinks as a string grows, and a held block comes up the moment stun ends.

### Air combos

After an Uppercut or Flip kick lands, press jump to chase. In the air:

| Input | Move |
|---|---|
| punch | Air punch |
| kick | Air kick |
| toward + punch | Air rush: carries both fighters forward |
| toward + kick | Air spin |
| away + kick | Air flip: lifts both higher |
| away + punch | Slam: ends the combo with a knockdown |

Every fighter has all six. The Kicker does them all with his legs, and his
Guillotine dive cannot be cancelled.

On a launched opponent, a hit that lands flows straight into any other air move
and holds both fighters up. A miss leaves nothing more until you land. Against an
opponent who is only jumping you get one short string: punch, kick, slam.

**Keep it varied.** If you repeat one of your last 3 moves, the screen says
**REPEAT!** and the victim can tap jump to flip out. Four or more moves in turn
never repeat. A victim who taps jump at any other time during the combo forfeits
the next chance. Ki powers and thrown weapons count as moves.

There is no hit limit in the air, but after about 4 seconds the next hit becomes
a slam, each hit does less than the last, and only the first four build meter.

### Ki powers (Brawler)

| Power | Input | Ki |
|---|---|---|
| Ki blast | tap Ki | 15 |
| Kamehameha | hold Ki to charge, release to fire | 30 |
| Laser eyes | hold jump + Ki, or Ki in the air | 10 to start, then 30 a second |
| Volcano Beam | jump + Ki, or Ki in the air, with a full meter | all |
| Power up | hold block + Ki | refills |
| Spirit Bomb | away + Ki with a full meter, release to throw | all |

**Laser eyes** fire for as long as the keys that started them are held and there
is Ki left. The beam follows its target slowly, so jumping can get out of it,
does 3 damage a hit and gives the user no Ki. A tap still fires briefly.

**Volcano Beam:** after a cutscene, the floor on the foe's side glows for half a
second and then everything there erupts for 34 damage. Blocking cuts that to 8.
Getting within 90 of the caster, or behind, avoids it, and hitting the caster
during the warning stops it.

**Beam clash:** if both players fire a Kamehameha together, or one fires while the
other is still charging, the beams collide. Both pay the usual 30 Ki, and whoever
has more Ki left wins. If that is equal the fuller charge wins, and if that is
equal too, both are thrown back unhurt.

### Recovering, parrying and Overdrive

**Air recovery:** tap jump just as you are launched to flip out. You are
untouchable only for a moment, so the attacker can chase you. It does not work
out of a throw or out of the 7-hit knock-away.

**Perfect parry:** press block in the last 3 ticks before the hit. On top of the
usual parry it gives 20 more Ki (25 shadow for the Ninja), and for a short while
a single tap left or right dashes.

**Overdrive:** once a round, at 30% health or less, you move faster for 5 s. Ki
powers and the combo breaker cost half (not Spirit Bomb or Volcano Beam). The
Ninja's gauge fills twice as fast and Substitution recharges twice as fast.

## Fighters

`1` and `2` switch Blue's and Red's fighter and restart the match. Each fighter's
numbers are data in its `kit.gd` under `scripts/fighters`.

| | Brawler | Ninja |
|---|---|---|
| Health | 100 | 90 |
| Punches | Fists | Katana cuts |
| Jumps | One | Two |
| Ki button | Ki powers | Throws a volley of one kunai and four shuriken; Petal Rain from above |
| Meter | Ki | Shadow gauge |
| Special | Spirit Bomb | Shadow Clone |
| Combo breaker | 35 Ki | Substitution, once every 12 s |

**The Ninja** uses the same inputs and strings as the Brawler, with a cut in
place of every punch; kicks and the throw are the same. The katana is held in
both hands and every cut is a swing: down across the body, level, rising, a draw
cut stepping in, and an overhead cleave. A cut reaches a little
further than the punch it replaces and does 1 to 3 more damage, but lands 2 ticks
later and takes 2 to 3 ticks longer to recover. The Ninja has no Ki, so none of
the Ki powers.

**The pouch** holds one kunai. Ki while standing throws it together with four
shuriken: the kunai flies level and the shuriken spiral round it, shedding sakura
petals, and cover from shin to shoulder height. The volley is
one attack: it does 16 damage, or 3 through a block, and it is hard (not
impossible) to jump. The kunai comes back 10 s after it is thrown. Picking up a
kunai drop refills the pouch at once.

**Teleport:** when a kunai the Ninja threw (the volley or a picked-up one) hits
the opponent or is blocked, press Ki within 0.75 s to vanish and reappear behind
them, at their height. With their back to a wall, they are moved out to make
room. This works while still finishing the throw. A Ki press that asks for a
Flash Cut, Shadow Clone or Rasengan does that instead and gives up the teleport.
The Ninja needs a moment to arrive and is not protected while doing so. A throw
that misses, or strikes a shadow clone, offers nothing. After a teleport none is
offered for 6 s (half that during Overdrive).

**Petal Rain:** double jump above the opponent and press Ki. The Ninja hangs in
the air and the kunai bursts into a ring of blades and petals, with the fight
held still for 0.4 s. A mark 260 px wide then lights the floor where the
opponent stood, and after half a second kunai fall on it for another half
second. The mark does not follow, so get off it; jumping straight up does not
help, and neither does blocking: it cannot be guarded. Whoever is caught is held
there and cut as the kunai come down, and the last one knocks them down, for 16
damage in all. It uses the same kunai and 10 s reload as the volley, and a hit
before the burst stops it and keeps the kunai. It offers no teleport and does
not set off the Rasengan combo: a Rasengan in hand stays there.

**Rasengan** is block + Ki with at least 35 shadow (below that Ki still throws a
kunai). It takes 0.3 s to form, standing; a hit then stops it and the gauge is
kept. It stays in the free hand for 4 s, and any hit scatters it. The next punch
drives it in, standing, out of a forward dash or in the air, for 16 damage and a
launch; a block leaves 4 of that. It is used up even if it misses. While holding
it, Ki only throws kunai (no Flash Cut or Shadow Clone). The clone does not copy
it.

**Rasengan teleport combo:** form it and throw a kunai. If the kunai lands
unguarded, a short cutscene plays and the rest is automatic: the Ninja teleports
high above and behind the opponent, dives on them and drives the Rasengan into
their back for 16 more damage, slamming them into the floor.
The fight holds still while it plays, and it happens even if the teleport is still
recharging (it starts the 6 s again). If the kunai is blocked, do it by hand:
press Ki to teleport and then punch; the punch can be pressed while still
arriving.

**The shadow gauge** gains 17 for each cut that lands unblocked, so six fill it,
and 40 from a Ki orb. Kicks, kunai and the clone's hits add nothing, and nothing
builds while a clone is out.

**Shadow Clone** is away + Ki with a full gauge. The cast takes 0.4 s and the
clone steps out halfway through, on the far side of the opponent; a hit before
then stops the cast and the gauge is kept. The clone stays opposite the Ninja and
repeats each of its ground strikes 8 ticks later for half the damage. It strikes
from behind, so blocking the Ninja does not block the clone: hold away to turn on
a clone close behind you. Its hits count toward the 7-hit cap.

The clone lasts 5 s and has 14 health of its own, shown in a bar over its head.
A strike that reaches it does its usual damage to the clone, stops whatever it
was doing and leaves it reeling for about a quarter of a second, in which it
repeats nothing. A kunai does its 10 to it (16 for a volley), a Ki blast or a
snowball 5, and each is used up on it. So a three-hit string ends a clone, as do
two kunai, and only the Ninja's own cleave or Rasengan does it in one. It still goes at once if
it is parried, if a Kamehameha reaches it, or if the Ninja is launched or
knocked down.

**Flash Cut** is toward + Ki with at least 50 shadow (below that Ki still throws a
kunai). The Ninja drops into an iai crouch with the blade at the hip; a hit in
those 10 ticks stops the move and keeps the gauge. Then a short cutscene plays,
which nothing can interrupt, and it shows only the draw: the blade sliding out of
its scabbard. The cut is left for the stage: the Ninja dashes up
to 260 px, cutting the opponent on the way through for 16 and knocking them down.
The Ninja ends up behind them and sheathes the blade as they fall. It costs 50
shadow and gives none back. While it dashes it slips past Ki blasts, kunai and
snowballs, but not a Kamehameha. It is a front attack: a block stops it for 2
chip damage and throws the blade back, leaving the Ninja reeling in front for 42
ticks with nothing sheathed. Getting behind a guard is the clone's job. If the cut misses, for example because the opponent is too far away or high in the air, the Ninja finishes the dash and sheathes the blade. The shadow is still spent.

**The double jump** is the Ninja's alone: press jump again while in the air,
once per jump. It lifts a little less than the first jump, so the two together go
about half as high again as one, and it turns the Ninja to face its opponent and
allows a second air string. It needs the Ninja free to act, so not in the middle
of an air attack, but it does work after being hit in the air. On the Moon, where
one jump already nearly reaches the top of the screen, it stops short of the top
and adds hang time instead of height.

**Substitution** is the Ninja's combo breaker. While you are being hit, your Ki
key (`H` for Blue, `;` for Red) shows over the Ninja's head: press it then to
vanish, leaving a log behind, and land a step behind the attacker, or in front
when there is no room behind. An arrow marks where you came out. The damage
already taken stays. It is ready again after 12 s; a bar under the health bar
fills as it comes back, and until then the key over the Ninja's head is greyed
out with the seconds left. Ki at any other time throws a kunai as usual.

**Volt** has 85 health and a Static meter in place of Ki. Each
unblocked punch or kick adds 12; after 3 s without one it drains by 5 a second.
An unblocked kick or Spark Shot **Marks** the opponent for 3 s.

| Power | Input | Static |
|---|---|---|
| Spark Shot | tap Ki (one on screen at a time) | 15 |
| Flash Step | toward + Ki, on the ground | 20 |
| Rising Arc | block + Ki | 25 |
| Chain Rush | Ki during a combo, on a Marked foe | 40 |
| Thunder Drop | away + Ki with a full meter | all |
| Discharge | Ki while being hit (once every 10 s) | 45 |
| Thunderclap | block + kick | 35 |
| Volt Cyclone | Ki in the air (once per jump) | 30 |
| Electric Cage | block + punch (once every 8 s) | 40 |
| Thunder Spear | hold Ki, release to throw | 30 |
| Thunder Dragon | block + away + Ki | 60 |

Rising Arc launches for 10 damage and leaves Volt open if it misses. Chain Rush
hits three times for 18, once per string. Thunder Drop strikes where the foe
stood, half a second after Volt leaves, for 28 (6 blocked).

Volt Cyclone is a three-hit spinning kick that launches. Electric Cage closes
where the foe stood and holds them for 1 s; moving or blocking beats it.
Thunder Spear pierces for 10 to 18, more the longer it is charged. Thunder
Dragon hits for 22 and can be jumped over. A full meter starts Electrical
Overload, which turns Chain Rush into Lightning Barrage.

Flash Step arrives in front of the opponent, or behind a Marked one, which uses
up the Mark. His elbow and uppercut are
Thunder Fist and Lightning Uppercut.

**Cinder** is the fast one, and at home in the air: 80 health, quicker on his
feet, quicker to recover from a strike, and a double jump. His meter is **Heat**.
It starts empty and fills as his hits land; the hotter he is the faster he moves,
and from 60 each hit does 1 more. A full bar burns him, slowly, until he spends
some (never to a knockout).

| Move | Input | Heat |
|---|---|---|
| Scarf Whip: long reach, drags them into the air | Ki | free |
| Flare Dash: takes off toward them | toward + Ki | free |
| Air dash, twice a flight | Ki in the air (hold a direction) | free |
| Fire Pillar: launches | block + Ki | 30 |
| Comet: diving strike that ends a combo | block + Ki in the air | 25 |
| Supernova | away + Ki at full Heat | all |
| Combo breaker | Ki while being hit | 35 |

An air hit that lands can be dashed out of, and an attack can be thrown straight
out of a dash.

## Stages

`N` cycles through the stages. Stage rules are data in `scripts/sim/stage.gd`.

| Stage | What changes |
|---|---|
| Night Arena | Nothing: the original rules, no items or hazards |
| Moon | Low gravity, so jumps and launches go much higher. Items and weapons drop |
| Frozen Lake | Slippery floor, and snowballs to throw. Items and weapons drop |
| Lava Field | A geyser glows on the floor for 1.5 s, then erupts. They come faster as the fight goes on |

**Drops** fall every 15 s at fixed spots and are taken by touching them; a
fighter who is launched or lying down cannot pick anything up. They take turns:
a kunai, a senzu bean (heals 25 HP), a kunai, a Ki orb (restores 40 Ki, or 40
of the Ninja's shadow gauge). An
unclaimed drop vanishes after 10 s, and the next waits until the floor is clear.

**The kunai** is a weapon: it stays in your hand until your next standing punch,
which throws it instead of punching (dash, air and chained punches are
unchanged). It flies flat and fast at chest height for 10 damage and gives
neither fighter Ki. A block cuts that to 2, a jump clears it, and up close a jab
beats the wind-up. It is used up when thrown. Being launched or thrown knocks it
out of your hand, and it falls where you were hit for either fighter to take; an
ordinary hit does not. Nobody carries two.

**Ice** changes everything that touches the floor. Walking takes about half a
second to get going or to stop, and a turn-around twice that. Dashes, jump
landings and attacks keep their momentum instead of stopping dead, a block only
slows a slide, and anyone hit or knocked down skids well past where they would
on other stages. Jumping and dashing still respond at once.

**Snowballs** are thrown with block + punch and cost no Ki. The throw takes a
quarter of a second to wind up and can be hit out of. The ball arcs a little under half the
stage, does 4 damage and sends its target sliding; a block stops it completely.
Neither fighter gains Ki from one.

**Geysers** burn for 12 damage and launch whoever stands in the column. Blocking
does not help, but a knocked-down fighter is spared. They erupt at fixed spots in
a fixed order, so nothing about a stage is random. The first comes after 7 s of
quiet; each quiet after that is 2 s shorter, down to 2 s, so from the fourth
geyser on one erupts about every 4 s.

## Credits

Effect textures in `assets/fx` are from the
[Particle Pack](https://kenney.nl/assets/particle-pack) by Kenney, CC0
(see `assets/fx/LICENSE.txt`).

## Tests

Tests (use the path to your Godot program):

    godot --headless --path . --import
    godot --headless --path . --script res://tests/run_tests.gd

To see how the CPU copes with each stage (knockout rate, match length, geyser burns, snowballs, kunai)
and how the fighters do against each other:

    godot --headless --path . --script res://tools/bot_eval.gd

DevOps: .github/workflows/godot-ci.yml tests each pull request, and a tag such as
v0.1.0 publishes a release containing the project source.

Sound effects in `assets/audio/sfx` are edited from these CC0 packs:
[37 hits/punches](https://opengameart.org/content/37-hitspunches) by Independent.nu,
[Swishes Sound Pack](https://opengameart.org/content/swishes-sound-pack), and
[Sci-Fi Sounds](https://opengameart.org/content/sci-fi-sounds) by Kenney.

Volt's zap and thunder sounds were synthesised for this game.

The Kamehameha voice lines in `assets/audio` are an original recording made for this game.
