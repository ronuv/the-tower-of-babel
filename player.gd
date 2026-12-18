extends Area2D

const Effects = preload("res://effects/effects.gd")
const Sfx = preload("res://sfx/sfx.gd")

signal hit
signal died
signal hp_changed(current_hp)
signal death_animation_finished

@export var speed = 400 # How fast the player will move (pixels/sec).
@export var bullet_scene: PackedScene
var screen_size # Size of the game window.

var max_hp = 3
var hp = max_hp
var can_take_damage = true
var is_dead = false
var can_shoot = true

# Shem's frames are 60x60 pixel art rendered from the 3D model. They are
# drawn at exactly 1x with nearest filtering so every pixel stays crisp.
const SPRITE_SCALE = Vector2(1, 1)
# his ground shadow, sized to match him
const SHADOW_SCALE = Vector2(0.6, 0.6)

# Looser pebble path: each throw wanders a little off the aimed line,
# flies a little shorter or longer, and carries some of Shem's own
# walking speed, so throwing while walking curves the way you'd expect.
@export var throw_spread_degrees := 6.0   # how far off the line a pebble may go, each way
@export var throw_range_variation := 0.12 # 0.12 = up to 12% shorter or longer
@export var throw_carry := 0.35           # how much of Shem's walking speed the pebble keeps

var throwing = false   # true while the throw animation plays
var moving = false     # true while a move key is held
var move_velocity = Vector2.ZERO

# Called when the node enters the scene tree for the first time.
func _ready():
	screen_size = get_viewport_rect().size
	add_to_group("player")
	
	# Set default idle/start animation
	$AnimatedSprite2D.play("idle")
	$AnimatedSprite2D.frame_changed.connect(_on_walk_frame_changed)

# a footstep each time a foot comes down in the walk cycle
func _on_walk_frame_changed():
	var sprite = $AnimatedSprite2D
	if is_dead or not sprite.animation in ["walk", "up", "side",
			"throw_down_walk", "throw_up_walk", "throw_side_walk"]:
		return
	if sprite.frame % 2 == 0:
		Sfx.play_random(self, ["step1", "step2", "step3"], "step", 60, 0.08)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta):
	if get_tree().paused:
		return

	var velocity = Vector2.ZERO # The player's movement vector.
	if Input.is_action_pressed("move_right"):
		velocity.x += 1
	if Input.is_action_pressed("move_left"):
		velocity.x -= 1
	if Input.is_action_pressed("move_down"):
		velocity.y += 1
	if Input.is_action_pressed("move_up"):
		velocity.y -= 1

	if velocity.length() > 0:
		velocity = velocity.normalized() * speed
		$Dust.emitting = true
	else:
		if not throwing:
			$AnimatedSprite2D.play("idle")
		$Dust.emitting = false
	
	moving = velocity.length() > 0
	move_velocity = velocity
	position += velocity * delta
	# position is Shem's feet: keep them below the back wall and inside the screen
	position = position.clamp(Vector2(20, 84), Vector2(screen_size.x - 20, screen_size.y - 6))
	
	if throwing:
		match_throw_to_movement()   # legs keep walking while he throws
	else:
		play_move_animation(velocity)
	
	var shoot_dir = get_shoot_direction()
	
	if shoot_dir != Vector2.ZERO:
		shoot(shoot_dir)

# walking animation for the way he moves (does nothing while standing still)
func play_move_animation(velocity):
	if velocity.x != 0:
		$AnimatedSprite2D.play("side")
		# the side frames face left, so flip them when walking right
		$AnimatedSprite2D.flip_h = velocity.x > 0
	elif velocity.y < 0:
		$AnimatedSprite2D.flip_h = false
		$AnimatedSprite2D.play("up")      # walking away from the camera: his back
	elif velocity.y > 0:
		$AnimatedSprite2D.flip_h = false
		$AnimatedSprite2D.play("walk")    # walking towards the camera: his front

# Every throw has two versions: standing still, and with his legs walking
# ("throw_side_walk" etc). If he starts or stops moving halfway through a
# throw, swap to the other version without restarting the throw.
func match_throw_to_movement():
	var sprite = $AnimatedSprite2D
	var current = String(sprite.animation)
	var standing = current.trim_suffix("_walk")
	var wanted = standing + "_walk" if moving else standing
	if wanted != current:
		var frame = sprite.frame
		var progress = sprite.frame_progress
		sprite.play(wanted)
		sprite.set_frame_and_progress(frame, progress)

# signal: an enemy just touched us
func _on_body_entered(body):
	if body.is_in_group("enemies"):
		hit.emit()

# Keeps hurting the player while an enemy stays on top of them.
# body_entered alone only fires on the first touch, so once the
# 0.5s invincibility ended an enemy standing on you did nothing.
func _physics_process(_delta):
	if is_dead or not can_take_damage:
		return

	for body in get_overlapping_bodies():
		if body.is_in_group("enemies"):
			hit.emit()
			return

func start(pos):
	position = pos
	show()
	$CollisionShape2D.disabled = false
	hp = max_hp
	can_take_damage = true
	is_dead = false
	throwing = false

	# Reset animation properly
	$AnimatedSprite2D.modulate = Color.WHITE
	$AnimatedSprite2D.scale = SPRITE_SCALE
	$GroundShadow.scale = SHADOW_SCALE
	$AnimatedSprite2D.play("idle")

