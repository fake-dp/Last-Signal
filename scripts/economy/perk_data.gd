class_name PerkData
extends Resource
## 특성(퍼크) 하나. 장착하면 아래 보정이 적용된다. data/perks/*.tres

@export var id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
@export var price: int = 0

@export_group("보정")
@export var reload_time_multiplier: float = 1.0
@export var max_health_bonus: float = 0.0
@export var reserve_ammo_multiplier: float = 1.0
@export var extra_armor_plates: int = 0
@export var sprint_speed_multiplier: float = 1.0
@export var extra_throwables: int = 0
