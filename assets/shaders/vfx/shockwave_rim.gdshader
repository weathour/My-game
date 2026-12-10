shader_type canvas_item;
render_mode blend_add, unshaded;

uniform float vfx_time = 0.0;
uniform bool motion_enabled = true;
uniform bool pulse_enabled = true;
varying vec4 rim_data;

void vertex() {
	rim_data = COLOR;
}

void fragment() {
	vec2 pixel = (floor(UV * 76.0) + 0.5) / 76.0 - 0.5;
	float age = motion_enabled ? rim_data.r : 0.46;
	float radius = mix(0.10, 0.47, age);
	float distance_from_rim = abs(length(pixel) - radius);
	float band = 1.0 - smoothstep(0.009, 0.030, distance_from_rim);
	float pulse = pulse_enabled ? 0.93 + 0.07 * sin(floor(vfx_time * 12.0) * 0.74) : 1.0;
	COLOR = vec4(1.0, rim_data.g, rim_data.b, band * (1.0 - age) * rim_data.a * pulse);
}
