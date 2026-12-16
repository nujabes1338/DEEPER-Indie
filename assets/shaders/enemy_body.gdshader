// Gothic silhouette for MultiMesh-drawn enemies.
// The quad is QUAD_PAD (1.6x) the body diameter and is rotated so +x points
// at the player. COLOR = rim colour.
// INSTANCE_CUSTOM = (shape 0 round / 1 spiky, hit flash, poisoned, fade-in).
shader_type canvas_item;

varying vec4 custom;

void vertex() {
	custom = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = (UV - 0.5) * 3.2;          // body edge at |p| = 1
	float ang = atan(p.y, p.x);
	float r = length(p);
	// Spiky / winged outline for shape 1.
	float edge = 1.0 + custom.x * (0.22 * abs(sin(ang * 3.0)) - 0.12);
	float body = 1.0 - smoothstep(edge - 0.08, edge, r);
	float rim = body * smoothstep(edge - 0.28, edge - 0.08, r);
	// Soft shadow under the body.
	float shadow = (1.0 - smoothstep(0.7, 1.55, length(p - vec2(0.0, 0.25)))) * 0.55;
	// Two eyes facing the player (+x).
	vec2 e1 = p - vec2(0.45, 0.28);
	vec2 e2 = p - vec2(0.45, -0.28);
	float eyes = (1.0 - smoothstep(0.08, 0.16, length(e1))) + (1.0 - smoothstep(0.08, 0.16, length(e2)));
	vec3 rim_col = COLOR.rgb;
	vec3 eye_col = vec3(1.0, 0.22, 0.12);
	if (custom.z > 0.5) {
		rim_col = mix(rim_col, vec3(0.35, 0.95, 0.3), 0.75);
		eye_col = vec3(0.6, 1.0, 0.3);
	}
	vec3 col = vec3(0.035, 0.03, 0.035) * body + rim_col * rim + eye_col * eyes * body;
	col = mix(col, vec3(1.0), custom.y * body);
	float a = max(body, shadow);
	col = mix(vec3(0.0), col, body);
	COLOR = vec4(col, a * custom.w);
}
