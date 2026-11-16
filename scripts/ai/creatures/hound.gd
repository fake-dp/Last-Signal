class_name Hound
extends Enemy
## 실험체 "하운드": 빠른 무리 사냥꾼. 멀리서는 곧장 오지 않고 목표를 둘러싸듯 돌아 들어와, 가까워지면 튀어 든다.

## 무리 안에서 자기가 맡는 방향(라디안). 나올 때마다 돌아가며 정한다.
var flank_angle: float = 0.0

static var _slot: int = 0


func creature_data() -> CreatureData:
	return data as CreatureData


func activate(spawn_position: Vector3, new_target: Node3D, idle: bool = false, facing_yaw: float = 0.0) -> void:
	super.activate(spawn_position, new_target, idle, facing_yaw)
	# 황금각으로 나눠 무리가 서로 다른 쪽에서 들어오게 한다.
	_slot += 1
	flank_angle = fmod(_slot * 2.399963, TAU)


func _chase_destination() -> Vector3:
	var creature: CreatureData = creature_data()
	var goal: Vector3 = target.global_position
	if global_position.distance_to(goal) <= creature.pack_commit_distance:
		return goal
	return goal + Vector3(cos(flank_angle), 0.0, sin(flank_angle)) * creature.pack_flank_radius
