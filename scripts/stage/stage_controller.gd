class_name StageController
extends Node3D
## 스테이지 진행 전체: 브리핑 → 국면들(휴식 → 진행 → 완료) → 결과.
## 국면이 시작될 때 체크포인트(플레이어 상태)를 저장하고, 죽거나 실패하면 그 국면 시작부터 다시 한다.

enum State { BRIEFING, INTERMISSION, PLAYING, FAILED, COMPLETE }

## HUD 목표 문구를 갱신하는 간격(초).
const OBJECTIVE_REFRESH: float = 0.2
## 체크포인트로 돌아온 뒤 적이 다시 나오기 전 여유(초).
const RETRY_DELAY: float = 1.5
## 정비(상점) 화면.
const ARMORY_SCENE: String = "res://scenes/ui/armory.tscn"
## 마지막 스테이지를 깬 뒤의 엔딩 화면.
const ENDING_SCENE: String = "res://scenes/ui/ending.tscn"

@export var stage_data: StageData
@export var kit: StageKit
@export var player: PlayerController
## PhaseAnchor 들의 부모.
@export var phases_root: Node
## 브리핑 화면 없이 바로 시작한다(테스트·디버그).
@export var skip_briefing: bool = false
## 끄면 begin_stage() 를 직접 부를 때까지 아무것도 시작하지 않는다(테스트).
@export var autostart: bool = true

var state: State = State.BRIEFING
## 현재 국면, 0부터.
var phase_index: int = -1
var runner: PhaseRunner = null
var stats: StageStats = StageStats.new()

var _anchor: PhaseAnchor = null
var _checkpoint: Dictionary = {}
var _delay: float = 0.0
var _refresh: float = 0.0
var _last_detail: String = ""
var _marker_active: bool = false
var _started_any: bool = false
## 현재 국면에서 체크포인트로 돌아간 횟수(악몽 난이도의 제한용).
var _retries_used: int = 0
## 체크포인트 횟수를 다 써서 스테이지를 처음부터 다시 해야 한다.
var needs_full_restart: bool = false

const LORE_SCENE: PackedScene = preload("res://scenes/stages/common/lore_pickup.tscn")


func _ready() -> void:
	EventBus.player_died.connect(_on_player_died)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.weapon_fired.connect(_on_weapon_fired)
	EventBus.hit_confirmed.connect(_on_hit_confirmed)
	EventBus.parts_collected.connect(_on_parts_collected)
	EventBus.collectible_found.connect(_on_collectible_found)
	_setup.call_deferred()


func _exit_tree() -> void:
	GameState.enemy_sight_multiplier = 1.0


func _setup() -> void:
	kit.briefing.accepted.connect(begin_stage.bind(0))
	kit.result.accepted.connect(_on_result_accepted)
	kit.pause_menu.restart_requested.connect(_on_restart_requested)
	kit.pause_menu.quit_requested.connect(leave_to_armory)
	GameState.set_stage(stage_data.chapter, stage_data.id)
	GameState.enemy_sight_multiplier = stage_data.enemy_sight_multiplier
	_place_collectibles()
	AudioManager.enter_stage(stage_data)
	if not autostart:
		return
	if skip_briefing:
		begin_stage()
	else:
		player.input_locked = true
		kit.briefing.open(stage_data)


## 스테이지를 시작한다. from_phase 를 주면 그 국면부터(이전 국면의 문은 열어 둔다) — 디버그·테스트용.
func begin_stage(from_phase: int = 0) -> void:
	if phase_index >= 0:
		return
	player.input_locked = false
	player.flashlight.set_on(stage_data.dark)
	for i: int in from_phase:
		(phases_root.get_node(NodePath(String(stage_data.phases[i].id))) as PhaseAnchor).open_gates()
	_start_phase(from_phase)


## 아직 어떤 국면도 진행한 적이 없다(스테이지의 첫 국면).
func runner_never_started() -> bool:
	return not _started_any


func current_phase() -> PhaseData:
	return stage_data.phases[phase_index] if phase_index >= 0 else null


