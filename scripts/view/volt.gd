extends "res://scripts/view/figures.gd"
## Volt's lightning: what sets it off and how it is drawn.

## Watches Volt from tick to tick and sets off the lightning for what changed.
func _volt_effects() -> void:
	for z in zaps.duplicate():
		z.life -= 1
		if z.life <= 0:
			zaps.erase(z)
	for i in 2:
		var p = sim.fighters[i]
		var foe = sim.fighters[1 - i]
		var was: Dictionary = volt_seen[i]
		volt_seen[i] = {"x": p.x, "y": p.y, "move": p.move, "t": p.t, "foe_hp": foe.hp}
		if not Volt.is_volt(p) or was.is_empty():
			continue
		var from := Vector2(was.x, Sim.FLOOR - was.y - 70.0)
		var here := Vector2(p.x, Sim.FLOOR - p.y - 70.0)
		# Flash Step and Chain Rush leave the path they took hanging in the air.
		if p.move in ["flash_step", "chain_rush", "barrage"] and absf(p.x - was.x) > 30.0:
			_zap("path", from, here, 14)
			_zap("nova", here, here, 10)
		if foe.hp < was.foe_hp:
			var at := Vector2(foe.x, Sim.FLOOR - foe.y - 70.0)
			_zap("nova", at, at, 12)
			shake = maxf(shake, 5.0)
		if p.move == "thunder_drop" and p.t >= Volt.DROP_LAND and was.t < Volt.DROP_LAND:
			var foot := Vector2(p.strike_x, Sim.FLOOR)
			_zap("strike", foot, foot, 24)
			shake = 24.0
			flash = maxf(flash, 0.5)
		if p.move == "thunder_dragon" and p.t >= Volt.DRAGON_AT and was.t < Volt.DRAGON_AT:
			shake = maxf(shake, 18.0)
			flash = maxf(flash, 0.4)
		if p.move == "thunderclap" and p.t == Volt.CLAP_TICK and was.t != Volt.CLAP_TICK:
			_zap("clap", Vector2(p.x, Sim.FLOOR), Vector2(p.x, Sim.FLOOR), 18)
			shake = maxf(shake, 14.0)
		if p.move == "rising_arc" and p.t >= Volt.ARC_HIT and was.t < Volt.ARC_HIT:
			var foot := Vector2(p.x + p.face * 55.0, Sim.FLOOR)
			_zap("pillar", foot, foot - Vector2(0, Volt.ARC_TOP + 40.0), 16)
			shake = maxf(shake, 9.0)
	for ev in sim.events:
		if ev.type == "hit" and ev.move in ["thunder_fist", "volt_upper"] and not ev.blocked:
			var hit_at := Vector2(ev.x, Sim.FLOOR - ev.y)
			_zap("discharge", hit_at, hit_at, 12)
			shake = maxf(shake, 9.0)
	for ev in sim.events:
		if ev.type == "cage":
			var foot := Vector2(ev.x, Sim.FLOOR)
			_zap("nova", foot - Vector2(0, 70), foot - Vector2(0, 70), 14)
			shake = maxf(shake, 8.0)
	for ev in sim.events:
		if ev.type == "burst" and Volt.is_volt(sim.fighters[ev.i]):
			var p = sim.fighters[ev.i]
			var at := Vector2(p.x, Sim.FLOOR - p.y - 70.0)
			_zap("discharge", at, at, 20)
			shake = maxf(shake, 14.0)
			flash = maxf(flash, 0.35)

func _zap(kind: String, at: Vector2, to: Vector2, life: int) -> void:
	zaps.append({"kind": kind, "at": at, "to": to, "life": life, "max": life})

## Electric Cage: where it will close, then the cage itself.
func _cages(front: bool) -> void:
	for p in sim.fighters:
		if p.state == "power" and p.move == "electric_cage" and p.t < Volt.CAGE_AT:
			VoltFX.cage(self, p.strike_x, Sim.FLOOR, sim.tick, front, 0.2 + 0.4 * p.t / Volt.CAGE_AT)
		elif p.caged > 0:
			VoltFX.cage(self, p.x, Sim.FLOOR - p.y, sim.tick, front)

## The new powers' shapes that sit on Volt himself.
func _volt_shapes(i: int) -> void:
	var p = sim.fighters[i]
	if p.state != "power":
		return
	if p.move == "volt_cyclone":
		VoltFX.cyclone(self, Vector2(p.x, Sim.FLOOR - p.y - 55.0), sim.tick, float(p.t) / Volt.CYCLONE_TICKS)
	elif p.move == "spear_charge":
		VoltFX.spear(self, anims[i].joint(p, 4), p.face, sim.tick, p.charge, false)
	elif p.move == "thunder_dragon" and p.t < Volt.DRAGON_AT:
		var hands: Vector2 = anims[i].joint(p, 4)
		var k := float(p.t) / Volt.DRAGON_AT
		for n in 8:   # current drawn in from all round
			var way := Vector2.from_angle(n * TAU / 8.0 + sim.tick * 0.12)
			VoltFX.bolt(self, hands + way * (130.0 - 90.0 * k), hands, 2.0, sim.tick / 2 + n, k, 0)
		draw_circle(hands, 8.0 + 16.0 * k, Color(VoltFX.MID, 0.8))
		draw_circle(hands, 4.0 + 8.0 * k, VoltFX.CORE)