func take_damage(amount: int = 1):
	if not can_take_damage:
		return

	can_take_damage = false

	hp = max(hp - amount, 0)
	hp_changed.emit(hp)

	# feedback: red flash + screen shake
	get_tree().call_group("game", "shake", 10)
	var sprite = $AnimatedSprite2D
	sprite.modulate = Color(1, 0.3, 0.3)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, 0.3)
	Effects.blood_drops(get_parent(), global_position)
	if hp > 0:
		Sfx.play(self, "player_hurt", 0.05)
	Sfx.play(self, "heart_lost", 0.03)

	if hp == 0:
		die()
	else:
		$DamageCooldownTimer.start()

func die():
	is_dead = true
	throwing = false
	died.emit()  # still notify Main something happened

	# Stop movement input and contact damage
	set_process(false)
	set_physics_process(false)

	$Dust.emitting = false

	# Death animation: hit, stagger, drop to the knees, fall flat.
	# _on_death_frame_changed adds the dust when he hits the ground.
	$AnimatedSprite2D.flip_h = false
	if not $AnimatedSprite2D.frame_changed.is_connected(_on_death_frame_changed):
		$AnimatedSprite2D.frame_changed.connect(_on_death_frame_changed)
	$AnimatedSprite2D.play("death")
	Sfx.play(self, "player_die", 0.0)
	get_tree().call_group("game", "shake", 20)
	Effects.burst(get_parent(), global_position + Vector2(0, -24), Color(0.85, 0.85, 0.85), 24, 180.0, 200.0)
	Effects.burst(get_parent(), global_position + Vector2(0, -24), Color(0.6, 0.35, 0.24), 12, 120.0, 200.0)


func _on_death_frame_changed():
	var sprite = $AnimatedSprite2D
	if sprite.animation != "death":
		return
	if sprite.frame == 2:      # knees hit the ground
		get_tree().call_group("game", "shake", 6)
	elif sprite.frame == 3:    # falls flat
		get_tree().call_group("game", "shake", 12)
		Effects.burst(get_parent(), global_position, Color(0.85, 0.82, 0.78), 16, 120.0)
		$GroundShadow.scale = SHADOW_SCALE * Vector2(1.7, 1.2)
		# slowly fade while lying there
		var tween = create_tween()
		tween.tween_interval(0.6)
		tween.tween_property(sprite, "modulate", Color(1, 1, 1, 0.5), 1.0)


# Victory: a few happy hops, turning around in the air, with gold sparkles.
func celebrate():
	var sprite = $AnimatedSprite2D
	var shadow = $GroundShadow
	var ground_y = sprite.position.y
	sprite.play("idle")
	$Dust.emitting = false
	Sfx.play(self, "victory", 0.0)

	var tween = create_tween()
	for i in 3:
		tween.tween_callback(func():
			sprite.flip_h = not sprite.flip_h
			Effects.burst(get_parent(), global_position + Vector2(0, -36), Color(1.0, 0.82, 0.25), 14, 160.0, 120.0))
		# jump up (shadow shrinks), come down (shadow grows), squash on landing
		tween.tween_property(sprite, "position:y", ground_y - 30, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(shadow, "scale", SHADOW_SCALE * 0.6, 0.22)
		tween.tween_property(sprite, "position:y", ground_y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(shadow, "scale", SHADOW_SCALE, 0.18)
		tween.tween_property(sprite, "scale", SPRITE_SCALE * Vector2(1.2, 0.8), 0.05)
		tween.tween_property(sprite, "scale", SPRITE_SCALE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# signal
func _on_hit():
	take_damage(1)

func _on_damage_cooldown_timer_timeout():
	can_take_damage = true

func _on_animated_sprite_2d_animation_finished():
	if String($AnimatedSprite2D.animation).begins_with("throw"):
		throwing = false
		if moving and not is_dead:
			# carry on walking, starting on the step after the throw's last one
			play_move_animation(move_velocity)
			$AnimatedSprite2D.frame = 2
	if is_dead:
		death_animation_finished.emit()

func shoot(direction):
	if not can_shoot:
		return

	can_shoot = false
	$ShootCooldownTimer.start()

	var bullet = bullet_scene.instantiate()
	bullet.global_position = global_position   # on the ground under Shem
	bullet.height = 24                         # thrown from hand height
	var spread = deg_to_rad(throw_spread_degrees)
	bullet.direction = direction.rotated(randf_range(-spread, spread))
	bullet.carry_velocity = move_velocity * throw_carry
	bullet.max_distance *= randf_range(1.0 - throw_range_variation, 1.0 + throw_range_variation)

	get_parent().add_child(bullet)
	play_throw(direction)

# Wind up, arm back with the rock, and fling it, facing the way he throws.
func play_throw(direction):
	var sprite = $AnimatedSprite2D
	throwing = true
	if abs(direction.x) > abs(direction.y):
		sprite.flip_h = direction.x > 0   # side frames face left
		sprite.play("throw_side")
	elif direction.y < 0:
		sprite.flip_h = false
		sprite.play("throw_up")
	else:
		sprite.flip_h = false
		sprite.play("throw_down")
	sprite.frame = 0   # restart even if he was already throwing
	match_throw_to_movement()   # walking version if he is moving

func get_shoot_direction():
	var dir = Vector2.ZERO

	if Input.is_action_pressed("shoot_right"):
		dir.x += 1
	if Input.is_action_pressed("shoot_left"):
		dir.x -= 1
	if Input.is_action_pressed("shoot_down"):
		dir.y += 1
	if Input.is_action_pressed("shoot_up"):
		dir.y -= 1

	return dir.normalized()

func _on_shoot_cooldown_timer_timeout():
	can_shoot = true
