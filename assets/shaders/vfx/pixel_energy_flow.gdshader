shader_type canvas_item;
render_mode blend_add, unshaded;

uniform float vfx_time = 0.0;
uniform bool motion_enabled = true;
uniform bool pulse_enabled = true;
varying vec4 shade;

void vertex() {
	shade = COLOR;
}

void fragment() {
	vec2 pixel = TEXTURE_PIXEL_SIZE;
	vec2 texel = floor(UV / pixel);
	float step_time = floor(vfx_time * 12.0);
	// Each atlas cell has four blank pixels around the artwork. Flow never
	// travels farther than one texel, so adjoining poses cannot bleed together.
	float shift = motion_enabled ? round(sin(texel.y * 0.26 - step_time * 0.95)) : 0.0;
	vec4 ink = texture(TEXTURE, (texel + vec2(0.5 + shift, 0.5)) * pixel);
	float luma = dot(ink.rgb, vec3(0.30, 0.55, 0.15));
	float edge = texture(TEXTURE, (texel + vec2(1.5 + shift, 0.5)) * pixel).a;
	float dissolve = motion_enabled ? mix(0.64, 1.0, max(edge, step(0.47, fract((texel.x + texel.y + step_time) * 0.37)))) : 1.0;
	float core = smoothstep(0.31, 0.86, luma);
	float pulse = pulse_enabled ? 0.94 + 0.06 * sin(step_time * 0.68) : 1.0;
	COLOR = vec4(mix(ink.rgb, vec3(1.0, 0.97, 0.90), core * 0.22) * shade.rgb,
		ink.a * core * dissolve * pulse * shade.a);
}
