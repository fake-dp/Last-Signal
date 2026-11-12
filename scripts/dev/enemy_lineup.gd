extends Node3D
## 개발용: 모든 적 모형을 한 줄로 세워 놓고 본다(제자리걸음). 에디터에서 이 씬을 열고 ⌘R.
## 게임에는 쓰이지 않는다.

const SCENES: Array[String] = [
	"res://scenes/enemies/infected/walker.tscn", "res://scenes/enemies/infected/runner.tscn",
	"res://scenes/enemies/infected/bloater.tscn", "res://scenes/enemies/infected/screamer.tscn",
	"res://scenes/enemies/infected/crawler.tscn", "res://scenes/enemies/infected/armored.tscn",
	"res://scenes/enemies/soldiers/rifleman.tscn", "res://scenes/enemies/soldiers/shotgunner.tscn",
	"res://scenes/enemies/soldiers/sniper.tscn", "res://scenes/enemies/soldiers/shield.tscn",
	"res://scenes/enemies/soldiers/grenadier.tscn", "res://scenes/enemies/soldiers/medic.tscn",
	"res://scenes/enemies/creatures/hound.tscn", "res://scenes/enemies/creatures/stalker.tscn",
	"res://scenes/enemies/creatures/spitter.tscn", "res://scenes/enemies/creatures/breacher.tscn",
	"res://scenes/enemies/creatures/hive.tscn",
	"res://scenes/enemies/bosses/brute.tscn", "res://scenes/enemies/bosses/castel.tscn",
	"res://scenes/enemies/bosses/alpha.tscn", "res://scenes/enemies/bosses/crow.tscn",
]
## 옆 간격(m)과 한 줄에 세우는 수.
@export var spacing: float = 2.4
@export var per_row: int = 7
## 제자리걸음 속도 비율(각자의 이동 속도에 곱한다). 0이면 서 있는다.
@export var walk_ratio: float = 0.8

var _enemies: Array[Enemy] = []


func _ready() -> void:
	for i: int in SCENES.size():
		var enemy: Enemy = (load(SCENES[i]) as PackedScene).instantiate()
		add_child(enemy)
		var column: int = i % per_row
		var row: int = i / per_row
		var at: Vector3 = Vector3((column - (per_row - 1) * 0.5) * spacing, 0.0, -row * 4.5)
		enemy.activate(at, null, true, PI)
		enemy.set_physics_process(false)
		if enemy is Stalker:
			(enemy as Stalker).alpha = 1.0
			(enemy as Stalker)._apply_alpha()
		_enemies.append(enemy)


func _process(delta: float) -> void:
	for enemy: Enemy in _enemies:
		enemy._animator.update(delta, enemy.data.move_speed * walk_ratio, false, true)
