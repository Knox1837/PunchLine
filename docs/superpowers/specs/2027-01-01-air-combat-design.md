# Air combat with a variety rule

Size: a project. Items marked **(my call)** were not discussed and need approval.

## Intent

Fast Devil May Cry-style air fighting in PunchLine: launch, chase, chain move
after move, finish with a slam. PunchLine is player against player as well as
against the CPU, so the person being juggled must have a way out that depends on
how the attacker plays. Variety keeps them trapped; repeating gets them free.

## Goals

- Long, fluid air combos that feel fast and look spectacular.
- Creative play is rewarded and mashing is punished.
- The victim watches for a clear signal and can act on it.
- A long combo does not decide a round by itself.

## Non-goals

- No style meter or style rank, no new breakout meter, no fighting back in mid-air.
- No air dash **(my call)**.
- No changes to ground strings, Ki powers or specials beyond what is listed here.

## Anti-goals

- An inescapable combo.
- A victim who escapes by mashing jump without watching.

## How it plays

### Starting
Unchanged: Uppercut (Volt: Lightning Uppercut, Ninja: Rising Cut) or Flip kick
lands, jump chases. An **air combo** begins with the first hit on a launched foe
and ends only when the victim is knocked down, recovers or breaks out
**(my call)**. The first bounce off the floor does not end it, and neither does
moving between hitstun and launched in the air.

### Air moves **(my call)**
Three moves are too few for a variety rule, so there are six. "Toward" and "away"
are relative to the opponent.

| Input in the air | Move | What it does |
|---|---|---|
| punch | air punch (existing) | quick hit |
| kick | air kick (existing) | reaches a bit further |
| toward + punch | air rush (new) | closes the gap, carries both forward |
| toward + kick | air spin (new) | a spinning strike, one hit |
| away + kick | air flip (new) | pops both higher |
| away + punch | slam (existing move, now on its own input) | finisher: spikes the foe, ends the combo |

**This changes an existing control (my call):** today punch after an air punch or
air kick is the slam (P K P, P P, K P). Those are replaced by the table, so each
input always means the same move, and the slam is only away + punch. Mashing
punch now repeats the air punch, which goes stale.

A slam ends in a knockdown that cannot be followed up.

All three fighters get all six. The Ninja's punch moves are katana cuts, as now.

### Flow
- An air hit that lands can be cancelled into any other air move.
- A landed air hit holds both fighters up briefly, and the attacker tracks the victim.
- A miss or whiff drops the attacker as now: one air attempt per jump unless it lands.
- The 3-hit juggle cap is removed. The 7-hit knock-away does not apply during an
  air combo. Ground strings keep it.

### The variety rule
- A move is **stale** if it was one of the last 3 moves to hit in this air combo
  **(my call)**. So cycling four or more moves never goes stale.
- The ground launcher that started the chase does not count.
- What counts **(my call)**: each deliberate melee move, Ki power or special or
  thrown weapon counts once, however many times it hits. Shadow clone hits,
  snowballs and stage hazards are ignored.
- A stale hit still lands and does its damage. The victim flashes, a jump key
  appears over their head, and the action pauses briefly (about a third of a second).
- A fresh jump press during the pause or just after it flips the victim out, using
  the existing air recovery (a short untouchable moment, no air attack).
- **No mashing out (my call):** a jump press during an air combo outside that
  window (after the launch's own early recovery has passed) locks the victim out
  of the next stale escape.
- If they miss it, the combo continues.

### Other ways out
- The Ki combo breaker, Substitution and Discharge work as now.
- The early jump-to-recover still works on the launch itself. Once hit in the air,
  it no longer applies; only a stale hit opens an escape **(my call)**. Today each
  juggle hit reopens it, which would undercut the variety rule.

### Limits
- After about 4 seconds of air combo (pauses not counted) **(my call)**, the next
  melee hit becomes a forced slam. Damage scaling falls further than today for air
  hits.
- A best-case melee air combo including the launcher takes about 35 health
  **(my call)**. This is a tuning target, not a hard cap: powers, Overload and the
  clone can add to it. Ground damage is unchanged.

### CPU
The CPU performs varied air combos and escapes stale hits. Easy rarely does
either well; hard does both often.

## Constraints

- Godot 4.4+. Rules live in `scripts/sim*` and stay deterministic at 60 ticks a
  second (online play depends on it). No new keys, so touch controls still work.
- New moves need poses, effects and sounds; reuse existing sounds and effects.
- Update the README and the headless tests (`tests/run_tests.gd`). Tests that
  assert the old juggle cap change with it.

## Approaches considered

1. **Variety keeps them trapped (picked).** Closest to Devil May Cry's style
   system. The victim only gets a turn when the attacker slips.
2. **Breakout meter.** Easy to understand, but combos all end alike and the victim
   waits.
3. **Fight back in mid-air.** Most back-and-forth, but the most work, hardest to
   balance, and it cuts combos off often.

## Left to the builder

Exact timings, reach, damage and poses of each move, how strong the hang is, and
the look of the stale flash.
