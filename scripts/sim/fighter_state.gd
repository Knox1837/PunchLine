extends RefCounted
## Everything a fighter remembers from tick to tick, and the numbers it moves by.
## fighter.gd extends this with what it does with them.

const Roster := preload("res://scripts/sim/roster.gd")

const WALK := 4.5
const JUMP_VY := 13.0
const AIR_JUMP_VY := 11.0   # a second jump, made in the air by a kit that has one
const AIR_TOP := 280.0      # it carries no higher than this, however weak the gravity
const GRAVITY := 0.7
const SQUAT_TICKS := 4
const LEFT := -300.0   # the stage runs from here
const WIDTH := 1200.0  # to here, its right-hand wall
const MARGIN := 25.0
const BODY_H := 130.0
const PASS_GAP := 35.0   # how close an air rush comes

const PARRY_TICKS := 6      # window after a fresh block press
const PARRY_COOLDOWN := 24  # ticks before another press can open a window

const PERFECT_TICKS := 3    # blocking this close to the hit is a perfect parry
const PERFECT_KI := 20.0    # on top of what any parry pays
const PERFECT_SHADOW := 25.0
const FREE_DASH := 40       # ticks in which one tap dashes after a perfect parry

const PARRY_STUN := 30      # attacker's stun after being parried

const DOWN_TICKS := 40
const GETUP_TICKS := 18
const WAKE_GRACE := 10    # still untouchable this long after getting up

const MAX_STRING := 7     # this many hits in one string knocks the victim clear
const STRING_RESET := 30  # ticks free of stun before the string is forgotten
const STUN_DECAY := 2     # stun lost per hit after the third
const MIN_STUN := 12      # still long enough for cancel chains to connect

const BURST_COST := 35.0
const BURST_RANGE := 170.0
const BURST_GRACE := 24

const DASH_TAP := 14        # second press must come within this many ticks
const DASH_TICKS := 14
const DASH_SPEED := 11.0
const BACKDASH_SPEED := 9.0
const BACKDASH_SAFE := 8    # invulnerable ticks at the start of a backdash

# Air recovery: jump tapped early in a launch flips the victim out.
const RECOVER_AT := 10      # the flip happens no sooner than this into the launch
const RECOVER_TO := 18      # the last tick a tap still counts
const RECOVER_GRACE := 8    # untouchable only this long, so it can be baited

# Overdrive: once a match, low health brings a short burst of power.
const OVERDRIVE_AT := 0.3     # share of full health that sets it off
const OVERDRIVE_TICKS := 300  # 5 s
const OVERDRIVE_SPEED := 1.35
const OVERDRIVE_COST := 0.5   # share of the usual Ki cost

const THROW_SLOP := 2       # punch and kick this close together count as a throw

const SLIDE := 0.3          # share of the usual friction left on a floor with no grip at all