func _physics_process(delta: float) -> void:
	match state:
		State.INTERMISSION:
			stats.time += delta
			_delay -= delta
			if _delay <= 0.0:
				_begin_runner()
		State.PLAYING:
			stats.time += delta
			runner.tick(delta)
			if runner.failed:
				_fail(runner.fail_reason)
			elif runner.completed:
				_complete_phase()
			else:
				_refresh -= delta
				if _refresh <= 0.0:
					_refresh = OBJECTIVE_REFRESH
					_publish_objective()


func _start_phase(index: int) -> void:
	phase_index = index
	_retries_used = 0
	var phase: PhaseData = stage_data.phases[index]
	_anchor = phases_root.get_node(NodePath(String(phase.id))) as PhaseAnchor
	_anchor.open_gates()
	_checkpoint = player.capture_state()
	# 맵에 Checkpoint 마커가 있으면 그 자리, 없으면 국면이 시작된 순간의 플레이어 위치.
	var has_marker: bool = _anchor.checkpoint != null or runner_never_started()
	_checkpoint["position"] = _anchor.checkpoint_position() if has_marker else player.global_position
	_checkpoint["yaw"] = _anchor.checkpoint_yaw() if has_marker else player.look_yaw
	if runner_never_started():
		player.teleport(_anchor.checkpoint_position(), _anchor.checkpoint_yaw())
	Radio.say_all(phase.radio_on_start)
	_enter_intermission(phase.start_delay)


func _enter_intermission(seconds: float) -> void:
	state = State.INTERMISSION
	_delay = seconds
	var phase: PhaseData = current_phase()
	EventBus.objective_changed.emit(phase.objective, "")
	_set_marker(false, Vector3.ZERO)


func _begin_runner() -> void:
	var phase: PhaseData = current_phase()
	runner = PhaseRunner.create(phase.kind)
	runner.data = phase
	runner.anchor = _anchor
	runner.director = kit.director
	runner.pool = kit.pool
	runner.player = player
	state = State.PLAYING
	_started_any = true
	_last_detail = ""
	_refresh = 0.0
	EventBus.phase_started.emit(phase_index + 1, stage_data.phases.size(), phase)
	EventBus.announcement.emit(phase.objective)
	runner.begin()


func _complete_phase() -> void:
	var phase: PhaseData = current_phase()
	if runner is PhaseStealth and (runner as PhaseStealth).detected:
		stats.detections += 1
	runner.end()
	runner = null
	_set_marker(false, Vector3.ZERO)
	Radio.say_all(phase.radio_on_complete)
	EventBus.phase_completed.emit(phase_index + 1, stage_data.phases.size(), phase)
	if phase_index + 1 < stage_data.phases.size():
		_start_phase(phase_index + 1)
		return
	state = State.COMPLETE
	player.input_locked = true
	stats.credits = roundi((stats.credits + stage_data.clear_credits) * GameState.rules().reward_multiplier)
	stats.parts += stage_data.clear_parts
	PlayerProfile.record_clear(stage_data.id, stats)
	EventBus.objective_changed.emit("", "")
	EventBus.stage_completed.emit(stats)
	kit.result.open_success(stage_data, stats)


func _fail(reason: String) -> void:
	if state == State.FAILED or state == State.COMPLETE:
		return
	if runner != null:
		runner.end()
		runner = null
	kit.director.stop()
	state = State.FAILED
	stats.deaths += 1
	player.input_locked = true
	_set_marker(false, Vector3.ZERO)
	Radio.clear()
	EventBus.stage_failed.emit(reason)
	needs_full_restart = retries_left() == 0
	kit.result.open_failure(reason, retries_left())


## 이 국면에서 체크포인트로 더 돌아갈 수 있는 횟수. 제한이 없으면 -1.
func retries_left() -> int:
	var limit: int = GameState.rules().retries_per_phase
	return -1 if limit <= 0 else maxi(limit - _retries_used, 0)


