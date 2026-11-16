extends SceneTree
## 성능 측정: 1-1 광장에 적 30마리를 세워 두고 일정 시간 프레임 시간을 잰다.
## 로컬(실제 GPU)에서 실행한다:  godot --path . -s tools/benchmark.gd -- [--preset=1] [--seconds=20] [--enemies=30]
##   --active  적이 서 있지 않고 플레이어를 쫓는다(AI·길 찾기·물리 비용 측정). --kind=walker|rifleman|hound 로 종류를 고른다.
##             이 모드는 --headless 로도 의미가 있다: 그래픽 없이 CPU 쪽 비용(물리 틱 시간)만 잰다.
##   --preset  0 낮음 / 1 중간(기본) / 2 높음 / 3 최고
## 목표(DEVELOPMENT §4): 중간 프리셋, GTX 1060급 또는 Apple M1, 1080p 에서 평균 60fps 이상.
## 클라우드의 소프트웨어 렌더러로는 의미 있는 수치가 나오지 않는다(동작 확인용).

const STAGE: String = "res://scenes/stages/ch1_1/ch1_1.tscn"
const WALKER: String = "res://scenes/enemies/infected/walker.tscn"
const RUNNER: String = "res://scenes/enemies/infected/runner.tscn"
const WARMUP_SECONDS: float = 3.0

var _seconds: float = 20.0
var _enemies: int = 30
var _preset: int = 1
var _stage: Node = null
var _elapsed: float = 0.0
var _frame_times: PackedFloat32Array = PackedFloat32Array()
var _started: bool = false
var _draw_calls: int = 0
var _active: bool = false
var _kind: String = "walker"
var _physics_total: float = 0.0
var _physics_worst: float = 0.0

const KINDS: Dictionary = {
	"walker": "res://scenes/enemies/infected/walker.tscn",
	"rifleman": "res://scenes/enemies/soldiers/rifleman.tscn",
	"hound": "res://scenes/enemies/creatures/hound.tscn",
}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):
			_seconds = float(arg.trim_prefix("--seconds="))
		elif arg.begins_with("--enemies="):
			_enemies = int(arg.trim_prefix("--enemies="))
		elif arg.begins_with("--preset="):
			_preset = int(arg.trim_prefix("--preset="))
		elif arg == "--active":
			_active = true
		elif arg.begins_with("--kind="):
			_kind = arg.trim_prefix("--kind=")
	_stage = (load(STAGE) as PackedScene).instantiate()
	_stage.set("autostart", false)
	root.add_child(_stage)


func _setup() -> void:
	root.get_node("Graphics").call(&"use_preset", _preset)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var player: Node3D = _stage.get_node("Player")
	# 광장 남쪽에서 북쪽(분수·불타는 차)을 바라본다.
	player.call(&"teleport", Vector3(0.0, 0.05, -8.0), 0.0)
	var pool: Node = _stage.get_node("StageKit/EnemyPool")
	var scenes: Array[PackedScene] = [load(WALKER), load(RUNNER)]
	if _active:
		scenes = [load(KINDS.get(_kind, WALKER))]
		# 맞아도 죽지 않게 해 두고 끝까지 쫓기게 한다.
		(player.get_node("HealthComponent") as Node).set("invulnerable", true)
	for i: int in _enemies:
		var column: int = i % 10
		var row: int = i / 10
		var at: Vector3 = Vector3(-6.75 + column * 1.5, 0.1, -14.0 - row * 3.0)
		if _active:
			pool.call(&"spawn", scenes[0], at + Vector3(0.0, 0.0, -10.0), player)
		else:
			# 대기 상태로 세워 둔다(공격하지 않음). 플레이어를 보게 180도 돌린다.
			pool.call(&"spawn", scenes[i % 2], at, null, true, PI)
	print("측정 시작: 프리셋 %d, 적 %d, %.0f초 (+준비 %.0f초)" % [_preset, _enemies, _seconds, WARMUP_SECONDS])


func _process(delta: float) -> bool:
	if not _started:
		_started = true
		_setup()
		return false
	_elapsed += delta
	if _elapsed < WARMUP_SECONDS:
		return false
	_frame_times.append(delta)
	var physics_ms: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_physics_total += physics_ms
	_physics_worst = maxf(_physics_worst, physics_ms)
	_draw_calls = maxi(_draw_calls, int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
	if _elapsed < WARMUP_SECONDS + _seconds:
		return false
	_report()
	quit()
	return true


func _report() -> void:
	var sorted: PackedFloat32Array = _frame_times.duplicate()
	sorted.sort()
	var total: float = 0.0
	for time: float in sorted:
		total += time
	var average: float = total / sorted.size()
	var worst_start: int = int(sorted.size() * 0.99)
	var worst_total: float = 0.0
	for i: int in range(worst_start, sorted.size()):
		worst_total += sorted[i]
	var worst: float = worst_total / maxi(sorted.size() - worst_start, 1)
	print("프레임 %d개" % sorted.size())
	print("물리 틱(AI·길 찾기·충돌) 평균 %.2f ms, 최대 %.2f ms — 60Hz 한 틱의 예산은 16.7 ms" % [_physics_total / sorted.size(), _physics_worst])
	print("평균 %.1f fps (%.2f ms)" % [1.0 / average, average * 1000.0])
	print("하위 1%% %.1f fps (%.2f ms)" % [1.0 / worst, worst * 1000.0])
	print("최대 드로우콜 %d, 비디오 메모리 %d MB" % [
		_draw_calls, int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024 * 1024)])
	print("목표: 중간 프리셋에서 평균 60 fps 이상 → %s" % ("달성" if 1.0 / average >= 60.0 else "미달"))
