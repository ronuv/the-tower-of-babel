extends Area2D
const Sfx = preload("res://sfx/sfx.gd")

# The node sits on the ground (where the pebble's shadow is).
# `height` is how high above the ground the pebble flies; the sprite and
# hitbox are drawn that far up. Gravity pulls it down until it lands.

@export var speed := 400
@export var max_distance := 200  # roughly how far a throw goes before landing
@export var fall_gravity := 600.0

var direction := Vector2.ZERO
var carry_velocity := Vector2.ZERO   # some of Shem's walking speed, set when thrown
var height := 28.0
var vertical_speed := 0.0
var is_breaking := false

@onready var sprite = $AnimatedSprite2D
@onready var hitbox = $CollisionShape2D


func _ready():
	add_to_group("bullets")
	sprite.play("fly")

	# pick the upward speed so the pebble lands after about max_distance
	var flight_time = max_distance / float(speed)
	vertical_speed = (fall_gravity * flight_time * flight_time / 2.0 - height) / flight_time

	update_height()


func _physics_process(delta):
	if is_breaking:
		return  # completely stop movement

	position += (direction * speed + carry_velocity) * delta

	vertical_speed -= fall_gravity * delta
	height += vertical_speed * delta

	if height <= 0:
		height = 0
		update_height()
		break_bullet()
		return

	update_height()


func update_height():
	sprite.position.y = -height
	hitbox.position.y = -height


func _on_body_entered(body):
	if body.is_in_group("enemies"):
		body.take_damage(1)
		break_bullet()


func break_bullet():
	if is_breaking:
		return

	is_breaking = true
	Sfx.play(self, "pebble_break", 0.15)

	# use deferred
	hitbox.set_deferred("disabled", true)

	# also stop detecting collisions entirely
	set_deferred("monitoring", false)

	sprite.play("break")


func _on_animated_sprite_2d_animation_finished():
	if is_breaking:
		queue_free()