## 스테이지를 처음부터 다시 한다(체크포인트 횟수를 다 썼을 때).
func restart_stage() -> void:
	Radio.clear()
	get_tree().paused = false
	if get_tree().current_scene == self:
		get_tree().reload_current_scene()


## 현재 국면의 시작 상태로 되돌린다.
func restore_checkpoint() -> void:
	_retries_used += 1
	kit.pool.release_all()
	_anchor.reset_state()
	player.restore_state(_checkpoint, _checkpoint["position"], _checkpoint["yaw"])
	player.input_locked = false
	EventBus.checkpoint_restored.emit(phase_index)
	_enter_intermission(RETRY_DELAY)


func _publish_objective() -> void:
	var detail: String = runner.detail()
	if detail != _last_detail:
		_last_detail = detail
		EventBus.objective_changed.emit(current_phase().objective, detail)
	if runner.has_marker():
		_set_marker(true, runner.marker_position())
	else:
		_set_marker(false, Vector3.ZERO)


func _set_marker(active: bool, marker_position: Vector3) -> void:
	if not active and not _marker_active:
		return
	_marker_active = active
	EventBus.objective_marker_changed.emit(active, marker_position)


func _on_result_accepted() -> void:
	if state == State.FAILED:
		if needs_full_restart:
			restart_stage()
		else:
			restore_checkpoint()
	elif state == State.COMPLETE:
		if stage_data.is_finale:
			leave_to_ending()
		else:
			leave_to_armory()


## 정비 화면으로 나간다(진행 중이면 이번 판의 보상은 사라진다).
func leave_to_armory() -> void:
	Radio.clear()
	get_tree().paused = false
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(ARMORY_SCENE)


## 엔딩 화면으로 넘어간다(마지막 스테이지 클리어).
func leave_to_ending() -> void:
	Radio.clear()
	get_tree().paused = false
	if get_tree().current_scene == self:
		get_tree().change_scene_to_file(ENDING_SCENE)


## 일시정지 메뉴의 "체크포인트에서 다시 시작".
func _on_restart_requested() -> void:
	if state != State.PLAYING and state != State.INTERMISSION:
		return
	if runner != null:
		runner.end()
		runner = null
	kit.director.stop()
	stats.deaths += 1
	Radio.clear()
	if retries_left() == 0:
		needs_full_restart = true
		restart_stage()
		return
	restore_checkpoint()


func _on_player_died() -> void:
	_fail("사망")


func _on_parts_collected(amount: int) -> void:
	stats.parts += amount * stage_data.parts_per_pickup
	EventBus.announcement.emit("부품 확보")


## 아직 줍지 않은 수집품을 맵에 놓는다(위치는 StageExtraData).
func _place_collectibles() -> void:
	var extra: StageExtraData = PlayerProfile.CATALOG.extra(stage_data.id)
	if extra == null:
		return
	var holder: Node3D = Node3D.new()
	holder.name = "Collectibles"
	add_child(holder)
	for collectible: CollectibleData in extra.collectibles:
		if PlayerProfile.has_lore(collectible.id):
			continue
		var pickup: LorePickup = LORE_SCENE.instantiate()
		holder.add_child(pickup)
		pickup.global_position = collectible.position
		pickup.setup(collectible)


func _on_collectible_found(collectible: CollectibleData) -> void:
	if not PlayerProfile.collect_lore(collectible.id):
		return
	stats.collectibles += 1
	stats.credits += PlayerProfile.CATALOG.credits_per_collectible
	EventBus.announcement.emit("%s 확보  ·  %s" % [collectible.kind_name(), collectible.title])


func _on_enemy_died(enemy: Node, info: DamageInfo) -> void:
	if info.source != player:
		return
	stats.kills += 1
	stats.credits += (enemy as Enemy).data.credit_reward
	if info.zone == Hitbox.Zone.HEAD:
		stats.headshot_kills += 1


func _on_weapon_fired() -> void:
	stats.shots_fired += 1


func _on_hit_confirmed(_zone: int, _killed: bool) -> void:
	stats.shots_hit += 1
