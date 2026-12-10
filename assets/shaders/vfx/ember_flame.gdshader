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
	float sway = motion_enabled ? round(sin(texel.y * 0.22 + step_time * 0.96)) : 0.0;
	vec4 flame = texture(TEXTURE, (texel + vec2(0.5 + sway, 0.5)) * pixel);
	float heat = smoothstep(0.19, 0.88, dot(flame.rgb, vec3(0.37, 0.53, 0.10)));
	float pulse = pulse_enabled ? 0.93 + 0.07 * sin(step_time * 0.81) : 1.0;
	COLOR = vec4(mix(flame.rgb, vec3(1.0, 0.91, 0.63), heat * 0.30) * shade.rgb,
		flame.a * heat * pulse * shade.a);
}
