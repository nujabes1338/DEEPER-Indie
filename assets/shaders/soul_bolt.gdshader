// Glowing soul-fire for bolts, shards and XP gems (additive).
shader_type canvas_item;
render_mode blend_add;

// Gems use a lower value so they read as pickups, not bolts.
uniform float intensity = 1.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.2;          // body edge at |p| ~ 0.45
	float d = length(p);
	float core = 1.0 - smoothstep(0.0, 0.3, d);
	float body = 1.0 - smoothstep(0.25, 0.5, d);
	float halo = 1.0 - smoothstep(0.4, 1.1, d);
	vec3 col = COLOR.rgb * (body * 0.9 + halo * halo * 0.5) + vec3(core * 0.35);
	COLOR = vec4(col * intensity, COLOR.a * clamp(body + halo * 0.5, 0.0, 1.0));
}
