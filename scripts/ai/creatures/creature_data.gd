class_name CreatureData
extends EnemyData
## 3장 실험체 수치. data/enemies/creature_*.tres
## 종마다 쓰는 묶음이 다르다(쓰지 않는 값은 0으로 둔다).

@export_group("무리 (하운드)")
## 목표에게서 이 거리보다 멀면 곧장 달려들지 않고 옆으로 돌아 들어간다(m).
@export var pack_commit_distance: float = 0.0
## 돌아 들어갈 때 목표 주위에 잡는 원의 반지름(m).
@export var pack_flank_radius: float = 0.0

@export_group("은신 (스토커)")
## 숨어 있을 때의 불투명도(0 = 완전 투명).
@export_range(0.0, 1.0) var cloak_alpha: float = 1.0
## 이 거리 안에서는 은신이 풀려 보인다(m).
@export var reveal_distance: float = 0.0
## 맞거나 공격한 뒤 드러나 있는 시간(초).
@export var reveal_time: float = 0.0
## 손전등 빛 안(거리 m, 원뿔 전체 각도)에 들어오면 드러난다.
@export var flashlight_reveal_range: float = 0.0
@export var flashlight_reveal_angle: float = 0.0
## 드러나고 숨는 속도(불투명도/초).
@export var cloak_fade_speed: float = 0.0

@export_group("도약 (스토커)")
## 목표가 이 거리 사이에 있고 보이면 뛰어든다(m).
@export var leap_min_distance: float = 0.0
@export var leap_max_distance: float = 0.0
## 웅크리는 예비 동작(초) — 피할 시간.
@export var leap_windup: float = 0.0
## 공중에 떠 있는 시간(초).
@export var leap_time: float = 0.0
@export var leap_cooldown: float = 0.0
@export var leap_damage: float = 0.0
## 착지 순간 이 거리 안에 있으면 맞는다(m).
@export var leap_hit_radius: float = 0.0

@export_group("산성 (스피터)")
## 뱉는 투사체. 닿으면 터지고 산성 웅덩이를 남긴다.
@export var spit: ThrowableData
@export var spit_min_range: float = 0.0
@export var spit_max_range: float = 0.0
## 목을 부풀리는 예비 동작(초) — 위협 신호.
@export var spit_windup: float = 0.0
@export var spit_cooldown: float = 0.0
## 예비 동작 때 목(Tumor 조각)이 부푸는 배율.
@export var spit_swell_scale: float = 1.0

@export_group("돌진 (브리처)")
## 목표가 이보다 멀리 있고 보이면 돌진한다(m).
@export var charge_min_distance: float = 0.0
@export var charge_windup: float = 0.0
@export var charge_speed: float = 0.0
@export var charge_max_time: float = 0.0
@export var charge_damage: float = 0.0
@export var charge_hit_radius: float = 0.0
@export var charge_cooldown: float = 0.0
## 돌진하다 벽에 부딪히면 멈춰 있는 시간(초) — 반격할 틈.
@export var wall_stun_time: float = 0.0
## 나타날 때 이 거리 안에 약한 벽(BreachWall)이 있으면 뚫고 나온다(m).
@export var breach_search_radius: float = 0.0

@export_group("생성 (하이브)")
## 낳는 적과 한 번에 낳는 수.
@export var brood_scene: PackedScene
@export var brood_count: int = 0
@export var brood_interval: float = 0.0
## 낳기 직전 부풀어 오르는 시간(초) — 위협 신호.
@export var brood_windup: float = 0.0
## 주변(brood_radius m)에 살아 있는 적이 이 수 이상이면 더 낳지 않는다.
@export var brood_max_alive: int = 0
@export var brood_radius: float = 0.0
