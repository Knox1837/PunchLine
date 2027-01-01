# Air Combat Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Long, fast air combos with six air moves, where repeating a move gives the victim a way out.

**Architecture:** Air-combo state and rules go in a new static module `scripts/sim/air.gd` (like `ninja.gd`), with the state stored on the victim in `fighter.gd`. `sim.gd` calls it from the two places damage lands. Drawing, sound and CPU only read that state and its events.

**Tech Stack:** Godot 4.4+ GDScript, headless tests.

**Spec:** `docs/superpowers/specs/2027-01-01-air-combat-design.md`

## Global Constraints

- Rules live in `scripts/sim*`: deterministic, 60 ticks a second, no randomness.
- No new keys. Ground damage and ground strings do not change.
- Reuse existing sounds and effects.
- Move memory 3; air limit 240 unfrozen ticks; full melee air combo about 35 health.
- Only the first 4 air-combo hits build meter (Ki, Static or shadow). Not in the spec: without it one combo fills the meter.
- Tests: `godot --headless --path . --script res://tests/run_tests.gd` must print `ALL TESTS PASSED` (run `--import` once first). `godot_console` is on PATH.
- Never commit the line-ending-only changes to `*.import` or `project.godot`; `git add` named files.

## Review Focus

- Jump held down from before a stale hit: no escape (Task 3).
- Attacker or victim KO'd, round reset, or combo breaker mid-air-combo: state fully cleared (Task 1).
- A throw's knockdown still cannot be juggled once the 3-hit cap is gone (Task 1).
- Both fighters attacking each other in the air on the same tick: both take the hit, no stuck state (Task 2).
- Cornered at a wall or under Moon gravity: pair stays on screen and together (Task 2).

---

### Task 1: Air combo state and limits

**Files:**
- Create: `scripts/sim/air.gd`, `tests/suite_air.gd`
- Modify: `scripts/sim.gd` (`_apply_hit`, `power_hit`, `_gain`), `scripts/sim/fighter.gd` (`update`, `count_hit`, `_recover`, `_burst`, `_launched_physics`), `scripts/sim/ninja.gd` (`substitute`), `tests/run_tests.gd`, `tests/suite_combos.gd`

**Interfaces (Produces):**
```gdscript
# fighter.gd, on the victim
var air_combo := false
var air_n := 0        # melee/power hits landed in this air combo
var air_ticks := 0
var hang := 0         # gravity is scaled by Air.HANG_GRAVITY while > 0

# air.gd
const LIMIT := 240
const DECAY := 0.75
const FLOOR := 0.15
const GAIN_HITS := 4
const HANG_TICKS := 14
const HANG_GRAVITY := 0.25
const SPIKE := Vector2(3.0, -12.0)
static func damage(base: float, n: int) -> int   # max(1, roundi(base * max(FLOOR, pow(DECAY, n))))
static func begin(foe) -> void                   # no-op if already in one
static func end(foe) -> void                     # clears every air-combo field
static func tick(f) -> void                      # first thing in update(): counts, and ends on state normal/air/down/getup
```

Rules:
- A hit on a foe that is `launched` or `air_combo` is a juggle: call `begin`, set state back to `launched`, damage is `Air.damage(mv.dmg * power, air_n)` plus overload bonus, then `air_n += 1`. Clone hits do not add to `air_n`.
- Stop incrementing `juggle`. Keep `juggle >= 3 → return`, which now only serves the throw.
- `count_hit` never knocks away while `air_combo`.
- `air_ticks >= LIMIT` at a melee hit: launch is `SPIKE` and `knocked_away = true` (already means invulnerable until up). The move `air_slam`/`air_cleave` does the same at any time. Then `end(foe)`.
- `power_hit` in an air combo keeps the victim `launched` (`vy = maxf(vy, 6.5)` when its launch is zero).
- `_launched_physics`: ignore the early-recovery tap while `air_combo`.
- `_burst`, `substitute`, `_recover` call `end` on the victim. A new round already builds new fighters.
- `_gain` is skipped for a hit when `foe.air_combo and foe.air_n > GAIN_HITS`.

- [ ] **Step 1: Write `tests/suite_air.gd` and register it in `run_tests.gd`**

```gdscript
static func juggle_sim():   # blue at (400,100) "air", chasing; red at (460,100) "launched", vy 0
```
Tests and assertions:
- `test_damage_falls_and_full_combo_is_about_35`: uppercut 8 plus `Air.damage` over 16 hits cycling 4,6,6,5 is in 28..40.
- `test_more_than_three_juggle_hits`: five `power_hit`s of 1 on a launched red all lower hp.
- `test_seventh_hit_does_not_knock_away_in_air`: with `chain_hits = 6`, a juggle hit leaves `knocked_away == false`.
- `test_time_limit_spikes`: `air_ticks = 240`, air punch connects → `knocked_away`, red `vy < 0`, then reaches `down`.
- `test_no_early_recovery_inside_air_combo`: `air_combo = true`, red taps jump for 12 ticks → still `launched`.
- `test_breaker_and_knockdown_clear_the_combo`: after `_burst`, and after reaching `down`, `air_combo == false`, `air_n == 0`.
- `test_throw_still_cannot_be_juggled`: throw red, hit during the launch → hp unchanged.
- `test_meter_stops_after_four_air_hits`: `air_n = 5`, a connecting air punch leaves blue's `ki` unchanged.

