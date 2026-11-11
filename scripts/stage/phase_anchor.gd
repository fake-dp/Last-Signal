class_name PhaseAnchor
extends Node3D
## 맵에서 한 국면에 속한 것들을 묶는 노드. 이름이 PhaseData.id 와 같아야 한다.
## 자식(깊이 무관): "Checkpoint" Marker3D, SpawnPoint, PhaseGate, GoalZone, SearchItem, SupplyCrate,
## EscortUnit, SentryPoint.

var spawn_points: Array[SpawnPoint] = []
var gates: Array[PhaseGate] = []
var search_items: Array[SearchItem] = []
var sentry_points: Array[SentryPoint] = []
var goal_zone: GoalZone = null
var escort: EscortUnit = null
var checkpoint: Marker3D = null
## 이 국면이 시작되면 켜지는 조명("PhaseLights" 노드 아래).
var phase_lights: Array[Light3D] = []

var _resettable: Array[Node] = []


func _ready() -> void:
	_collect(self)


func checkpoint_position() -> Vector3:
	return checkpoint.global_position if checkpoint != null else global_position


func checkpoint_yaw() -> float:
	return checkpoint.global_rotation.y if checkpoint != null else global_rotation.y


func open_gates() -> void:
	for gate: PhaseGate in gates:
		gate.open()
	for light: Light3D in phase_lights:
		light.visible = true


## 체크포인트로 돌아갈 때: 목표물·보급 상자·호위 대상을 국면 시작 상태로.
func reset_state() -> void:
	for node: Node in _resettable:
		node.call(&"reset_phase_state")


func _collect(node: Node) -> void:
	for child: Node in node.get_children():
		if child is SpawnPoint:
			spawn_points.append(child)
		elif child is PhaseGate:
			gates.append(child)
		elif child is SearchItem:
			search_items.append(child)
		elif child is SentryPoint:
			sentry_points.append(child)
		elif child is GoalZone:
			goal_zone = child
		elif child is EscortUnit:
			escort = child
		elif child is Marker3D and child.name == &"Checkpoint":
			checkpoint = child
		elif child is Light3D and node.name == &"PhaseLights":
			phase_lights.append(child)
			(child as Light3D).visible = false
		if child.has_method(&"reset_phase_state"):
			_resettable.append(child)
		_collect(child)
