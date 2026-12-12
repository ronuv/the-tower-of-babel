extends RefCounted
# Small one-off visual effects (death puffs, splatters, particle bursts).
# Use it from any script with:
#     const Effects = preload("res://effects/effects.gd")
#     Effects.shadow_puff(get_parent(), global_position)

const PUFF_FRAMES := [
	preload("res://art/fx/shadow_puff1.png"), preload("res://art/fx/shadow_puff2.png"),
	preload("res://art/fx/shadow_puff3.png"), preload("res://art/fx/shadow_puff4.png"),
	preload("res://art/fx/shadow_puff5.png"), preload("res://art/fx/shadow_puff6.png"),
	preload("res://art/fx/shadow_puff7.png"), preload("res://art/fx/shadow_puff8.png"),
]
const GROUND_SHADOW := preload("res://art/ground_shadow.png")
const BLOOD_DROP := preload("res://art/fx/blood_drop.png")
const BLOOD_SPOTS := [
	preload("res://art/fx/blood_spot1.png"), preload("res://art/fx/blood_spot2.png"),
	preload("res://art/fx/blood_spot3.png"),
]
const SPLATS := [preload("res://art/fx/boss_splat1.png"), preload("res://art/fx/boss_splat2.png")]
const GOO_DROPS := [
	preload("res://art/fx/goo_drop1.png"), preload("res://art/fx/goo_drop2.png"),
	preload("res://art/fx/goo_drop3.png"),
]

static var _puff_frames: SpriteFrames


# A shadow dissolving into a small black cloud.
static func shadow_puff(parent: Node, pos: Vector2):
	if _puff_frames == null:
		_puff_frames = SpriteFrames.new()
		_puff_frames.set_animation_loop("default", false)
		_puff_frames.set_animation_speed("default", 12)
		for tex in PUFF_FRAMES:
			_puff_frames.add_frame("default", tex)

	var puff = AnimatedSprite2D.new()
	puff.sprite_frames = _puff_frames
	puff.position = pos + Vector2(0, -30)   # at body height, not at the feet
	# every cloud is a little different: size, direction and how fast it fades
	puff.scale = Vector2(1.6, 1.6) * randf_range(0.85, 1.2)
	puff.flip_h = randf() < 0.5
	puff.speed_scale = randf_range(0.55, 1.4)
	puff.animation_finished.connect(puff.queue_free)
	parent.add_child(puff)
	puff.play()
	var life = PUFF_FRAMES.size() / (12.0 * puff.speed_scale)

	# the cloud drifts up and to one side while it spreads out
	var drift = puff.create_tween().set_parallel()
	drift.tween_property(puff, "position", puff.position + Vector2(randf_range(-14, 14), -16), life) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	drift.tween_property(puff, "scale", puff.scale * 1.2, life)
	drift.tween_property(puff, "rotation", randf_range(-0.25, 0.25), life)

	# its shadow stays on the floor and fades out with it
	var shadow = Sprite2D.new()
	shadow.texture = GROUND_SHADOW
	shadow.position = pos
	shadow.z_index = -1
	shadow.scale = Vector2(0.6, 0.6)
	parent.add_child(shadow)
	var fade = shadow.create_tween().set_parallel()
	fade.tween_property(shadow, "scale", Vector2(0.9, 0.5), life)
	fade.tween_property(shadow, "modulate:a", 0.0, life).set_ease(Tween.EASE_IN)
	fade.chain().tween_callback(shadow.queue_free)

	burst(parent, pos + Vector2(0, -30), Color(0.02, 0.015, 0.03), 14, 70.0)


# The boss bursting: a red splatter stays on the floor, goo flies out.
static func boss_splat(parent: Node, pos: Vector2):
	var splat = Sprite2D.new()
	splat.texture = SPLATS.pick_random()
	splat.position = pos
	splat.z_index = -3              # on the floor, under everyone
	splat.flip_h = randf() < 0.5
	splat.add_to_group("decals")    # cleared when a new run starts
	parent.add_child(splat)

	splat.scale = Vector2(0.3, 0.3)
	splat.create_tween().tween_property(splat, "scale", Vector2(1.8, 1.8), 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	burst(parent, pos + Vector2(0, -30), Color(0.6, 0.0, 0.19), 40, 220.0, 300.0)
	burst(parent, pos + Vector2(0, -30), Color(0.93, 0.11, 0.14), 20, 160.0, 300.0)


# A little goo drop left behind by the boss; fades away after a few seconds.
static func goo_drop(parent: Node, pos: Vector2):
	var drop = Sprite2D.new()
	drop.texture = GOO_DROPS.pick_random()
	drop.position = pos + Vector2(randf_range(-12, 12), randf_range(-3, 3))
	drop.z_index = -3
	drop.scale = Vector2(2, 2)
	drop.add_to_group("decals")
	parent.add_child(drop)

	var tween = drop.create_tween()
	tween.tween_interval(2.5)
	tween.tween_property(drop, "modulate:a", 0.0, 1.5)
	tween.tween_callback(drop.queue_free)


# Shem bleeding: a few drops fall from his body and stain the floor
# where he stands, then dry up after a few seconds.
static func blood_drops(parent: Node, feet: Vector2):
	burst(parent, feet + Vector2(0, -32), Color(0.6, 0.0, 0.12), 8, 90.0, 300.0)
	for i in randi_range(4, 6):
		var drop = Sprite2D.new()
		drop.texture = BLOOD_DROP
		drop.scale = Vector2(2, 2)
		var start = feet + Vector2(randf_range(-6, 6), randf_range(-38, -26))
		var land = feet + Vector2(randf_range(-22, 22), randf_range(-5, 6))
		drop.position = start
		parent.add_child(drop)

		# arc: up a little, then down with gravity
		var t = randf_range(0.3, 0.45)
		var peak = randf_range(8, 18)
		var tween = drop.create_tween()
		tween.tween_method(func(k: float):
			if is_instance_valid(drop):
				drop.position = start.lerp(land, k) + Vector2(0, -peak * 4.0 * k * (1.0 - k)),
			0.0, 1.0, t)
		tween.tween_callback(func():
			# splash: becomes a small stain on the floor
			drop.texture = BLOOD_SPOTS.pick_random()
			drop.z_index = -3
			drop.flip_h = randf() < 0.5
			drop.add_to_group("decals")
			drop.scale = Vector2(1.2, 1.2))
		tween.tween_property(drop, "scale", Vector2(2, 2), 0.1)
		tween.tween_interval(3.0)
		tween.tween_property(drop, "modulate:a", 0.0, 1.5)
		tween.tween_callback(drop.queue_free)


# One-shot burst of square pixels flying outwards.
static func burst(parent: Node, pos: Vector2, color: Color, amount := 12, speed := 100.0, gravity := 0.0):
	var p = CPUParticles2D.new()
	p.position = pos
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = 0.6
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, gravity)
	p.damping_min = speed * 0.5
	p.damping_max = speed
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	p.color = color
	var fade = Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = fade
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
