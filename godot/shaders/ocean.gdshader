// Home-made ocean (CC0). Sum of 4 Gerstner-style waves; amplitude and
// direction come from REAL baked wave data (Hs, wave direction), see
// godot/scripts/ocean_surface.gd (OceanSurface.uniforms_for).
// PICO-23: crest foam from the height already computed here (threshold
// relative to the current hs, not a measured quantity) and a distance fade
// of the two short components so the horizon does not shimmer.
// Visual only: nothing here changes boat motion, speed, heel or the HUD.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform float hs : hint_range(0.0, 8.0) = 0.0;          // significant wave height (m); 0 = flat (absent sea)
uniform float wave_dir_deg = 0.0;                         // direction waves come FROM, world frame (deg)
uniform float wave_period = 0.0;                          // s; only used when hs > 0
uniform float travel_time = 0.0;                          // seconds of scene time
uniform float foam_enabled = 0.0;                         // 1 when the baked sea is present, 0 when absent
uniform vec3 deep_color : source_color = vec3(0.02, 0.17, 0.30);
uniform vec3 shallow_color : source_color = vec3(0.05, 0.40, 0.52);
// ASSUMED (look only, not data): foam colour, near-white.
uniform vec3 foam_color : source_color = vec3(0.90, 0.93, 0.95);
// ASSUMED (look only): crest band, as a fraction of the local crest amplitude
// (hs / 2). Foam starts at foam_lo and is full at foam_hi.
uniform float foam_lo = 0.55;
uniform float foam_hi = 0.95;
// ASSUMED (rendering choice): horizontal distance from the camera (m) where
// the two short wave components start and finish fading out. The mesh cells
// grow from 2.5 m to 10 m beyond 60 m (OceanSurface), too coarse for them.
uniform float fade_start_m = 60.0;
uniform float fade_end_m = 160.0;

varying float v_height;
varying float v_fade;

vec2 dir_from_deg(float deg) {
	float r = radians(deg);
	return -vec2(sin(r), -cos(r)); // propagation direction in XZ (north = -Z)
}

float wave(vec2 p, vec2 d, float wavelength, float amp, float phase_speed, float t) {
	float k = 6.2831853 / wavelength;
	return amp * sin(dot(p, d) * k - phase_speed * k * t);
}

// `fade` scales only the two short components (1 near, 0 far).
float height_at(vec2 p, float t, float fade) {
	float L = max(1.56 * wave_period * wave_period, 8.0); // deep-water wavelength from period
	float a = hs * 0.5;                                    // crest amplitude ~ Hs/2
	vec2 d0 = dir_from_deg(wave_dir_deg);
	vec2 d1 = dir_from_deg(wave_dir_deg + 25.0);
	vec2 d2 = dir_from_deg(wave_dir_deg - 35.0);
	vec2 d3 = dir_from_deg(wave_dir_deg + 70.0);
	float c = sqrt(9.81 * L / 6.2831853); // phase speed
	return wave(p, d0, L, a * 0.55, c, t)
		 + wave(p, d1, L * 0.55, a * 0.25, c * 0.74, t)
		 + fade * (wave(p, d2, L * 0.30, a * 0.15, c * 0.55, t)
		         + wave(p, d3, L * 0.15, a * 0.08, c * 0.39, t));
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float dist = length(w.xz - CAMERA_POSITION_WORLD.xz);
	float fade = 1.0 - smoothstep(fade_start_m, max(fade_end_m, fade_start_m + 1.0), dist);
	float h = height_at(w.xz, travel_time, fade);
	VERTEX.y += h;
	float e = 0.5;
	float hx = height_at(w.xz + vec2(e, 0.0), travel_time, fade);
	float hz = height_at(w.xz + vec2(0.0, e), travel_time, fade);
	NORMAL = normalize(vec3(-(hx - h) / e, 1.0, -(hz - h) / e));
	v_height = h;
	v_fade = fade;
}

void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	float k = clamp(v_height / max(hs, 0.1) + 0.5, 0.0, 1.0);
	vec3 water = mix(deep_color, shallow_color, k * 0.6 + f * 0.4);
	// Crest foam: height relative to the current crest amplitude. Off when the
	// sea is absent (foam_enabled 0, hs 0). Thinned with distance like the waves.
	float crest = v_height / max(hs * 0.5, 0.001);
	float foam = smoothstep(foam_lo, foam_hi, crest) * foam_enabled * step(0.001, hs);
	foam *= mix(0.4, 1.0, v_fade);
	ALBEDO = mix(water, foam_color, foam);
	ROUGHNESS = mix(0.12, 0.6, foam);
	METALLIC = 0.0;
	SPECULAR = mix(0.6, 0.3, foam);
}
