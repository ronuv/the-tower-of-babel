extends Area2D

@export var speed := 400
@export var max_distance := 200  # adjust this (lower = shorter range)

var start_position: Vector2
var direction := Vector2.ZERO
var is_breaking := false

func _ready():
	start_position = global_position
	add_to_group("bullets")
	$AnimatedSprite2D.play("fly")

func _physics_process(delta):
	if is_breaking:
		return  # completely stop movement

	position += direction * speed * delta

	if global_position.distance_to(start_position) > max_distance:
		break_bullet()

func _on_body_entered(body):
	if body.is_in_group("enemies"):
		body.take_damage(1)
		break_bullet()

func break_bullet():
	if is_breaking:
		return

	is_breaking = true
	global_position += direction * 5

	# use deferred
	$CollisionShape2D.set_deferred("disabled", true)

	# also stop detecting collisions entirely
	set_deferred("monitoring", false)

	$AnimatedSprite2D.play("break")

func _on_animated_sprite_2d_animation_finished():
	if is_breaking:
		queue_free()