var gravity := GRAVITY  # set per stage by the sim
var grip := 1.0         # floor traction, set per stage; below 1 the fighter slides
var skid := false       # sliding on, feet planted, rather than walking
var x := 0.0
var y := 0.0
var vx := 0.0
var vy := 0.0
var face := 1
var hp := 100
var ki := 25.0
var state := "normal"   # normal squat air attack power hitstun blockstun launched down getup
var move := ""
var t := 0              # ticks spent in the current state
var hit_done := false
var blocking := false
var parry := 0          # ticks left in the parry window
var parry_cd := 0
var stun := 0
var chain_next := ""
var buffer := ""
var buffer_ttl := 0
var juggle := 0
var air_combo := false        # being juggled (see air.gd)
var air_n := 0                # hits taken in this air combo
var air_ticks := 0
var hang := 0                 # ticks of light gravity after an air hit
var use_id := 0               # counts the moves this fighter has started
var air_recent: Array[String] = []   # the last moves to hit in this air combo
var air_use := -1             # the use_id of the last one counted
var stale_ttl := 0            # ticks left to tap jump out of a repeated move
var stale_lock := false       # jumped at the wrong time: the next repeat offers nothing
var stale_shut := false       # this window is the one that was forfeited
var bounced := false
var combo := 0
var chain_hits := 0     # hits taken in the current string
var calm := 0           # ticks since last stunned or floored
var grace := 0          # ticks of invulnerability left
var knocked_away := false
var tap_dir := 0
var tap_ttl := 0
var dash_dir := 0
var connected := false   # the current move landed unblocked
var guarded := false     # or was stopped by a block
var air_used := false    # a whiffed air move is the last until landing
var air_next := ""       # the air move pressed during this one
var cyclone_used := false   # Volt Cyclone is once per jump
var air_jumps := 0       # jumps left before landing (see roster.gd)
var chasing := false     # jumped after a launched foe
var flare := 0           # ticks left of a flare dash (see cinder.gd)
var flare_dir := 1.0     # the way it flies
var flares := 0          # dashes used since landing
var burn := 0            # ticks toward the next point lost to full Heat
var charge := 0.0
var ki_hold := 0         # ticks Ki was held past the point a blast would fire
var held: Dictionary = {}
var weapon := ""         # the weapon in hand, if any (see weapons.gd)
var title := ""
var walk := 0.0
var kit_id := Roster.DEFAULT
var kit: Dictionary = {}  # the character's numbers (see roster.gd)
var rules: GDScript       # where it differs from the rest (see fighters/rules.gd)
var max_hp := 100
var shadow := 0.0         # the Ninja's gauge, in place of Ki (see ninja.gd)
var pouch := 0            # kunai ready to throw
var refills: Array = []   # ticks until each thrown one is replaced
const LEAP_CROUCH := 14
const LEAP_HEIGHT := 150.0
const LEAP_DIST := 260.0
const LEAP_COOLDOWN := 180
const LEAP_LAND := 20     # stuck this long after a heel drop that missed or was blocked
var leap_cd := 0
const GUILLOTINE_LAND := 36
var land_ticks := LEAP_LAND   # how long this landing holds him
const LEAP_GRACE := 10   # a touch pad cannot hold down and up at once
var guard_t := 0
const RICO_HOP := 4.0   # how fast he hops back before kicking off
const RICO_HEIGHT := 45.0
const RICO_CLING := 12   # the pause in mid air, the foe's warning
const RICO_LAND := 30    # stuck this long after a Ricochet that missed or was blocked
var rico_from := Vector2.ZERO   # where he pushed off, for the wind burst
var rico_cling := 0
const RICO_DIVE := 5.0   # how steeply the one started in the air comes down
var rico_air := false
const RICO_COST := 40.0
const RICO_WALL_COST := 30.0     # with a wall behind him
const RICO_WALL_RANGE := 220.0   # how close that wall must be
var rico_wall := false
const RICO_CHASE_COST := 15.0   # on top, to jump after a clean hit
const RICO_CHASE_TICKS := 24    # how long after the hit jump can still do it
const RICO_POP := 12.0          # how high that sends them
var rico_window := 0
var sub_cd := 0           # ticks until the Substitution is ready again
var warp := 0             # ticks left to teleport to a kunai that landed
var warp_cd := 0          # ticks until a teleport can be offered again
var rasengan := 0         # ticks left on the Rasengan in hand, if one is formed
var recover_asked := false   # jump was tapped in time during this launch
var no_recover := false      # this launch cannot be flipped out of (a throw)
var free_dash := 0           # ticks left to dash with a single tap
var overdrive := 0           # ticks of overdrive left
var overdrive_used := false
var mark := 0                # ticks left on the Mark Volt has put on this fighter
var rushed := false           # already Chain Rushed in the current string
var strike_x := 0.0           # where a Thunder Drop will land
var overload := 0          # ticks of Electrical Overload left (see volt.gd)
var cage_cd := 0             # ticks until Volt can cast Electric Cage again
var caged := 0               # ticks left held in an Electric Cage
var idle_ticks := 0          # ticks since Volt last landed a hit
var aim := 0.0              # height the eye beam points at
var beam_to := Vector2.ZERO # where the eye beam ends: stage x, height
var laser_jump := false     # the eye beam was started with jump held too
