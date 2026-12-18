shader_type canvas_item;
// Tints a sprite towards a flat colour. Used to flash enemies when hit,
// because a red tint on a black shadow stays black.
uniform vec4 flash_color : source_color = vec4(1.0);
uniform float amount : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, flash_color.rgb, amount);
}
