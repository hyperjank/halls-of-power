shader_type spatial;
// HALLS OF POWER - late-90s PS1-style surface shader.
// Unshaded pass with hand-rolled vertex lighting, optional affine UV warping (off by
// default: perspective-correct UVs avoid swimming tiles), clip-space vertex snapping,
// 5-bit colour with 4x4 Bayer dithering and exponential-ish fog.
render_mode unshaded, cull_back, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform float tex_mix : hint_range(0.0, 1.0) = 1.0;
uniform vec3 sun_dir = vec3(0.42, 0.78, 0.46);
uniform vec3 sun_color : source_color = vec3(1.0, 0.95, 0.82);
uniform vec3 ambient_color : source_color = vec3(0.46, 0.50, 0.58);
uniform vec3 fog_color : source_color = vec3(0.70, 0.84, 0.92);
uniform float fog_start = 18.0;
uniform float fog_end = 58.0;
uniform float affine = 0.0;
uniform float snap_grid = 180.0;
uniform float flash = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float emission = 0.0;
uniform float quantize_levels = 28.0;
uniform float dither_strength = 0.85;

varying vec3 v_normal_w;
varying float v_depth;
varying vec2 uv_affine;
varying vec3 v_world;

void vertex() {
	v_normal_w = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world = wp.xyz;
	vec4 vp = VIEW_MATRIX * wp;
	v_depth = max(-vp.z, 0.001);
	uv_affine = UV * v_depth;
	vec4 clip = PROJECTION_MATRIX * vp;
	if (snap_grid > 0.5) {
		// PS1 GTE had no sub-pixel precision: snap projected vertices to a low-res grid.
		vec2 g = vec2(snap_grid, snap_grid * 0.75);
		clip.xy = floor((clip.xy / clip.w) * g + 0.5) / g * clip.w;
	}
	POSITION = clip;
}

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int idx = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return m[idx] / 16.0 - 0.5;
}

void fragment() {
	vec2 uv = mix(UV, uv_affine / v_depth, affine);
	vec4 tex = texture(albedo_tex, uv);
	vec3 base = COLOR.rgb * mix(vec3(1.0), tex.rgb, tex_mix) * tint;
	float ndl = clamp(dot(normalize(v_normal_w), normalize(sun_dir)), 0.0, 1.0);
	// PS1-style tinted vertex lighting: ambient + crisp sun term.
	vec3 light = ambient_color + sun_color * (ndl * 0.58);
	vec3 col = base * light + base * emission;
	float fog = clamp((v_depth - fog_start) / max(fog_end - fog_start, 0.01), 0.0, 1.0);
	fog = fog * fog * (3.0 - 2.0 * fog);
	col = mix(col, fog_color, fog);
	col = mix(col, vec3(1.0, 0.89, 0.68), clamp(flash, 0.0, 1.0) * 0.65);
	// gentle late-PS1 palette grade: a little more saturation and contrast
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, 1.10);
	col = clamp((col - 0.5) * 1.07 + 0.52, 0.0, 1.0);
	if (quantize_levels > 1.5) {
		float b = bayer4(FRAGCOORD.xy) * dither_strength / quantize_levels;
		col = floor((col + b) * quantize_levels + 0.5) / quantize_levels;
	}
	ALBEDO = col;
}
