extends Control
# The title screen: the camera rises from the foot of the tower up into
# the sky, where the top disappears in the haze and clouds. Then the
# name fades in. Any key (or a click) goes on to the tower room.
#
# The art is drawn small and shown 3x as big. It is made by
# tools/gen_title.py, so it can be redrawn or replaced by hand.

const Sfx = preload("res://sfx/sfx.gd")
const TOWER_ROOM := "res://ui/tower_room.tscn"
const MUSIC := preload("res://music/shinar.ogg")
const CLOUDS := [
	preload("res://art/title/cloud1.png"), preload("res://art/title/cloud2.png"),
	preload("res://art/title/cloud3.png"), preload("res://art/title/cloud4.png"),
	preload("res://art/title/cloud5.png"),
]
const BIRD_FRAMES := [preload("res://art/title/bird1.png"), preload("res://art/title/bird2.png")]

const PIXEL := 3.0             # how much bigger the art is shown
const SCENE_HEIGHT := 648.0    # height of sky.png and tower.png
const VIEW_HEIGHT := 216.0     # how much of it fits on the screen
const RISE_TIME := 9.0         # seconds the camera takes to rise up the tower
const SUN_ON_SCREEN := Vector2(342, 30)

@onready var world = $World
var rise: Tween
var ready_for_key := false
var leaving := false
var bird_timer := 1.5
var time := 0.0


func _ready():
	UI.play_music(MUSIC)
	spawn_clouds()

	# start looking at the foot of the tower...
	world.position.y = -(SCENE_HEIGHT - VIEW_HEIGHT) * PIXEL
	# ...and rise up it
	rise = create_tween()
	rise.tween_interval(0.8)
	rise.tween_property(world, "position:y", 0.0, RISE_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	rise.tween_callback(show_title)


func _process(delta):
	time += delta
	move_clouds(delta)
	update_sun()
	update_birds(delta)
	if ready_for_key:
		# "Press any key" breathes slowly
		%PressAnyKey.modulate.a = 0.55 + 0.45 * sin(time * 2.6)


func _input(event):
	# while the "Leave the tower?" box is open, its buttons get the keys
	if leaving or UI.is_open():
		return
	# Esc asks whether to quit the game
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		UI.confirm_quit()
		return
	var pressed = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if ready_for_key:
		leaving = true
		Sfx.play(self, "ui_click", 0.02)
		UI.change_scene(TOWER_ROOM, 0.6)
	else:
		skip_rise()


# A key during the rise jumps ahead to the top.
func skip_rise():
	if rise:
		rise.kill()
	rise = create_tween()
	rise.tween_property(world, "position:y", 0.0, 0.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	rise.tween_callback(show_title)


func show_title():
	if ready_for_key:
		return
	var tween = create_tween()
	tween.tween_property(%Title, "modulate:a", 1.0, 1.2)
	tween.tween_callback(func(): ready_for_key = true)


# ---------------- clouds ----------------

# Clouds sit at every height of the scene; more of them near the top, and
# a thick bank right where the tower vanishes. Some drift behind the tower
# and some in front of it. Far (higher) clouds drift slower.
func spawn_clouds():
	var rng = RandomNumberGenerator.new()
	rng.seed = 11
	for i in 26:
		var cloud = Sprite2D.new()
		cloud.texture = CLOUDS[rng.randi() % CLOUDS.size()]
		var y = pow(rng.randf(), 1.6) * 560.0
		cloud.position = Vector2(rng.randf_range(-60, 440), y)
		cloud.flip_h = rng.randf() < 0.5
		cloud.set_meta("speed", rng.randf_range(2.0, 6.0) * (0.5 + y / 560.0))
		var in_front = rng.randf() < 0.45 or y < 90
		(world.get_node("CloudsInFront") if in_front else world.get_node("CloudsBehind")).add_child(cloud)
	# the bank that hides the top of the tower
	for x in [150, 192, 236]:
		var cloud = Sprite2D.new()
		cloud.texture = CLOUDS[3]
		cloud.position = Vector2(x + rng.randf_range(-12, 12), rng.randf_range(14, 40))
		cloud.set_meta("speed", rng.randf_range(1.0, 2.0))
		world.get_node("CloudsInFront").add_child(cloud)


func move_clouds(delta):
	for layer in [world.get_node("CloudsBehind"), world.get_node("CloudsInFront")]:
		for cloud in layer.get_children():
			cloud.position.x += cloud.get_meta("speed") * delta
			var half = cloud.texture.get_width() / 2.0
			if cloud.position.x - half > 384:
				cloud.position.x = -half


# The sun stays in the corner of the screen, moving only a little.
func update_sun():
	var camera_top = -world.position.y / PIXEL
	$World/Sun.position = Vector2(SUN_ON_SCREEN.x, camera_top + SUN_ON_SCREEN.y + camera_top * 0.04)
	$World/Sun.scale = Vector2.ONE * (1.0 + 0.03 * sin(time * 1.3))


# ---------------- birds ----------------

# Now and then a small flock flies past, flapping.
func update_birds(delta):
	bird_timer -= delta
	if bird_timer <= 0:
		bird_timer = randf_range(4.0, 8.0)
		spawn_flock()
	for bird in $Birds.get_children():
		bird.position += bird.get_meta("velocity") * delta
		bird.texture = BIRD_FRAMES[int(time * 6.0 + bird.get_meta("phase")) % 2]
		if bird.position.x > size.x + 40 or bird.position.x < -40:
			bird.queue_free()


func spawn_flock():
	var going_right = randf() < 0.5
	var start = Vector2(-30 if going_right else size.x + 30, randf_range(120, 380))
	var velocity = Vector2(randf_range(70, 110) * (1 if going_right else -1), randf_range(-10, 10))
	for i in randi_range(2, 5):
		var bird = Sprite2D.new()
		bird.texture = BIRD_FRAMES[0]
		bird.scale = Vector2(PIXEL, PIXEL)
		bird.position = start + Vector2(-i * 22 * sign(velocity.x), (i % 2) * 14 + i * 4)
		bird.set_meta("velocity", velocity)
		bird.set_meta("phase", randf() * 2.0)
		$Birds.add_child(bird)
