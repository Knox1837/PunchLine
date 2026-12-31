extends RefCounted
## Volt's rules: the Static meter. All timings in ticks.

const GAIN := 12.0          # Static for each unblocked punch or kick
const DRAIN_AFTER := 180    # ticks without landing a hit before it leaks
const DRAIN := 5.0 / 60.0   # per tick

static func is_volt(f) -> bool:
	return f.kit.get("static", false)

static func update(f) -> void:
	f.idle_ticks += 1
	if f.idle_ticks > DRAIN_AFTER:
		f.ki = maxf(0.0, f.ki - DRAIN)

static func landed(f) -> void:
	f.idle_ticks = 0
	f.ki = minf(100.0, f.ki + GAIN)
