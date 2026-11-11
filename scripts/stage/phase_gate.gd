class_name PhaseGate
extends StaticBody3D
## 국면 진행을 막는 문. 자기가 속한 국면이 시작되면 열린다(사라진다).
## 충돌 레이어는 gate(6) — 내비메시에는 구멍을 내지 않는다.

var is_open: bool = false


func open() -> void:
	_set_open(true)


func close() -> void:
	_set_open(false)


func _set_open(open_state: bool) -> void:
	is_open = open_state
	visible = not open_state
	for child: Node in get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred(&"disabled", open_state)