Delete `test_juggle_cap` from `suite_combos.gd`.

- [ ] **Step 2: Run tests, see them fail** (no `air.gd`).
- [ ] **Step 3: Implement the interface and rules above.**
- [ ] **Step 4: Run tests, all pass.**
- [ ] **Step 5: Commit** `feat: air combo state, scaling and limits`

### Task 2: Six air moves and air flow

**Files:**
- Modify: `scripts/sim/moves.gd`, `scripts/sim/roster.gd`, `scripts/sim/fighter.gd`, `scripts/sim/volt.gd` (`press`), `scripts/anim_data.gd` (`ATTACKS`), `scripts/anim.gd` (`BLADES`, `on_hit` gut list adds `air_spin`)
- Test: `tests/suite_air.gd`

**Interfaces:**
- Consumes: Task 1's `hang`, `Air.HANG_TICKS`.
- Produces: `fighter.gd func air_move(button: String, inp: Dictionary) -> String`; moves `air_rush`, `air_spin`, `air_flip`, `air_lunge`; `const Moves.AIR := ["air_punch","air_kick","air_rush","air_spin","air_flip"]` (cancel set, slam excluded); fields `air_next := ""`, `cyclone_used := false`.

| Input | Move | startup/hold/recovery | dmg | reach | launch applied to a juggled foe |
|---|---|---|---|---|---|
| punch | `air_punch` | existing | 4 | 82 | hang |
| kick | `air_kick` | existing | 6 | 84 | hang |
| toward+punch | `air_rush` | 6/6/8, attacker `vx = face*9` during startup | 6 | 96 | (7, 2) |
| toward+kick | `air_spin` | 7/6/8 | 5 | 90 | hang |
| away+kick | `air_flip` | 6/6/9 | 5 | 86 | (1, 8), attacker rises too |
| away+punch | `air_slam` | existing | 9 | 90 | `SPIKE` |

