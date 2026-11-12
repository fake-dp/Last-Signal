class_name EffectsData
extends Resource
## 전투 이펙트(탄피 · 예광 · 착탄 파편) 수치. data/effects/effects.tres

@export_group("탄피")
@export var casing_pool: int = 0
## 화면에 남아 있는 시간(초).
@export var casing_lifetime: float = 0.0
## 튀어나오는 속도(m/s)와 그 흔들림(±비율), 회전 속도(라디안/초).
@export var casing_speed: float = 0.0
@export_range(0.0, 1.0) var casing_speed_jitter: float = 0.0
@export var casing_spin: float = 0.0
@export var casing_radius: float = 0.0
@export var casing_length: float = 0.0
@export var casing_color: Color = Color(0.8, 0.62, 0.25)

@export_group("예광")
@export var tracer_pool: int = 0
## 보이는 시간(초)과 굵기(m).
@export var tracer_time: float = 0.0
@export var tracer_width: float = 0.0
@export var tracer_color: Color = Color(1.0, 0.85, 0.5)
## 이보다 가까운 착탄에는 그리지 않는다(코앞에서 번쩍이지 않게).
@export var tracer_min_length: float = 0.0
## 총구에서 이만큼 떨어진 곳부터 그린다(m).
@export var tracer_start_offset: float = 0.0

@export_group("착탄 파편")
@export var burst_pool: int = 0
## 표면 태그 → 파편 효과 씬. 없는 태그는 default_burst.
@export var default_burst: PackedScene
@export var surface_bursts: Dictionary[StringName, PackedScene] = {}
