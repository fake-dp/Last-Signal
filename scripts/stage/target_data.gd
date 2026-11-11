class_name TargetData
extends Resource
## 사격장 표적 수치. data/targets/*.tres

@export var max_health: float = 0.0
## 쓰러진 뒤 다시 일어날 때까지(초).
@export var reset_delay: float = 0.0
## 쓰러지는/일어나는 시간(초).
@export var fall_time: float = 0.0
## 피격 시 번쩍이는 시간(초).
@export var flash_time: float = 0.0
## 좌우 왕복 이동 (0이면 고정 표적).
@export var move_distance: float = 0.0
@export var move_speed: float = 0.0
