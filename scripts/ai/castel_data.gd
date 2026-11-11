class_name CastelData
extends SoldierData
## 2장 보스 "카스텔 대령" 전용 수치. data/enemies/castel.tres
## 단계: 0 = 중장갑(거의 피해 없음), 1 = 헬멧 파괴(머리가 약점) + 드론 호출, 2 = 흉갑 파괴(가슴 코어가 약점) + 병력 호출·수류탄.

@export_group("단계")
@export var phase_thresholds: PackedFloat32Array = PackedFloat32Array()
## 단계별 머리 / 가슴 코어의 피해 배율.
@export var head_multiplier_by_phase: PackedFloat32Array = PackedFloat32Array()
@export var core_multiplier_by_phase: PackedFloat32Array = PackedFloat32Array()

@export_group("호출")
@export var summon_cooldown: float = 0.0
@export var drone_scene: PackedScene
@export var drone_count: int = 0
@export var drones_from_phase: int = 1
@export var squad_scene: PackedScene
@export var squad_count: int = 0
@export var squad_from_phase: int = 2
@export var grenade_from_phase: int = 2
