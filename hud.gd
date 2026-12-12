extends CanvasLayer

# Notifies `Main` node that the button has been pressed
signal start_game

@export var full_heart: Texture2D
@export var empty_heart: Texture2D

const HEART_GLOW = preload("res://art/fx/heart_glow.png")

var current_hp := 3
var beat_time := 0.0

# Called when the node enters the scene tree for the first time.
func _ready():
	$ScorePanel.hide()
	$VictoryPanel.hide()

	# give every heart a soft glow behind it and scale it from its centre
	for heart in $Hearts.get_children():
		heart.pivot_offset = heart.texture.get_size() / 2
		var glow = TextureRect.new()
		glow.name = "Glow"
		glow.texture = HEART_GLOW
		glow.show_behind_parent = true
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glow.scale = Vector2(1.5, 1.5)
		glow.pivot_offset = heart.texture.get_size() / 2
		heart.add_child(glow)

# Heartbeat: a quick double "lub-dub" pulse. The lower your HP,
# the faster the hearts beat.
func _process(delta):
	var beats_per_second = [0.0, 2.2, 1.4, 1.0][clamp(current_hp, 0, 3)]
	beat_time = fmod(beat_time + delta * beats_per_second, 1.0)

	var pulse = 0.0
	if beat_time < 0.12:
		pulse = sin(beat_time / 0.12 * PI)
	elif beat_time > 0.2 and beat_time < 0.32:
		pulse = sin((beat_time - 0.2) / 0.12 * PI) * 0.6

	var hearts = $Hearts.get_children()
	for i in hearts.size():
		var heart = hearts[i]
		var glow = heart.get_node("Glow")
		if i < current_hp:
			heart.scale = Vector2.ONE * (1.0 + 0.12 * pulse)
			glow.modulate.a = 0.45 + 0.55 * pulse
		else:
			heart.scale = Vector2.ONE
			glow.modulate.a = 0.0

func update_hp(hp, _max_hp):
	var hearts = $Hearts.get_children()

	for i in range(hearts.size()):
		# the heart that was just lost pops and shakes
		if i < current_hp and i >= hp:
			pop_heart(hearts[i])

		if i < hp:
			hearts[i].texture = full_heart
		else:
			hearts[i].texture = empty_heart

	current_hp = hp

func pop_heart(heart):
	var start = heart.position
	var tween = create_tween()
	heart.modulate = Color(3, 3, 3)
	tween.tween_property(heart, "modulate", Color.WHITE, 0.3)
	for i in 4:
		tween.parallel().tween_property(heart, "position", start + Vector2(randf_range(-8, 8), randf_range(-8, 8)), 0.04)
		tween.tween_property(heart, "position", start, 0.04)

func show_message(text):
	$Message.text = text
	$Message.show()
	$MessageTimer.start()

func show_game_over():
	show_message("Game Over")
	await $MessageTimer.timeout

	$StartButton.show()

func show_win():
	show_message("You Win!")
	await $MessageTimer.timeout

func update_score(score):
	$ScoreLabel.text = str(score)

func update_combo(combo):
	$ComboLabel.text = "x" + str(combo)

func _on_start_button_pressed():
	$StartButton.hide()
	start_game.emit()

func _on_message_timer_timeout():
	$Message.hide()

func show_score_panel(
	score,
	high_score,
	time_survived,
	kills,
	bosses,
	highest_combo
):
	$ScorePanel.show()
	drop_in_panel($ScorePanel)

	$ScorePanel/MarginContainer/VBoxContainer/GameOverLabel.text = "GAME OVER"

	$ScorePanel/MarginContainer/VBoxContainer/FinalScoreLabel.text = "Score: " + str(score)

	$ScorePanel/MarginContainer/VBoxContainer/HighScoreLabel.text = "High Score: " + str(high_score)

	$ScorePanel/MarginContainer/VBoxContainer/TimeLabel.text = "Time Survived: " + format_time(time_survived)

	$ScorePanel/MarginContainer/VBoxContainer/KillsLabel.text = "Enemies Killed: " + str(kills)

	$ScorePanel/MarginContainer/VBoxContainer/BossKillsLabel.text = "Bosses Defeated: " + str(bosses)

	$ScorePanel/MarginContainer/VBoxContainer/ComboLabel.text = "Highest Combo: x" + str(highest_combo)