- All have `max_h` 140, `air: true`, `next: {}` (remove the old `next` on `air_punch`, `air_kick`, `air_slash`).
- `air_lunge` is the Ninja's `air_rush`: same numbers +1 dmg, +2 startup, `sword: true`; add `"air_rush": "air_lunge"` to its swap.
- Rasengan in hand: any air punch still becomes `air_rasengan`.
- A press during an air move stores `air_next = air_move(...)` (latest wins). After `connected`, a different move in `Moves.AIR`, or the slam, cancels at once; the same move starts when the current one ends. `air_slam` itself cannot be cancelled.
- An unblocked air hit (not slam) on an airborne foe: attacker `air_used = false`, `chasing = true`, both `hang = HANG_TICKS`, attacker `vy` = victim `vy` (2.0, or the table's). A whiff leaves `air_used` true. No upward velocity above `AIR_TOP`.
- Volt Cyclone uses `cyclone_used` (reset on landing), not `air_used`, so it stays once per jump.

- [ ] **Step 1: Write failing tests**
  - `test_directions_pick_air_moves`: the six inputs give the six moves; Ninja gives `air_slash`, `air_lunge`, `air_cleave`.
  - `test_air_hit_cancels_into_another`: punch connects, kick pressed → `move == "air_kick"` before the punch's recovery ends.
  - `test_landed_hit_allows_another_and_whiff_does_not`.
  - `test_six_hit_chain_stays_airborne`: punch, kick, toward+punch, toward+kick, punch, kick each pressed on contact → 6 hits, both `y > 0`.
  - `test_slam_knocks_down_and_ends`: → red `down`, no further damage from attacks.
  - `test_air_trade_hits_both`.
  - `test_wall_and_moon_stay_together`: at `x = Sim.WIDTH - 60` and with stage `moon`, after 4 hits `abs(dx) < 100` and `y <= 400`.
  - `test_cyclone_once_per_jump`.
- [ ] **Step 2: Run, fail.**
- [ ] **Step 3: Implement, including poses for `air_rush`, `air_spin`, `air_flip`, `air_lunge`** (the existing `suite_anim` strike-extension test checks them). Update any old test that relied on P K slamming.
- [ ] **Step 4: Run, pass.**
- [ ] **Step 5: Commit** `feat: six air moves that cancel into each other`

### Task 3: Variety rule and escape

**Files:**
- Modify: `scripts/sim/air.gd`, `scripts/sim/fighter.gd`, `scripts/sim.gd`, `scripts/sim/powers.gd`, `scripts/sim/volt.gd`, `scripts/sim/weapons.gd`
- Test: `tests/suite_air.gd`

**Interfaces (Produces):**
```gdscript
# fighter.gd
var use_id := 0                    # +1 on every start_move, on the attacker
var air_recent: Array[String] = [] # on the victim, at most 3
var air_use := -1
var stale_ttl := 0
var stale_lock := false
# air.gd
const MEMORY := 3
const STALE_STOP := 20
const STALE_WINDOW := 6
static func register(sim, foe, move: String, use: int) -> void
```
- `register` does nothing outside an air combo or when `use == foe.air_use`. Otherwise it records the move; if it was already in `air_recent` it emits `{"type": "stale", "i": victim, "locked": stale_lock}`, raises `sim.freeze` to `STALE_STOP`, and sets `stale_ttl = STALE_WINDOW` unless locked (locked: consume the lock instead).
- Call it for melee hits by a real fighter (not clones) and for `power_hit` and thrown weapons. Projectile dictionaries (blast, spark, spear, dragon, bomb, kunai) carry `src` and `use` from when they were fired. Snowballs and hazards do not call it.
- In `update`: a jump press while `stale_ttl > 0` and state `launched`/`hitstun` calls `_recover`. A jump press during `air_combo` with `stale_ttl == 0` sets `stale_lock`.
- `stale_ttl` counts down only on unfrozen ticks; presses during the pause already arrive through `sim.latched`.

- [ ] **Step 1: Write failing tests**
  - `test_repeat_within_three_is_stale`: punch, kick, punch → one `stale` event on the third.
  - `test_cycle_of_four_never_stale`: four moves twice → no event.
  - `test_multi_hit_counts_once`: same `use` three times → no event.
  - `test_tap_in_the_pause_escapes`: press jump during freeze → red state `air`, `air_combo == false`.
  - `test_early_press_locks_out`: tap before the stale hit → tapping in the pause leaves red `launched`; the next stale hit can be escaped.
  - `test_held_jump_does_not_escape`.
  - `test_late_press_does_not_escape`: 10 unfrozen ticks after → still in combo.
  - `test_projectile_keeps_its_own_move`.
- [ ] **Step 2: Run, fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run, pass.**
- [ ] **Step 5: Commit** `feat: repeated moves open an escape from air combos`

### Task 4: CPU

**Files:**
- Modify: `scripts/ai.gd`
- Test: `tests/suite_air.gd`

**Interfaces:** Consumes `Moves.AIR`, `air_recent`, `stale_ttl`, `air_combo`. `LEVELS` gains `escape` (0.15 / 0.45 / 0.75) and `vary` (0.35 / 0.7 / 0.95); `_follow_up(me, foe, cfg, last)`.

- Victim: one `escape` roll per stale window, then press jump. No early-recovery or other jump press while `me.air_combo`.
- Attacker, airborne (including during an air move): with chance `vary`, pick a move from `Moves.AIR` not in `foe.air_recent`, else any; press its keys (direction relative to foe). Slam with chance 0.3 once `foe.air_n >= 6`.

- [ ] **Step 1: Failing tests** with `seed(1)`: `test_cpu_hard_varies_air_moves` (hard attacker lands ≥4 different air moves over 20 set-up juggles); `test_cpu_escapes_stale_by_level` (over 200 windows, hard escapes more than easy); `test_cpu_does_not_mash_when_juggled` (no jump press while `air_combo` and `stale_ttl == 0`).
- [ ] **Step 2: Run, fail.** - [ ] **Step 3: Implement.** - [ ] **Step 4: Run, pass**, then run `tools/bot_eval.gd` and record that matches still end.
- [ ] **Step 5: Commit** `feat: CPU air combos and escapes`

### Task 5: Feedback, HUD and README

**Files:**
- Modify: `scripts/view/feedback.gd`, `scripts/view/hud.gd` (`_prompts`), `scripts/sfx.gd` (`cues`), `README.md`
- Test: `tests/suite_air.gd`

- On `stale`: callout "REPEAT!", a ring, the `parry` cue.
- While `stale_ttl > 0` or frozen from a stale hit: a keycap over the victim labelled "JUMP!" (`SPACE`, `UP` for Red offline, `UP` on mobile), drawn with `_keycap`; greyed when locked. Hidden for the CPU.
- README: replace the air rows of the strings table and the **Air combos** line with the six-move table, the repeat rule, the lockout, the time limit; remove "7 hits" for air combos.

- [ ] **Step 1: Failing test** `test_stale_has_a_cue`: `Sfx.cues` for a `stale` event includes `"parry"`.
- [ ] **Step 2: Run, fail.** - [ ] **Step 3: Implement.** - [ ] **Step 4: Run, pass.**
- [ ] **Step 5: Launch the game (`godot --path .`) and check** each fighter's new poses, the prompt, and that a juggle stays on screen.
- [ ] **Step 6: Commit** `feat: show repeats in air combos; document air combat`
