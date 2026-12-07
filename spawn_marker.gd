extends Node2D

@export var mob_scene: PackedScene
@export var delay := 1.0
var id
var screen_size # Size of the game window.


func _ready():
		# Animation
	var target_types = Array($AnimatedSprite2D.sprite_frames.get_animation_names())
	$AnimatedSprite2D.animation = target_types[randi() % target_types.size()]
	$AnimatedSprite2D.play()

	screen_size = get_viewport_rect().size

	id = randi()
	print("Marker", id, "at", global_position)

# signal
func _on_animated_sprite_2d_animation_finished():
	var mob = mob_scene.instantiate()
	mob.player = get_tree().get_first_node_in_group("player")
	mob.global_position = global_position

	mob.player = get_tree().current_scene.get_node("Player")

	get_tree().current_scene.add_child(mob)

	queue_free()
