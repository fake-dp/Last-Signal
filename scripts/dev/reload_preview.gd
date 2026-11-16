extends Node3D
## 개발용: 1인칭 시점에서 재장전을 되풀이해 손 동작을 본다. 에디터에서 이 씬을 열고 ⌘R. 게임에는 쓰이지 않는다.

## 카탈로그에서 몇 번째 무기를 볼지.
@export var weapon_index: int = 1

var _weapon: Weapon


func _ready() -> void:
	var weapons: Array[WeaponData] = PlayerProfile.CATALOG.weapons
	var data: WeaponData = weapons[clampi(weapon_index, 0, weapons.size() - 1)]
	_weapon = (load(data.scene_path) as PackedScene).instantiate()
	$Camera3D.add_child(_weapon)
	_weapon.reload_finished.connect(_reload_again)
	_reload_again()


func _reload_again() -> void:
	_weapon.set_ammo.call_deferred(0, _weapon.data.magazine_size)
	_weapon.request_reload.call_deferred()
