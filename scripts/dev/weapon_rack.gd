extends Node3D
## 개발용: 총기 모형 8종을 옆에서 본다. 에디터에서 이 씬을 열고 ⌘R. 게임에는 쓰이지 않는다.

@export var spacing: float = 0.42
@export var per_row: int = 4


func _ready() -> void:
	var weapons: Array[WeaponData] = PlayerProfile.CATALOG.weapons
	for i: int in weapons.size():
		var weapon: Weapon = (load(weapons[i].scene_path) as PackedScene).instantiate()
		add_child(weapon)
		var view: WeaponViewmodel = weapon.get_node("Viewmodel")
		view.set_process(false)
		# 총을 옆으로 눕혀(총구가 왼쪽) 카메라가 옆면을 보게 한다.
		view.position = Vector3.ZERO
		view.rotation = Vector3.ZERO
		weapon.rotation.y = PI * 0.5
		weapon.position = Vector3(((i % per_row) - (per_row - 1) * 0.5) * 1.3, 0.5 - (i / per_row) * spacing, 0.0)
		(view.get_node("Muzzle/MuzzleFlash") as Node3D).visible = i == 4
