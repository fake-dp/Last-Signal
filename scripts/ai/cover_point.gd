class_name CoverPoint
extends Marker3D
## 병사가 몸을 숨길 수 있는 자리(낮은 벽·차량·나무 뒤). 한 번에 한 명만 쓴다.

const GROUP: StringName = &"cover_points"

var claimed_by: Node = null


func _ready() -> void:
	add_to_group(GROUP)


func is_free_for(who: Node) -> bool:
	return claimed_by == null or claimed_by == who or not is_instance_valid(claimed_by) \
			or not (claimed_by as Enemy).is_alive()