func _draw_lightning() -> void:
	for i in 2:
		var p = sim.fighters[i]
		if p.mark > 0:
			var body := Vector2(p.x, Sim.FLOOR - p.y - 65.0)
			VoltFX.crackle(self, body, 50.0, 110.0, 3, 1.2, sim.tick, i * 100.0)
			_mark(Vector2(p.x, Sim.FLOOR - p.y - 150.0))
		if not Volt.is_volt(p):
			continue
		if Volt.gone(p):
			VoltFX.warning(self, p.strike_x, Sim.FLOOR, Volt.DROP_WIDE, float(p.t - Volt.DROP_GONE) / (Volt.DROP_LAND - Volt.DROP_GONE), sim.tick)
			continue
		var centre := Vector2(p.x, Sim.FLOOR - p.y - 65.0)
		# The fuller the meter, the more Volt crackles.
		VoltFX.crackle(self, centre, 40.0, 110.0, (12 if Volt.overloaded(p) else int(p.ki / 20.0)), 1.0, sim.tick, 40.0 + i)
		# Every punch and kick drags lightning along the limb's path.
		var trail: Array = anims[i].trail
		for n in range(1, trail.size()):
			if trail[n].id == trail[n - 1].id:
				VoltFX.bolt(self, trail[n - 1].at, trail[n].at, 2.6, sim.tick / 2 + n, 0.9, 1)
		if p.state == "power" and p.move in ["spark", "flash_step", "rising_arc", "thunder_drop", "chain_rush", "barrage", "volt_cyclone", "electric_cage", "spear_charge", "thunder_dragon"]:
			VoltFX.crackle(self, centre, 70.0, 130.0, 7, 1.8, sim.tick, 80.0 + i)
	for z in zaps:
		var k: float = 1.0 - float(z.life) / z.max
		match z.kind:
			"path":
				VoltFX.bolt(self, z.at, z.to, 5.0 * (1.0 - k) + 1.0, sim.tick / 2, 1.0 - k, 4)
			"nova":
				VoltFX.nova(self, z.at, 60.0, 7, 2.2, k, sim.tick)
			"discharge":
				VoltFX.nova(self, z.at, 190.0, 14, 4.0, k, sim.tick)
				draw_arc(z.at, 30.0 + 150.0 * k, 0.0, TAU, 48, Color(VoltFX.MID, 1.0 - k), 4.0, true)
			"pillar":
				VoltFX.bolt(self, z.at, z.to, 8.0 * (1.0 - k) + 1.0, sim.tick / 2, 1.0 - k, 4)
				VoltFX.bolt(self, z.at, z.to + Vector2(30, 20), 3.0, sim.tick / 2 + 9, 1.0 - k, 2)
				VoltFX.crackle(self, z.at, 110.0, 20.0, 8, 1.6, sim.tick, 7.0, 1.0 - k)
			"strike":
				VoltFX.strike(self, z.at.x, z.at.y, k, sim.tick)
			"clap":
				VoltFX.clap(self, z.at, Volt.CLAP_RANGE, k, sim.tick)

## Additive light behind the lightning, on the glow layer.
func _volt_glow() -> void:
	for p in sim.fighters:
		if Volt.is_volt(p) and not Volt.gone(p) and p.ki >= 40.0:
			FX.aura_glow(glow, Vector2(p.x, Sim.FLOOR - p.y), VoltFX.OUTER, 1.0 if Volt.overloaded(p) else p.ki / 250.0, sim.tick)
	for b in sim.projectiles:
		if b.get("dragon", false):
			FX.charge_glow(glow, Vector2(b.x - signf(b.vx) * 46.0, Sim.FLOOR - b.y), 15.0, sim.tick)
		elif b.get("spark", false):
			FX.charge_glow(glow, Vector2(b.x, Sim.FLOOR - b.y), 14.0, sim.tick)
	for z in zaps:
		var fade: float = float(z.life) / z.max
		var size := 420.0 if z.kind == "strike" else (260.0 if z.kind in ["discharge", "pillar"] else 110.0)
		var at: Vector2 = z.to if z.kind == "path" else (z.at + z.to) * 0.5
		FX._sprite(glow, "orb", at, Vector2(size, size), Color(VoltFX.OUTER, fade))

## A small bolt over a fighter that Volt has Marked.
func _mark(at: Vector2) -> void:
	draw_polyline(PackedVector2Array([at + Vector2(5, -14), at + Vector2(-4, 0), at + Vector2(3, 0), at + Vector2(-6, 14)]), Color("7df9ff"), 3.0)
