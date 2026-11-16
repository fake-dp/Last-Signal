class_name BreachWall
extends StaticBody3D
## 브리처가 뚫고 나오는 약한 벽. 내비메시에는 굽지 않는다(뚫리면 길이 된다).
## 체크포인트로 돌아가면 다시 막힌다.

const GROUP: StringName = &"breach_walls"

signal broken(wall: BreachWall)

var is_broken: bool = false

var _layer: int = 0


func _ready() -> void:
	_layer = collision_layer
	add_to_group(GROUP)


## 벽을 부순다. 소리를 듣고 대기 중인 적이 깨어난다.
func break_open() -> void:
	if is_broken:
		return
	is_broken = true
	visible = false
	collision_layer = 0
	EventBus.noise_emitted.emit(global_position, 40.0)
	broken.emit(self)


func reset_phase_state() -> void:
	is_broken = false
	visible = true
	collision_layer = _layer
