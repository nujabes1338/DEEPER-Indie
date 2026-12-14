// Screen-space darkness: the crypt is lit only around the player.
shader_type canvas_item;

uniform float strength = 0.82;
uniform float radius = 0.55;
uniform vec4 tint : source_color = vec4(0.02, 0.0, 0.01, 1.0);
// 0..1 pulses the edges red when hurt.
uniform float hurt = 0.0;

void fragment() {
	vec2 uv = UV - 0.5;
	uv.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float d = length(uv);
	float v = smoothstep(radius * 0.45, radius * 1.25, d) * strength;
	vec3 col = mix(tint.rgb, vec3(0.5, 0.0, 0.0), hurt);
	COLOR = vec4(col, clamp(v + hurt * 0.35 * smoothstep(0.2, 0.7, d), 0.0, 1.0));
}
