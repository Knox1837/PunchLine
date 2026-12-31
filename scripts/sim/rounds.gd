extends RefCounted
## Best of three: who has taken which round, and the pauses between them.
## Deterministic like the Sim it watches, so online play stays in step.

const NEEDED := 2    # rounds that win the match
const INTRO := 125   # ticks of "ROUND n" before anyone can act: the longest call fits
const SHOUT := 40    # ticks "FIGHT!" stays up after that
const BREAK := 150   # ticks from a knockout to the next round
const BREAK_PERFECT := 170   # longer, to hear out "Perfect, flawless victory"

var number := 1
var wins: Array = [0, 0]
var champion := -1   # who won the match, -1 while it is still on
var taker := -1      # who took the round just ended, -1 for a draw
var intro := INTRO
var since_ko := -1   # -1 while the round is being fought
var age := 0         # ticks fought this round
var hurt: Array = [false, false]   # lost any health this round, healed or not
var perfect := false   # the round just ended was won without losing any

## True while fighters must wait for the round to begin.
func locked() -> bool:
	return intro > 0

## Call once after each sim.step. True when it is time to set up the next round.
func step(sim) -> bool:
	if intro > 0:
		intro -= 1
		# Drops and geysers count from "FIGHT!", not from the announcement.
		sim.item_timer = 0
		sim.hazard_timer = 0
		return false
	for i in 2:
		if sim.fighters[i].hp < sim.fighters[i].max_hp:
			hurt[i] = true
	if sim.winner == "":
		age += 1
		return false
	if since_ko < 0:
		since_ko = 0
		taker = -1   # a double knockout counts for nobody
		for i in 2:
			if sim.fighters[i].hp > 0:
				taker = i
		perfect = taker >= 0 and not hurt[taker]
		if taker >= 0:
			wins[taker] += 1
			if wins[taker] >= NEEDED:
				champion = taker
		return false
	since_ko += 1
	if champion >= 0 or since_ko < (BREAK_PERFECT if perfect else BREAK):
		return false
	# A drawn round is fought again under the same number.
	if taker >= 0:
		number += 1
	intro = INTRO
	since_ko = -1
	age = 0
	hurt = [false, false]
	perfect = false
	return true

## "ROUND 2", or "FINAL ROUND" when either side would win the match with it.
func title() -> String:
	if wins[0] == NEEDED - 1 and wins[1] == NEEDED - 1:
		return "FINAL ROUND"
	return "ROUND %d" % number
