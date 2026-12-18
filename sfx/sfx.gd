extends RefCounted
# Sound effects. Use it from any script with:
#     const Sfx = preload("res://sfx/sfx.gd")
#     Sfx.play(self, "pebble_break")
# Every sound is played a little higher or lower each time so repeats
# don't sound robotic. Volumes are in decibels: 0 is full, -6 is about half.

const SOUNDS := {
	"pebble_break":    [preload("res://sfx/pebble_break.wav"),    -12.0],
	"step1":           [preload("res://sfx/step1.wav"),           -16.0],
	"step2":           [preload("res://sfx/step2.wav"),           -16.0],
	"step3":           [preload("res://sfx/step3.wav"),           -16.0],
	"shadow_hit":      [preload("res://sfx/shadow_hit.wav"),       -6.0],
	"shadow_die":      [preload("res://sfx/shadow_die.wav"),       -5.0],
	"shadow_land":     [preload("res://sfx/shadow_land.wav"),     -14.0],
	"shadow_growl1":   [preload("res://sfx/shadow_growl1.ogg"),   -10.0],
	"shadow_growl2":   [preload("res://sfx/shadow_growl2.ogg"),   -10.0],
	"shadow_growl3":   [preload("res://sfx/shadow_growl3.ogg"),   -10.0],
	"boss_land":       [preload("res://sfx/boss_land.wav"),         0.0],
	"boss_hit":        [preload("res://sfx/boss_hit.wav"),         -6.0],
	"boss_angry":      [preload("res://sfx/boss_angry.wav"),       -2.0],
	"creepling_growl": [preload("res://sfx/creepling_growl.ogg"),  -1.0],
	"boss_die":        [preload("res://sfx/boss_die.wav"),          0.0],
	"player_hurt":     [preload("res://sfx/player_hurt.wav"),      -3.0],
	"player_die":      [preload("res://sfx/player_die.wav"),       -2.0],
	"heart_lost":      [preload("res://sfx/heart_lost.wav"),       -8.0],
	"victory":         [preload("res://sfx/victory.wav"),          -2.0],
	"horn_wave":       [preload("res://sfx/horn_wave.wav"),        -5.0],
	"drum_wave":       [preload("res://sfx/drum_wave.wav"),        -4.0],
	"horn_final":      [preload("res://sfx/horn_final.wav"),       -3.0],
	"chain_rattle":    [preload("res://sfx/chain_rattle.wav"),     -8.0],
	"chain_rattle1":   [preload("res://sfx/chain_rattle1.wav"),   -6.0],
	"chain_rattle2":   [preload("res://sfx/chain_rattle2.wav"),   -6.0],
	"chain_rattle3":   [preload("res://sfx/chain_rattle3.wav"),   -6.0],
	"chain_snap":      [preload("res://sfx/chain_snap.wav"),       -4.0],
	"chain_snap_big":  [preload("res://sfx/chain_snap_big.wav"),   -1.0],
	"sign_fall":       [preload("res://sfx/sign_fall.wav"),        -6.0],
	"scroll":          [preload("res://sfx/scroll.wav"),           -5.0],
	"ui_hover":        [preload("res://sfx/ui_hover.wav"),        -12.0],
	"ui_click":        [preload("res://sfx/ui_click.wav"),         -6.0],
}

# the same sound can't start again within this many milliseconds,
# so ten shadows dying at once don't blast your ears
const MIN_GAP_MS := 45
static var last_played := {}


# pitch_spread: how much the pitch may wander (0.08 = 8% up or down)
# pitch: the centre pitch, 1.0 is normal, 2.0 is an octave higher
static func play(from: Node, sound: String, pitch_spread := 0.08, volume_offset := 0.0,
		pitch := 1.0, gap_key := "", gap_ms := MIN_GAP_MS):
	if not SOUNDS.has(sound) or not from.is_inside_tree():
		return
	var key = gap_key if gap_key != "" else sound
	var now = Time.get_ticks_msec()
	if now - last_played.get(key, -100000) < gap_ms:
		return
	last_played[key] = now

	var player = AudioStreamPlayer.new()
	player.stream = SOUNDS[sound][0]
	player.volume_db = SOUNDS[sound][1] + volume_offset
	player.pitch_scale = pitch * randf_range(1.0 - pitch_spread, 1.0 + pitch_spread)
	player.bus = "SFX"   # follows the "Sound effects" volume in Settings
	# keeps playing while the game is paused, so menu clicks are heard
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	from.get_tree().root.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


# Plays one of several sounds at random. They share one gap, so e.g. only
# one shadow growls at a time even when twenty are on screen.
static func play_random(from: Node, sounds: Array, gap_key: String, gap_ms: int,
		pitch_spread := 0.1, volume_offset := 0.0):
	play(from, sounds.pick_random(), pitch_spread, volume_offset, 1.0, gap_key, gap_ms)
