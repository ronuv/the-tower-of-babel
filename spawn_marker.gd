extends Node2D

@export var mob_scene: PackedScene
@export var delay := 1.0
var mob_hp := 0   # if set, the spawned enemy gets this much HP (shadows get tougher each wave)
var id
var screen_size # Size of the game window.


func _ready():
		# Animation
	var target_types = Array($AnimatedSprite2D.sprite_frames.get_animation_names())
	$AnimatedSprite2D.animation = target_types[randi() % target_types.size()]
	$AnimatedSprite2D.play()

	screen_size = get_viewport_rect().size

	# lets Main know something is still about to spawn
	add_to_group("spawn_markers")

# signal
func _on_animated_sprite_2d_animation_finished():
	var mob = mob_scene.instantiate()
	mob.player = get_tree().get_first_node_in_group("player")
	mob.global_position = global_position
	if mob_hp > 0:
		mob.hp = mob_hp

	get_parent().add_child(mob)

	queue_free()
