class_name BruteData
extends EnemyData
## 보스 "브루트" 전용 수치. data/enemies/brute.tres
## 단계: 0 = 약점 노출(휘두른 뒤 빈틈), 1 = 돌진 추가, 2 = 광폭화(빨라지고 증원을 부른다).

@export_group("단계")
## 체력 비율이 이 값들 아래로 내려갈 때마다 다음 단계로.
@export var phase_thresholds: PackedFloat32Array = PackedFloat32Array()
## 단계별: 휘두른 뒤 등을 드러내고 멈춰 있는 시간(초).
@export var exposed_time: PackedFloat32Array = PackedFloat32Array()

@export_group("돌진")
@export var charge_from_phase: int = 1
## 목표가 이보다 멀리 있을 때 돌진한다(m).
@export var charge_min_distance: float = 0.0
## 돌진 예비 동작(초) — 피할 시간.
@export var charge_windup: float = 0.0
@export var charge_speed: float = 0.0
@export var charge_max_time: float = 0.0
@export var charge_damage: float = 0.0
@export var charge_hit_radius: float = 0.0
@export var charge_cooldown: float = 0.0
## 돌진하다 벽·기둥에 부딪히면 기절하는 시간(초).
@export var wall_stun_time: float = 0.0

@export_group("광폭화")
@export var enrage_from_phase: int = 2
@export var enrage_speed_multiplier: float = 1.0
@export var summon_scene: PackedScene
@export var summon_count: int = 0
@export var summon_cooldown: float = 0.0
