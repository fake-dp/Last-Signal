shader_type canvas_item;
// 화면 가장자리를 어둡게(비네트) + 약한 필름 그레인. HUD 아래에 깔린다.

uniform float vignette_strength : hint_range(0.0, 1.0) = 0.45;
uniform float vignette_start : hint_range(0.0, 1.0) = 0.45;
uniform float grain_amount : hint_range(0.0, 0.2) = 0.04;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float edge = smoothstep(vignette_start, 1.0, length(UV - 0.5) * 1.45);
	float noise = hash(floor(FRAGCOORD.xy) + floor(TIME * 24.0) * 17.0);
	// 그레인은 중간 회색 기준으로 밝게/어둡게 흔든다.
	float grain = (noise - 0.5) * grain_amount;
	float alpha = edge * vignette_strength + abs(grain);
	vec3 tone = grain > 0.0 ? vec3(1.0) : vec3(0.0);
	COLOR = vec4(mix(vec3(0.0), tone, abs(grain) / max(alpha, 0.0001)), alpha);
}
