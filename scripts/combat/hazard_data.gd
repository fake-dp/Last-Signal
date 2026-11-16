class_name HazardData
extends Resource
## 바닥에 남는 위험 구역(독가스 등) 수치. data/enemies/hazard_*.tres

@export var radius: float = 0.0
@export var duration: float = 0.0
## 피해 간격(초)과 한 번의 피해.
@export var tick: float = 0.0
@export var damage: float = 0.0
@export var hurts_enemies: bool = false
@export var color: Color = Color(0.5, 0.7, 0.2, 0.35)
