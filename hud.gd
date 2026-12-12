extends CanvasLayer

# Notifies `Main` node that the button has been pressed
signal start_game

@export var full_heart: Texture2D
@export var empty_heart: Texture2D

# Called when the node enters the scene tree for the first time.
func _ready():
	$ScorePanel.hide()
	$VictoryPanel.hide()

func update_hp(current_hp, _max_hp):
	var hearts = $Hearts.get_children()

	for i in range(hearts.size()):
		if i < current_hp:
			hearts[i].texture = full_heart
		else:
			hearts[i].texture = empty_heart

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

	$ScorePanel/MarginContainer/VBoxContainer/GameOverLabel.text = "GAME OVER"

	$ScorePanel/MarginContainer/VBoxContainer/FinalScoreLabel.text = "Score: " + str(score)

	$ScorePanel/MarginContainer/VBoxContainer/HighScoreLabel.text = "High Score: " + str(high_score)

	$ScorePanel/MarginContainer/VBoxContainer/TimeLabel.text = "Time Survived: " + format_time(time_survived)

	$ScorePanel/MarginContainer/VBoxContainer/KillsLabel.text = "Enemies Killed: " + str(kills)

	$ScorePanel/MarginContainer/VBoxContainer/BossKillsLabel.text = "Bosses Defeated: " + str(bosses)

	$ScorePanel/MarginContainer/VBoxContainer/ComboLabel.text = "Highest Combo: x" + str(highest_combo)

func hide_score_panel():
	$ScorePanel.hide()

func show_wave(wave: int, is_final := false):

	if is_final:
		$WaveLabel.text = "FINAL WAVE"
	else:
		$WaveLabel.text = "Wave " + str(wave)

	$WaveLabel.modulate.a = 0
	$WaveLabel.scale = Vector2(0.5, 0.5)
	$WaveLabel.show()

	var tween = create_tween()

	# Fade + scale in
	tween.tween_property($WaveLabel, "modulate:a", 1.0, 0.3)
	tween.parallel().tween_property($WaveLabel, "scale", Vector2(1, 1), 0.3)

	# Hold
	tween.tween_interval(1.0)

	# Fade out
	tween.tween_property($WaveLabel, "modulate:a", 0.0, 0.5)

	await tween.finished

	$WaveLabel.hide()

func update_wave_small(wave: int):
	$WaveLabelSmall.text = str(wave)
	$WaveLabelSmall.show()

func update_enemy_count(current: int, total: int):
	$EnemyCountLabel.text = str(current) + "/" + str(total)
	$EnemyCountLabel.show()

func show_victory(score, high_score, time_survived, kills, bosses, highest_combo):

	$VictoryPanel.show()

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
	$WaveLabel.text = "Final Wave"
	$WaveLabel.show()

	await get_tree().create_timer(1.5).timeout
	$WaveLabel.hide()

func hide_victory():
	$VictoryPanel.hide()

func _on_play_again_button_pressed():
	$VictoryPanel.hide()
	$StartButton.show()

func format_time(time: float) -> String:
	var minutes = int(time) / 60
	var seconds = int(time) % 60

	return "%02d:%02d" % [minutes, seconds]
