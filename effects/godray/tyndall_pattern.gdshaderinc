// Shared stylized Tyndall-ray breakup for the optional 3D/2D presentation
// shaders. Exact recovered UE materials do not include this file.

float ot2_tyndall_hash(float value) {
	return fract(sin(value * 91.3458 + 17.217) * 47453.5453);
}

float ot2_tyndall_pattern(vec2 uv) {
	float count = max(float(tyndall_ray_count), 2.0);
	float travel = smoothstep(0.02, 0.96, uv.y);
	float time_value = TIME * tyndall_motion_speed;
	float phase_seed = tyndall_seed * 0.071;
	float flow_a = texture(
		noise_texture,
		vec2(uv.x * 1.35 + phase_seed, uv.y * 0.38 - time_value * 0.035)
	).r;
	float flow_b = texture(
		noise_texture,
		vec2(uv.x * 3.1 - time_value * 0.021, uv.y * 0.72 + phase_seed * 0.63)
	).g;
	float flow = mix(flow_a, flow_b, 0.32);
	float shared_drift = (flow - 0.5) * tyndall_motion_amount * 0.7;
	float rays = 0.0;

	for (int index = 0; index < 8; index++) {
		if (index < tyndall_ray_count) {
			float lane = float(index);
			float random_value = ot2_tyndall_hash(lane + tyndall_seed * 1.913);
			float base_center = (lane + 0.5 + (random_value - 0.5) * 0.32) / count;
			float source_center = mix(0.5, base_center, 0.42);
			float fan_center = 0.5 + (base_center - 0.5) * (1.0 + tyndall_spread);
			float lane_phase = phase_seed * 6.2831853 + lane * 2.173 + random_value * 1.7;
			float lane_drift = sin(
				time_value * (0.72 + random_value * 0.48) + lane_phase + uv.y * 1.9
			) * tyndall_motion_amount;
			float center = mix(source_center, fan_center, travel);
			center += lane_drift * mix(0.32, 1.0, travel) + shared_drift;

			float half_width = mix(0.49, 0.20, tyndall_separation) / count;
			half_width *= 0.82 + random_value * 0.36;
			float distance_to_lane = (uv.x - center) / max(half_width, 0.001);
			float lane_shape = exp2(-distance_to_lane * distance_to_lane * 2.35);
			float lane_breath = 1.0 + sin(
				time_value * (0.38 + random_value * 0.20) + lane_phase
			) * tyndall_pulse;
			float lane_energy = mix(0.68, 1.0, random_value) * lane_breath;
			rays += lane_shape * lane_energy;
		}
	}

	rays = min(rays, 1.15);
	float density = smoothstep(0.08, 0.92, flow);
	rays *= mix(1.0, mix(0.46, 1.08, density), tyndall_turbulence);
	float haze = tyndall_haze * mix(0.48, 1.0, flow_a);
	float global_breath = 1.0 + sin(time_value * 0.31 + phase_seed * 4.0) * tyndall_pulse * 0.35;
	return max(haze, rays) * global_breath;
}
