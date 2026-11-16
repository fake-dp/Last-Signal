class_name PlayerInteractor
extends RayCast3D
## 카메라 정면의 Interactable 을 찾아 안내 문구를 띄우고, interact 입력으로 실행한다.

@export var player: PlayerController

var current: Interactable = null

var _last_prompt: String = ""
var _interact_was_held: bool = false


func _ready() -> void:
	collide_with_areas = true
	collide_with_bodies = true
	collision_mask = PhysicsLayers.WORLD | PhysicsLayers.INTERACTABLE
	if not player.is_node_ready():
		await player.ready
	target_position = Vector3(0.0, 0.0, -player.stats.interact_range)
	add_exception(player)


func _physics_process(_delta: float) -> void:
	var found: Interactable = null
	if player.controls_active and is_colliding():
		var collider: Object = get_collider()
		if collider is Interactable and (collider as Interactable).can_interact(player):
			found = collider
	current = found

	var prompt: String = found.prompt if found != null else ""
	if prompt != _last_prompt:
		_last_prompt = prompt
		EventBus.interact_prompt_changed.emit(prompt)

	var held: bool = player.controls_active and Input.is_action_pressed(&"interact")
	if held and not _interact_was_held and current != null:
		current.interact(player)
	_interact_was_held = held
