class_name AmmoCrate
extends Interactable
## 탄약 보급 상자. 한 번 쓰면 닫히고, 웨이브를 막아낼 때마다 다시 열린다.

@export var open_color: Color = Color(0.75, 0.62, 0.2)
@export var used_color: Color = Color(0.3, 0.3, 0.3)

var is_open: bool = true

var _material: StandardMaterial3D


func _ready() -> void:
	_material = StandardMaterial3D.new()
	for child: Node in get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_override = _material
	EventBus.wave_cleared.connect(_on_wave_cleared)
	_set_open(true)


func can_interact(_player: PlayerController) -> bool:
	return is_open


func interact(player: PlayerController) -> void:
	var weapon: Weapon = player.current_weapon()
	if weapon == null or not is_open:
		return
	if weapon.add_reserve_ammo(weapon.data.reserve_ammo_max) > 0:
		_set_open(false)


func _on_wave_cleared(_index: int, _total: int) -> void:
	_set_open(true)


func _set_open(open: bool) -> void:
	is_open = open
	_material.albedo_color = open_color if open else used_color
