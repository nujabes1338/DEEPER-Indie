// Procedural crypt floor: worn flagstones with mortar, grime and a few
// cracks. Drawn on one ColorRect the size of the room.
shader_type canvas_item;

uniform vec2 room_size = vec2(1920.0, 1280.0);
uniform vec4 stone : source_color = vec4(0.085, 0.075, 0.08, 1.0);
uniform vec4 mortar : source_color = vec4(0.03, 0.025, 0.03, 1.0);
uniform float tile = 96.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 w = UV * room_size;
	vec2 g = w / tile;
	// Offset every other row like laid stone.
	g.x += step(1.0, mod(floor(g.y), 2.0)) * 0.5;
	vec2 cell = floor(g);
	vec2 f = fract(g);
	float edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float m = smoothstep(0.015, 0.045, edge);
	float shade = 0.75 + 0.5 * hash(cell);
	float grime = noise(w * 0.02) * 0.6 + noise(w * 0.09) * 0.4;
	vec3 col = stone.rgb * shade * (0.75 + 0.5 * grime);
	// Occasional crack.
	float jag = (noise(g * 9.0) - 0.5) * 0.25;
	float crack = step(0.88, hash(cell + 7.0)) * (1.0 - smoothstep(0.0, 0.012, abs(f.y - f.x * 0.6 - 0.2 + jag)));
	col = mix(col, mortar.rgb, crack * 0.6);
	col = mix(mortar.rgb, col, m);
	// Darker toward the walls.
	vec2 c = abs(UV - 0.5) * 2.0;
	float vign = 1.0 - 0.45 * smoothstep(0.6, 1.0, max(c.x, c.y));
	COLOR = vec4(col * vign, 1.0);
}
