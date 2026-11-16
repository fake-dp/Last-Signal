class_name SmokeTest
extends Node
## 내보낸 빌드 점검용: 모든 스테이지와 메뉴 화면을 차례로 열어 잠깐 돌려 본다.
##   LastSignal --headless -- --smoke-test
## 끝까지 가면 "SMOKE TEST OK" 를 찍고 0으로 끝난다. 씬이 꾸러미에 없거나 열리지 않으면 1로 끝난다.

const ARG: String = "--smoke-test"
const MENUS: Array[String] = ["res://scenes/ui/armory.tscn", "res://scenes/ui/ending.tscn"]
## 씬 하나를 돌려 보는 물리 프레임 수.
const FRAMES_PER_SCENE: int = 45

static func requested() -> bool:
	return OS.get_cmdline_user_args().has(ARG)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var opened: int = 0
	for stage: StageData in PlayerProfile.CATALOG.stages:
		if not await _open(stage.scene_path, true):
			_finish(1, "열 수 없음: %s" % stage.scene_path)
			return
		opened += 1
	for path: String in MENUS:
		if not await _open(path, false):
			_finish(1, "열 수 없음: %s" % path)
			return
		opened += 1
	_finish(0, "SMOKE TEST OK  (%d scenes, sounds %d, collectibles %d)" % [
		opened, AudioManager.BANK.entries.size(), PlayerProfile.CATALOG.collectible_count()])


func _open(path: String, is_stage: bool) -> bool:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return false
	var scene: Node = packed.instantiate()
	if is_stage:
		scene.set(&"skip_briefing", true)
	add_child(scene)
	for i: int in FRAMES_PER_SCENE:
		await get_tree().physics_frame
	get_tree().paused = false
	Radio.clear()
	scene.free()
	return true


func _finish(code: int, message: String) -> void:
	print(message)
	get_tree().quit(code)
