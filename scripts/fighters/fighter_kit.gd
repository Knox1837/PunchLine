extends RefCounted
## What a fighter's kit.gd builds on. Each one has:
##   KIT        the numbers the sim reads
##   CARD       its colour, line and ratings on the select screen
##   AIR_NAMES  punch, kick, toward+punch, toward+kick, away+kick, then the slam
##   SPECIALS   its combo list rows (see ui/move_list.gd)
##   STRINGS    its ground strings, when they are not the shared ones

# What the dummy presses to set up a combo breaker.
const BREAKER := "foe=punch@8,punch@14,punch@14"
