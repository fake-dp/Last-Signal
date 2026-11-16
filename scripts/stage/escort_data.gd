class_name EscortData
extends Resource
## 호위 대상 수치. data/stages/escort_*.tres

@export var display_name: String = ""
@export var max_health: float = 0.0
@export var move_speed: float = 0.0
## 플레이어가 이 거리 안에 있을 때만 움직인다(m).
@export var follow_radius: float = 0.0
## 적이 이 거리 안에 있으면 멈춘다(m).
@export var threat_radius: float = 0.0
