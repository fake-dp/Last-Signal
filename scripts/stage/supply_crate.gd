class_name SupplyCrate
extends Interactable
## 보급 상자(탄약·방탄판). 한 번 쓰면 닫힌다.
## reopen_on_wave_cleared 가 켜져 있으면 웨이브를 막아낼 때마다 다시 열린다(방어 국면용).

@export var data: SupplyCrateData
@export var reopen_on_wave_cleared: bool = false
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
	if not is_open:
		return
	var gave: bool = false
	var weapon: Weapon = player.current_weapon()
	if data.refill_ammo and weapon != null:
		gave = weapon.add_reserve_ammo(weapon.data.reserve_ammo_max) > 0 or gave
	if data.armor_plates > 0:
		gave = player.vitals.add_armor_plates(data.armor_plates) > 0 or gave
	if data.refill_throwables:
		gave = player.thrower.refill() or gave
	if gave:
		_set_open(false)


func reset_phase_state() -> void:
	_set_open(true)


func _on_wave_cleared(_index: int, _total: int) -> void:
	if reopen_on_wave_cleared:
		_set_open(true)


func _set_open(open: bool) -> void:
	is_open = open
	_material.albedo_color = open_color if open else used_color
