extends CanvasLayer
# The main menu, the pause screen and the settings screen.
# They all use the shared look in ui/theme.tres.
#
# This layer keeps running while the game is paused (Process Mode: Always),
# so its buttons still work while everything else is frozen.
const Sfx = preload("res://sfx/sfx.gd")

signal play_pressed        # "Play" on the main menu
signal main_menu_pressed   # "Main Menu" on the pause screen

# the volume sliders on the settings screen: audio bus -> name shown
const VOLUME_ROWS := [["Master", "Volume"], ["Music", "Music"], ["SFX", "Sound effects"]]

var settings_came_from: Control   # the screen "Back" returns to
var volume_labels := {}


func _ready():
	%PlayButton.pressed.connect(func(): play_pressed.emit())
	%SettingsButton.pressed.connect(open_settings.bind(%MainMenu))
	%QuitButton.pressed.connect(quit_game)
	%ResumeButton.pressed.connect(resume)
	%PauseSettingsButton.pressed.connect(open_settings.bind(%PauseMenu))
	%MainMenuButton.pressed.connect(func():
		resume()
		main_menu_pressed.emit())
	%PauseQuitButton.pressed.connect(quit_game)
	%BackButton.pressed.connect(close_settings)

	build_volume_rows()

	# the same hover tick and click pluck as the other buttons
	for button in find_children("*", "Button", true, false):
		button.mouse_entered.connect(func(): Sfx.play(self, "ui_hover", 0.05))
		button.pressed.connect(func(): Sfx.play(self, "ui_click", 0.02))

	hide_all()


# Esc or P pauses while playing; inside the menus it goes one step back.
func _unhandled_input(event):
	if not event.is_action_pressed("pause"):
		return
	if %SettingsMenu.visible:
		close_settings()
	elif %PauseMenu.visible:
		resume()
	elif not %MainMenu.visible and can_pause():
		pause()
	else:
		return
	get_viewport().set_input_as_handled()


func can_pause() -> bool:
	var game = get_tree().get_first_node_in_group("game")
	return game != null and game.can_pause()


func hide_all():
	%Dim.hide()
	%MainMenu.hide()
	%PauseMenu.hide()
	%SettingsMenu.hide()


func show_main_menu(high_score := 0):
	hide_all()
	%HighScoreLabel.text = "High Score: " + str(high_score)
	%HighScoreLabel.visible = high_score > 0
	%Dim.show()
	%MainMenu.show()
	pop_in(%MainMenu)
	%PlayButton.grab_focus()


func hide_main_menu():
	hide_all()


func pause():
	get_tree().paused = true
	hide_all()
	%Dim.show()
	%PauseMenu.show()
	pop_in(%PauseMenu)
	%ResumeButton.grab_focus()


func resume():
	hide_all()
	get_tree().paused = false


func open_settings(from: Control):
	settings_came_from = from
	from.hide()
	%SettingsMenu.show()
	pop_in(%SettingsMenu)
	%BackButton.grab_focus()


func close_settings():
	Settings.save_settings()
	%SettingsMenu.hide()
	if settings_came_from:
		settings_came_from.show()
		pop_in(settings_came_from)


func quit_game():
	Settings.save_settings()
	get_tree().quit()


# One row per volume: name, slider, percentage.
func build_volume_rows():
	for row in VOLUME_ROWS:
		var bus: String = row[0]

		var name_label = Label.new()
		name_label.text = row[1]
		name_label.theme_type_variation = &"ParchmentLabel"
		%Volumes.add_child(name_label)

		var slider = HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.custom_minimum_size = Vector2(200, 24)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.value = Settings.get_volume(bus)
		%Volumes.add_child(slider)

		var value_label = Label.new()
		value_label.theme_type_variation = &"ParchmentLabel"
		value_label.custom_minimum_size = Vector2(56, 0)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		%Volumes.add_child(value_label)
		volume_labels[bus] = value_label
		show_volume(bus, slider.value)

		slider.value_changed.connect(func(value: float):
			Settings.set_volume(bus, value)
			show_volume(bus, value)
			# a little tick so you hear how loud effects are
			if bus != "Music":
				Sfx.play(self, "ui_hover", 0.05))


func show_volume(bus: String, value: float):
	volume_labels[bus].text = str(roundi(value * 100)) + "%"


# a small bounce when a screen opens
func pop_in(screen: Control):
	screen.pivot_offset = screen.size / 2
	screen.scale = Vector2(0.92, 0.92)
	screen.modulate.a = 0.0
	var tween = screen.create_tween().set_parallel()
	tween.tween_property(screen, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(screen, "modulate:a", 1.0, 0.12)
