class_name HazardPool
extends Node3D
## 위험 구역(AreaHazard)을 풀링한다. EventBus.hazard_requested 를 듣는다.

const HAZARD_SCENE: PackedScene = preload("res://scenes/enemies/area_hazard.tscn")

var _pool: Array[AreaHazard] = []


func _ready() -> void:
	EventBus.hazard_requested.connect(spawn)
	EventBus.checkpoint_restored.connect(_on_checkpoint_restored)


func spawn(data: HazardData, at: Vector3) -> AreaHazard:
	for hazard: AreaHazard in _pool:
		if not hazard.is_active:
			hazard.start(data, at)
			return hazard
	var created: AreaHazard = HAZARD_SCENE.instantiate()
	add_child(created)
	_pool.append(created)
	created.start(data, at)
	return created


func active_count() -> int:
	var count: int = 0
	for hazard: AreaHazard in _pool:
		if hazard.is_active:
			count += 1
	return count


func _on_checkpoint_restored(_phase_index: int) -> void:
	for hazard: AreaHazard in _pool:
		hazard.stop()
