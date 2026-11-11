class_name PlayerStatsData
extends Resource
## 플레이어 생존 수치. data/player/stats.tres

@export_group("체력")
@export var max_health: float = 0.0
## 마지막 피격 후 자동회복이 시작될 때까지(초).
@export var regen_delay: float = 0.0
## 초당 회복량.
@export var regen_rate: float = 0.0
## 자동회복으로 채워지는 한계 (최대 체력 대비 비율).
@export_range(0.0, 1.0) var regen_cap_ratio: float = 0.0

@export_group("방탄판")
@export var max_armor_plates: int = 0
@export var start_armor_plates: int = 0
## 방탄판 한 장이 막아주는 피해량.
@export var armor_plate_health: float = 0.0

@export_group("손전등")
@export var flashlight_range: float = 0.0
@export var flashlight_energy: float = 0.0
## 빛의 원뿔 각도(도).
@export var flashlight_angle: float = 0.0

@export_group("상호작용")
## 상호작용 가능한 거리(m).
@export var interact_range: float = 0.0
