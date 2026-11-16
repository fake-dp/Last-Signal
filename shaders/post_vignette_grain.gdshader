shader_type canvas_item;
// 화면 가장자리를 어둡게(비네트) + 약한 필름 그레인 + 맞았을 때 · 체력이 낮을 때 붉게 조여 오는 가장자리.
// HUD 아래에 깔린다.

uniform float vignette_strength : hint_range(0.0, 1.0) = 0.45;
uniform float vignette_start : hint_range(0.0, 1.0) = 0.45;
uniform float grain_amount : hint_range(0.0, 0.2) = 0.04;
// 방금 맞은 정도(0~1, 스크립트가 줄여 간다)와 체력이 낮은 정도(0~1).
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform float danger : hint_range(0.0, 1.0) = 0.0;
uniform vec4 hurt_color : source_color = vec4(0.42, 0.02, 0.02, 0.75);
uniform float hurt_start : hint_range(0.0, 1.0) = 0.2;
uniform float danger_pulse_speed = 5.0;
uniform float danger_pulse_depth : hint_range(0.0, 1.0) = 0.35;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float distance_from_center = length(UV - 0.5) * 1.45;
	float edge = smoothstep(vignette_start, 1.0, distance_from_center);
	float noise = hash(floor(FRAGCOORD.xy) + floor(TIME * 24.0) * 17.0);
	// 그레인은 중간 회색 기준으로 밝게/어둡게 흔든다.
	float grain = (noise - 0.5) * grain_amount;
	float alpha = edge * vignette_strength + abs(grain);
	vec3 tone = grain > 0.0 ? vec3(1.0) : vec3(0.0);
	vec3 base = mix(vec3(0.0), tone, abs(grain) / max(alpha, 0.0001));
	float pulse = 1.0 - danger_pulse_depth * (0.5 + 0.5 * sin(TIME * danger_pulse_speed));
	float red = clamp(smoothstep(hurt_start, 1.0, distance_from_center) * max(hurt, danger * pulse), 0.0, 1.0) * hurt_color.a;
	float total = alpha + red * (1.0 - alpha);
	COLOR = vec4(mix(base, hurt_color.rgb, red / max(total, 0.0001)), total);
}
