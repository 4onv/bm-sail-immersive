// Home-made ocean (CC0). Sum of 4 Gerstner-style waves; amplitude and
// direction come from REAL baked wave data (Hs, wave direction), see main.gd.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform float hs : hint_range(0.0, 8.0) = 1.0;          // significant wave height (m)
uniform float wave_dir_deg = 270.0;                       // direction waves come FROM, world frame (deg)
uniform float wave_period : hint_range(2.0, 20.0) = 7.0; // s
uniform float travel_time = 0.0;                          // seconds of scene time
uniform vec3 deep_color : source_color = vec3(0.02, 0.17, 0.30);
uniform vec3 shallow_color : source_color = vec3(0.05, 0.40, 0.52);

varying float v_height;

vec2 dir_from_deg(float deg) {
	float r = radians(deg);
	return -vec2(sin(r), -cos(r)); // propagation direction in XZ (north = -Z)
}

float wave(vec2 p, vec2 d, float wavelength, float amp, float phase_speed, float t) {
	float k = 6.2831853 / wavelength;
	return amp * sin(dot(p, d) * k - phase_speed * k * t);
}

float height_at(vec2 p, float t) {
	float L = max(1.56 * wave_period * wave_period, 8.0); // deep-water wavelength from period
	float a = hs * 0.5;                                    // crest amplitude ~ Hs/2
	vec2 d0 = dir_from_deg(wave_dir_deg);
	vec2 d1 = dir_from_deg(wave_dir_deg + 25.0);
	vec2 d2 = dir_from_deg(wave_dir_deg - 35.0);
	vec2 d3 = dir_from_deg(wave_dir_deg + 70.0);
	float c = sqrt(9.81 * L / 6.2831853); // phase speed
	return wave(p, d0, L, a * 0.55, c, t)
		 + wave(p, d1, L * 0.55, a * 0.25, c * 0.74, t)
		 + wave(p, d2, L * 0.30, a * 0.15, c * 0.55, t)
		 + wave(p, d3, L * 0.15, a * 0.08, c * 0.39, t);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = height_at(w.xz, travel_time);
	VERTEX.y += h;
	float e = 0.5;
	float hx = height_at(w.xz + vec2(e, 0.0), travel_time);
	float hz = height_at(w.xz + vec2(0.0, e), travel_time);
	NORMAL = normalize(vec3(-(hx - h) / e, 1.0, -(hz - h) / e));
	v_height = h;
}

void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	float k = clamp(v_height / max(hs, 0.1) + 0.5, 0.0, 1.0);
	ALBEDO = mix(deep_color, shallow_color, k * 0.6 + f * 0.4);
	ROUGHNESS = 0.12;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
