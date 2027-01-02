extends "res://scripts/view/screen.gd"
## A match on screen: the order the stage, the fighters and their effects are
## drawn in. The game builds on this, and so does the combo list's demonstration.

const Registry := preload("res://scripts/fighters/registry.gd")
const Figure := preload("res://scripts/view/figure.gd")
const Props := preload("res://scripts/view/props.gd")
const Backdrop := preload("res://scripts/view/backdrop.gd")
const World := preload("res://scripts/view/world.gd")
const Cinematics := preload("res://scripts/view/cinematics.gd")
const Hud := preload("res://scripts/view/hud.gd")
const Feedback := preload("res://scripts/view/feedback.gd")
const Lightning := preload("res://scripts/fighters/volt/lightning.gd")
const EclipseCut := preload("res://scripts/fighters/kicker/eclipse_cut.gd")
const Sakura := preload("res://scripts/fighters/ninja/sakura.gd")

## The additive layer the powers' light is drawn on.
func _add_glow_layer() -> void:
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = additive
	glow.draw.connect(_draw_glow)
	add_child(glow)
	# Redraw the layer whenever the stage is redrawn.
	draw.connect(glow.queue_redraw)

func _draw_glow() -> void:
	World.draw_glow(self)

## Turns what the sim did on this tick into poses and effects. A frozen tick
## holds every pose.
func _react(frozen: bool) -> void:
	if not frozen:
		Feedback.animate(self)
	Feedback.effects(self)
	Lightning.volt_effects(self)

## Puts the fighters back and clears the screen. The score is kept.
func _new_round() -> void:
	sim.reset()
	if on_title:
		# Stand them further apart, one under each side's plate.
		sim.fighters[0].x = 250.0
		sim.fighters[1].x = 650.0
		cam_x = 450.0
	anims = [Anim.new(), Anim.new()]
	shades = {}
	puffs = []
	petals = []
	logs = []
	streaks = []
	found = [0, 0]
	last_hp = sim.fighters.map(func(f): return f.hp)
	impacts = []
	zaps = []
	volt_seen = [{}, {}]
	ghosts = []
	callouts = []
	sparks = []
	rings = []
	pop = [0.0, 0.0]
	last_move = ["", ""]
	shake = 0.0
	flash = 0.0
	dim = 0.0
	slowmo = 0
	zoom = 1.0
	_camera(true)
	if on_title:
		# Close in, so the two being picked fill their sides.
		cam_zoom = 1.4

func _draw() -> void:
	var jitter := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	# The camera, then a push in on the point of a finisher.
	var floor_at := Vector2(450, Sim.FLOOR)
	var cam: Vector2 = floor_at - Vector2(cam_x, Sim.FLOOR) * cam_zoom
	var on_screen := cam + zoom_at * cam_zoom
	view_scale = cam_zoom * zoom
	view_offset = cam * zoom + on_screen * (1.0 - zoom) + jitter
	# The sky and scenery are drawn to the screen, sliding by their depth.
	draw_set_transform(jitter)
	var st: Dictionary = sim.stage
	for n in 14:
		draw_rect(Rect2(-20, n * 32 - 20, 940, 53), st.sky_top.lerp(st.sky_bottom, n / 13.0))
	Backdrop.sky(self, st)
	Scenery.draw(self, st, cam_x, cam_zoom, sim.tick)
	draw_set_transform(view_offset, 0.0, Vector2.ONE * view_scale)
	Backdrop.geyser_warning(self)
	if training != null:
		Hud.training_floor(self)
	# The stage darkens while a big power is in play.
	if dim > 0.01:
		draw_rect(Rect2(Sim.LEFT - 200.0, -500, 1900, 1200), Color(0, 0, 0.05, dim))
	if sim.fighters.any(func(p): return Volt.gone(p)):
		draw_rect(Rect2(Sim.LEFT - 200.0, -500, 1900, 1200), Color(0, 0, 0.08, 0.45))
	Sakura.warning(self)
	for i in 2:
		Props.trail(self, anims[i].trail, Registry.look_for(sim.fighters[i].kit_id).trail_color(TINTS[i]))
	for c in sim.clones:
		if shades.has(c.owner):
			Props.trail(self, shades[c.owner].trail, SHADOW)
	for g in ghosts:
		Figure.draw_ghost(self, g)
	for g in logs:
		var d := Vector2.from_angle(g.turn) * 17.0
		var fade: float = minf(1.0, g.life / 12.0)
		draw_line(g.at - d, g.at + d, Color(Color("6b4423"), fade), 13.0)
		draw_circle(g.at + d, 6.0, Color(Color("c79a63"), fade))
	for q in streaks:
		# Thin where the Ninja left, wide where it landed.
		var k: float = q.life / 16.0
		var c := Color(TINTS[q.i], 0.6 * k)
		var up := Vector2(0, 30.0 * k)
		draw_primitive(PackedVector2Array([q.from, q.to - up, q.to + up]), PackedColorArray([Color(c, 0.0), c, c]), PackedVector2Array())
	for c in sim.clones:
		Figure.shade(self, c)
	Lightning.cages(self, false)
	for i in 2:
		Figure.fighter(self, i)
	for q in puffs:
		var k: float = q.life / 26.0
		draw_circle(q.at, q.r * (1.7 - k), Color(0.8, 0.78, 0.9, 0.5 * k))
	for m in impacts:
		Props.draw_impact(self, m)
	World.world_fx(self)
	for q in sparks:
		var c := Color(0.6, 0.95, 1.0, q.life / 14.0) if q.get("cool", false) else Color(1.0, 0.85, 0.3, q.life / 18.0)
		draw_line(q.at, q.at - q.v * 2.5, c, 3)
	for r in rings:
		var k: float = 1.0 - r.life / 14.0
		draw_arc(r.at, 12.0 + k * 40.0, 0.0, TAU, 32, Color(0.7, 1.0, 1.0, 1.0 - k), 3.0)
	_draw_prompts()
	for c in callouts:
		var rise: float = (40 - c.life) * 0.6
		_text(c.text, c.at.x - 150.0, c.at.y - rise, 26, Color(c.color, minf(1.0, c.life / 15.0)), 300)
	draw_set_transform(Vector2.ZERO)
	if Clash.in_cutscene(sim):
		Cinematics.close_ups(self)
	elif not sim.cine.is_empty():
		if sim.cine.get("kind", "") == "flash":
			Cinematics.flash_cut(self)
		elif sim.cine.get("kind", "") == "kunai":
			Cinematics.kunai_cut(self)
		elif sim.cine.get("kind", "") == "eclipse":
			EclipseCut.draw(self)
		elif sim.cine.get("kind", "") == "rain":
			Sakura.cut(self)
		else:
			Cinematics.volcano_cut(self)
	else:
		_draw_hud()
	if flash > 0.01:
		draw_rect(Rect2(0, 0, 900, 520), Color(1, 1, 1, flash))
	_draw_over()

## What the game lays over the match. A demonstration has none of it.
func _draw_prompts() -> void:
	pass

func _draw_hud() -> void:
	pass

func _draw_over() -> void:
	pass
