# PunchLine (Godot 4.4 or newer, standard version)

## How to run

1. Install Godot 4.4 or newer (standard version, not .NET) from https://godotengine.org/download.
2. Open Godot, click Import, select this folder's `project.godot`, then Import & Edit.
3. Press F5 (or the Play button). The main scene is `main.tscn`.

Or from a terminal (use the path to your Godot program):

    godot --path .

## Controls

| Action | Blue | Red |
|---|---|---|
| Move / jump / block | `A` `D` / `W` / `S` | arrows: left, right / up / down |
| Punch / kick / Ki | `F` / `G` / `H` | `K` / `L` / `;` |

`P` hands Red to the CPU, `R` restarts, `N` switches to the next stage.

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
| Combo breaker | Ki while being hit (costs 35 Ki) |

Throws beat blocking and parrying, strikes beat throws, and jumping avoids them.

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
| air: P, K, P | Air punch, air kick, slam |
| air: P P / K P | Slam early |

**Air combos:** after an Uppercut or Flip kick lands, press jump to chase, then use an air string.

A string is capped at 7 hits: the seventh knocks the victim clear. Hitstun also
shrinks as a string grows, and a held block comes up the moment stun ends.

### Ki powers

| Power | Input | Ki |
|---|---|---|
| Ki blast | tap Ki | 15 |
| Kamehameha | hold Ki to charge, release to fire | 30 |
| Laser eyes | jump + Ki, or Ki in the air | 25 |
| Power up | hold block + Ki | refills |
| Spirit Bomb | away + Ki with a full meter, release to throw | all |

**Beam clash:** if both players fire a Kamehameha together, or one fires while the
other is still charging, the beams collide. Both pay the usual 30 Ki, and whoever
has more Ki left wins. If that is equal the fuller charge wins, and if that is
equal too, both are thrown back unhurt.

## Stages

`N` cycles through the stages. Stage rules are data in `scripts/sim/stage.gd`.

| Stage | What changes |
|---|---|
| Night Arena | Nothing: the original rules, no items or hazards |
| Moon | Low gravity, so jumps and launches go much higher. Items drop |
| Frozen Lake | Slippery floor, and snowballs to throw. Items drop |
| Lava Field | A geyser glows on the floor for 1.5 s, then erupts. They come faster as the fight goes on |

**Items** fall every 15 s at fixed spots and are taken by touching them: a senzu
bean heals 25 HP, a Ki orb restores 40 Ki. An unclaimed item vanishes after 10 s.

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

To see how the CPU copes with each stage (knockout rate, match length, geyser burns, snowballs):

    godot --headless --path . --script res://tools/bot_eval.gd

DevOps: .github/workflows/godot-ci.yml tests each pull request, and a tag such as
v0.1.0 publishes a release containing the project source.

Sound effects in `assets/audio/sfx` are edited from these CC0 packs:
[37 hits/punches](https://opengameart.org/content/37-hitspunches) by Independent.nu,
[Swishes Sound Pack](https://opengameart.org/content/swishes-sound-pack), and
[Sci-Fi Sounds](https://opengameart.org/content/sci-fi-sounds) by Kenney.

The Kamehameha voice lines in `assets/audio` are an original recording made for this game.