func hide_score_panel():
	$ScorePanel.hide()

# The wave sign hangs on two chains. It drops in from the top, jangles,
# and is pulled back up after a moment (same timing as the old label).
# On the wave before the last, the right chain snaps and the sign tips over.
# On the final wave it comes down hanging crooked, the left chain snaps too,
# and the sign falls off the bottom of the screen.
const SIGN_HIDDEN_Y := -240.0
const CHAIN_LINKS := 84        # length of a whole chain, in chain.png pixels
const CHAIN_LEFT_AFTER_SNAP := 50
const SIGN_TILT := 0.42        # how crooked the sign hangs from one chain
const CHAIN_TEXTURE := preload("res://art/chain.png")
var sign_swing: Tween

func show_wave(wave: int, is_final := false, one_chain_snaps := false):
	var wave_sign = $WaveSign
	var tilt = $WaveSign/Tilt
	tilt.get_node("WaveLabel").text = "FINAL WAVE" if is_final else "Wave " + str(wave)

	# put everything back the way it was before the last snap
	wave_sign.position.y = SIGN_HIDDEN_Y
	wave_sign.rotation = 0.0
	tilt.rotation = 0.0
	tilt.position = Vector2(-91, 104)
	tilt.show()
	$WaveSign/ChainLeft.region_rect.size.y = CHAIN_LINKS
	$WaveSign/ChainRight.region_rect.size.y = CHAIN_LINKS
	if is_final:   # it already lost the right chain on the wave before
		$WaveSign/ChainRight.region_rect.size.y = CHAIN_LEFT_AFTER_SNAP
		tilt.rotation = SIGN_TILT
	wave_sign.show()

	var hang_time = 0.8
	if one_chain_snaps:
		hang_time = 2.0
	elif is_final:
		hang_time = 0.7

	# jangle: a swing that dies down while it hangs there
	if sign_swing:
		sign_swing.kill()
	var side = 1.0 if randf() < 0.5 else -1.0
	var total = 1.0 + hang_time
	sign_swing = create_tween()
	sign_swing.tween_method(func(t: float):
		var r = side * 0.09 * sin(t * 17.0) * exp(-2.6 * t)
		if t > total - 0.5 and not is_final:   # a little rattle when it gets yanked up
			var u = t - (total - 0.5)
			r -= side * 0.06 * sin(u * 22.0) * exp(-4.0 * u)
		wave_sign.rotation = r, 0.0, total, total)

	var tween = create_tween()
	# slide down, overshoot a little on the chains
	tween.tween_property(wave_sign, "position:y", 0.0, 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if one_chain_snaps:
		tween.tween_interval(0.3)
		tween.tween_callback(snap_right_chain)
		tween.tween_interval(hang_time - 0.3)
	elif is_final:
		tween.tween_interval(hang_time)
		tween.tween_callback(snap_left_chain)
		tween.tween_interval(1.1)        # watch it fall
	else:
		tween.tween_interval(hang_time)
	# dragged back up (on the final wave only the broken chain ends go up)
	tween.tween_property(wave_sign, "position:y", SIGN_HIDDEN_Y, 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)

	await tween.finished

	wave_sign.hide()

# Breaks a chain: it keeps a short broken end, the rest falls away with a
# few flying links and a screen shake. Returns where it broke.
func break_chain(chain: Sprite2D) -> Vector2:
	var wave_sign = $WaveSign
	chain.region_rect.size.y = CHAIN_LEFT_AFTER_SNAP
	var cut = chain.position + Vector2(0, CHAIN_LEFT_AFTER_SNAP * 2)

	var piece = Sprite2D.new()
	piece.texture = CHAIN_TEXTURE
	piece.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	piece.region_enabled = true
	piece.region_rect = Rect2(0, 0, 6, CHAIN_LINKS - CHAIN_LEFT_AFTER_SNAP)
	piece.centered = false
	piece.scale = Vector2(2, 2)
	piece.position = cut
	wave_sign.add_child(piece)
	var fall = piece.create_tween().set_parallel()
	fall.tween_property(piece, "position", cut + Vector2(randf_range(-30, 30), 760), 1.0) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(piece, "rotation", randf_range(0.6, 1.4) * (1 if randf() < 0.5 else -1), 1.0)
	fall.chain().tween_callback(piece.queue_free)

	var sparks = CPUParticles2D.new()
	sparks.position = cut
	sparks.emitting = false
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.amount = 10
	sparks.lifetime = 0.6
	sparks.direction = Vector2(0, -1)
	sparks.spread = 80.0
	sparks.initial_velocity_min = 60.0
	sparks.initial_velocity_max = 150.0
	sparks.gravity = Vector2(0, 500)
	sparks.scale_amount_min = 2.0
	sparks.scale_amount_max = 3.0
	sparks.color = Color(0.45, 0.45, 0.5)
	wave_sign.add_child(sparks)
	sparks.emitting = true
	sparks.finished.connect(sparks.queue_free)

	get_tree().call_group("game", "shake", 8)
	return cut

# Wave before the last: the right chain breaks and the sign swings down,
# hanging from the left ring.
func snap_right_chain():
	var tilt = $WaveSign/Tilt
	break_chain($WaveSign/ChainRight)
	var swing = tilt.create_tween()
	swing.tween_method(func(t: float):
		tilt.rotation = SIGN_TILT - SIGN_TILT * cos(t * 9.0) * exp(-2.2 * t),
		0.0, 1.7, 1.7)

# Final wave: the last chain breaks and the sign drops off the screen,
# tumbling as it falls.
func snap_left_chain():
	var tilt = $WaveSign/Tilt
	break_chain($WaveSign/ChainLeft)
	get_tree().call_group("game", "shake", 12)
	var fall = tilt.create_tween().set_parallel()
	fall.tween_property(tilt, "position:y", tilt.position.y + 780, 1.1) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(tilt, "position:x", tilt.position.x + randf_range(-40, 40), 1.1)
	fall.tween_property(tilt, "rotation", tilt.rotation + randf_range(0.5, 0.9), 1.1) \
		.set_ease(Tween.EASE_IN)

func update_wave_small(wave: int):
	$WaveLabelSmall.text = str(wave)
	$WaveLabelSmall.show()

func update_enemy_count(current: int, total: int):
	$EnemyCountLabel.text = str(current) + "/" + str(total)
	$EnemyCountLabel.show()

func show_victory(score, high_score, time_survived, kills, bosses, highest_combo):

	$VictoryPanel.show()
	drop_in_panel($VictoryPanel)

	# The labels live inside MarginContainer2/VBoxContainer since they were
	# centred (13/5). The old paths pointed at nothing, which caused the
	# runtime error on winning.
	var stats = $VictoryPanel/MarginContainer2/VBoxContainer

	stats.get_node("VictoryScoreLabel").text = "Score: " + str(score)
	stats.get_node("VictoryHighScoreLabel").text = "High Score: " + str(high_score)

	stats.get_node("TimeLabel").text = "Time Survived: " + format_time(time_survived)

	stats.get_node("KillsLabel").text = "Enemies Killed: " + str(kills)

	stats.get_node("BossKillsLabel").text = "Bosses Defeated: " + str(bosses)

	stats.get_node("ComboLabel").text = "Highest Combo: x" + str(highest_combo)

func show_final_wave():
	await show_wave(0, true)

func hide_victory():
	$VictoryPanel.hide()

func _on_play_again_button_pressed():
	$VictoryPanel.hide()
	$StartButton.show()

func format_time(time: float) -> String:
	var minutes = int(time) / 60
	var seconds = int(time) % 60

	return "%02d:%02d" % [minutes, seconds]


# Drops a panel in from above the screen, the same way enemies fall in,
# bounces when it lands and shakes the screen.
var panel_home := {}

func drop_in_panel(panel: Control):
	if not panel_home.has(panel):
		panel_home[panel] = panel.position   # remember where it belongs
	var home: Vector2 = panel_home[panel]

	panel.position = home - Vector2(0, 700)
	panel.modulate.a = 0.0

	var tween = create_tween()
	tween.tween_property(panel, "modulate:a", 1.0, 0.15)
	tween.parallel().tween_property(panel, "position", home, 0.9) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	# shake when it first hits the ground (about a third into the bounce)
	tween.parallel().tween_callback(func(): get_tree().call_group("game", "shake", 14)).set_delay(0.33)
