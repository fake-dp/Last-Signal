class_name GoalZone
extends Area3D
## 도착 지점(돌파 목표·탈출 지점). 플레이어 등 지정한 몸체가 들어와 있는지 알려준다.

## 켜져 있을 때만 보이고 판정한다.
var active: bool = false: set = set_active

var _inside: Dictionary[Node3D, bool] = {}


func _ready() -> void:
	collision_layer = 0
	collision_mask = PhysicsLayers.PLAYER
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	set_active(false)


func set_active(value: bool) -> void:
	active = value
	visible = value


func contains(body: Node3D) -> bool:
	return active and _inside.has(body)


func _on_body_entered(body: Node3D) -> void:
	_inside[body] = true


func _on_body_exited(body: Node3D) -> void:
	_inside.erase(body)
