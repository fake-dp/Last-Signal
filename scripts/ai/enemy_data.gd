class_name EnemyData
extends Resource
## 적 한 종의 수치. data/enemies/*.tres

@export_group("기본")
@export var id: StringName = &""
@export var display_name: String = ""
@export var max_health: float = 0.0
## 그레이박스 모형 색.
@export var color: Color = Color.GRAY
@export var hit_color: Color = Color.WHITE
## 이름이 Armor / Tumor 로 시작하는 모형 조각의 색(방어구·약점).
@export var accent_color: Color = Color.BLACK
## 소리 묶음: "<이름>_growl / _attack / _death" 를 SoundBank 에서 찾는다(infected · soldier · creature).
@export var sound_set: StringName = &"infected"
## 처치 시 크레딧.
@export var credit_reward: int = 0

@export_group("모형 · 움직임")
## 상자 모형을 코드로 다듬는다(BodyModel). 실제 모델을 넣은 씬은 false.
@export var dress_model: bool = true
## 눈의 색. 알파가 0이면 눈을 만들지 않는다.
@export var eye_color: Color = Color(0, 0, 0, 0)
## 한 걸음 주기(양발 한 번씩)에 가는 거리(m). 0이면 팔다리가 움직이지 않는다.
@export var stride_length: float = 0.0
## 최고 속도로 걸을 때 다리·팔이 흔들리는 각도(도).
@export var leg_swing: float = 0.0
@export var arm_swing: float = 0.0
## 늘어뜨린 팔을 앞으로 들고 있는 각도(도) — 총을 든 자세.
@export var arm_raise: float = 0.0
## 공격 동작 때 팔을 더 드는 각도(도).
@export var attack_arm_raise: float = 0.0
## 자세가 바뀌는 속도(1/초).
@export var pose_blend_speed: float = 6.0

@export_group("이동")
@export var move_speed: float = 0.0
@export var acceleration: float = 0.0
## 몸을 돌리는 속도(라디안/초).
@export var turn_speed: float = 0.0
## 길을 다시 찾는 간격(초).
@export var repath_interval: float = 0.0
## 이 거리보다 멀면 길 찾기 간격을 늘린다(많은 수를 가볍게 처리).
@export var far_distance: float = 0.0
@export var far_repath_multiplier: float = 1.0

@export_group("감지 (대기 상태)")
## 시야 거리(m)와 시야각(전체 각도, 도).
@export var sight_range: float = 0.0
@export var sight_angle: float = 0.0
## 시야 끝에서 플레이어를 알아채는 데 걸리는 시간(초). 가까울수록 빨라진다.
@export var detect_time: float = 0.0
## 코앞에서는 알아채는 속도가 이 배율까지 빨라진다.
@export var detect_close_multiplier: float = 1.0
## 보이지 않을 때 경계가 풀리는 속도(1/초).
@export var detect_decay: float = 0.0
## 플레이어가 앉아 있을 때 시야 거리 배율.
@export var sight_crouch_multiplier: float = 1.0

@export_group("공격")
@export var attack_damage: float = 0.0
## 이 거리 안에 들어오면 공격을 시작한다(m).
@export var attack_range: float = 0.0
## 휘두르는 순간 이 거리 안에 있어야 맞는다(m).
@export var attack_reach: float = 0.0
## 공격 예비 동작(초) — 플레이어가 피할 수 있는 시간.
@export var attack_windup: float = 0.0
## 예비 동작 때 몸을 숙이는 각도(도) — 위협 신호.
@export var attack_lean_angle: float = 0.0
## 공격 뒤 다시 움직이기까지(초).
@export var attack_recovery: float = 0.0

## 공격 순간 목표 쪽으로 튀어 나가는 속도(m/s). 0이면 제자리에서 휘두른다.
@export var attack_lunge_speed: float = 0.0
## 이 거리보다 가까이는 다가가지 않는다(스크리머). 0이면 끝까지 붙는다.
@export var keep_distance: float = 0.0

@export_group("자폭 (블로터)")
## true 면 공격이 휘두르기 대신 자폭이다.
@export var explodes: bool = false
## 죽을 때도 터진다.
@export var explodes_on_death: bool = false
@export var explosion_radius: float = 0.0
@export var explosion_damage: float = 0.0
@export var explosion_edge_damage: float = 0.0
## 터질 때 부풀어 오르는 배율(위협 신호).
@export var swell_scale: float = 1.0
## 터진 자리에 남기는 위험 구역. 없으면 남기지 않는다.
@export var hazard: HazardData

@export_group("비명 (스크리머)")
## 비어 있지 않으면 비명으로 이 적을 불러온다.
@export var scream_scene: PackedScene
@export var scream_count: int = 0
## 이 거리 안에서 목표가 보이면 비명을 지른다(m).
@export var scream_range: float = 0.0
@export var scream_windup: float = 0.0
@export var scream_cooldown: float = 0.0

@export_group("피격 반응")
## 한 번에 이 이상 피해를 받거나 머리를 맞으면 휘청인다.
@export var stagger_damage: float = 0.0
@export var stagger_time: float = 0.0
## 휘청임 뒤 이 시간 동안은 다시 휘청이지 않는다(초).
@export var stagger_immunity: float = 0.0
@export var flash_time: float = 0.0

@export_group("사망")
## 쓰러지는 시간(초).
@export var fall_time: float = 0.0
## 시체가 남아 있는 시간(초).
@export var corpse_time: float = 0.0
## 사라지는 시간(초).
@export var fade_time: float = 0.0
