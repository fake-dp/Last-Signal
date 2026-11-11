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
