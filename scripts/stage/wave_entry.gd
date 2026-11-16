class_name WaveEntry
extends Resource
## 웨이브 안의 한 묶음: 어떤 적을 몇 마리, 어떤 간격으로, 어느 생성 지점 그룹에서.

@export var enemy_scene: PackedScene
@export var count: int = 0
## 웨이브 시작 후 이 묶음이 나오기 시작할 때까지(초).
@export var start_delay: float = 0.0
## 한 마리씩 나오는 간격(초).
@export var spawn_interval: float = 0.0
## SpawnPoint.group 과 맞는 지점에서만 생성. 비우면 아무 지점이나.
@export var spawn_group: StringName = &""
