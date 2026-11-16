shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// 얼룩 · 물웅덩이 · 핏자국 · 총알 자국: 사각형 하나에 가장자리가 들쭉날쭉한 반투명 무늬를 그린다.
// 무늬는 월드 좌표의 잡음으로 만들어서 놓인 자리마다 모양이 다르다.

uniform vec4 tint : source_color = vec4(0.03, 0.03, 0.03, 0.6);
uniform float roughness : hint_range(0.0, 1.0) = 0.9;
// 잡음의 촘촘함(1/m)과 가장자리가 들쭉날쭉한 정도.
uniform float noise_scale = 1.2;
uniform float ragged : hint_range(0.0, 1.0) = 0.45;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 q = world.xz + world.y * vec2(0.37, 0.61);
	float n = value_noise(q * noise_scale) * 0.6 + value_noise(q * noise_scale * 2.7 + 11.0) * 0.4;
	float r = length(UV - 0.5) * 2.0;
	float shape = 1.0 - smoothstep(0.35, 1.0, r + (n - 0.5) * 2.0 * ragged);
	ALBEDO = tint.rgb;
	ALPHA = shape * tint.a;
	ROUGHNESS = roughness;
}
