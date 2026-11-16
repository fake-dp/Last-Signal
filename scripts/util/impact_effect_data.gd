class_name ImpactEffectData
extends Resource
## 착탄 자국 풀 설정. data/effects/impact.tres

## 동시에 남는 자국 최대 개수. 넘치면 가장 오래된 것을 재사용한다.
@export var pool_size: int = 0
## 자국 한 변 크기(m).
@export var mark_size: float = 0.0
## 표면에서 띄우는 거리(m, z-fighting 방지).
@export var surface_offset: float = 0.0
@export var default_color: Color = Color.BLACK
## 표면 태그별 색 (예: flesh).
@export var surface_colors: Dictionary[StringName, Color] = {}
## 자국을 남기지 않는 표면 (움직이는 대상 등).
@export var skip_surfaces: Array[StringName] = []
## 자국 크기의 흔들림(±비율), 무늬의 촘촘함, 가장자리가 들쭉날쭉한 정도.
@export_range(0.0, 1.0) var mark_size_jitter: float = 0.0
@export var mark_noise_scale: float = 0.0
@export_range(0.0, 1.0) var mark_ragged: float = 0.0

@export_group("핏자국")
## 동시에 남는 핏자국 수. 넘치면 가장 오래된 것을 재사용한다.
@export var blood_pool_size: int = 0
@export var blood_color: Color = Color(0.2, 0.0, 0.0, 0.85)
@export var blood_roughness: float = 0.0
@export var blood_noise_scale: float = 0.0
## 지름(m)의 범위, 바닥에서 띄우는 높이(m).
@export var blood_size_min: float = 0.0
@export var blood_size_max: float = 0.0
@export var blood_height: float = 0.0
## 처음 크기(비율)에서 다 번질 때까지 걸리는 시간(초).
@export_range(0.0, 1.0) var blood_start_scale: float = 0.0
@export var blood_spread_time: float = 0.0
