extends Node
## 소리 재생과 믹싱. 버스 구성은 default_bus_layout.tres (총성/적/환경/음악/무전/UI), 소리 목록은 data/audio/sound_bank.tres.
## - play(id) / play_at(id, 위치): 뱅크의 소리를 풀링된 재생기로 낸다.
## - 환경음 한 줄 + 음악 두 줄(평소·전투)을 깔고, 전투 여부에 따라 섞는다. 무전이 나오면 음악을 줄인다.
## - 게임 사건(EventBus)에 맞는 소리는 여기서 낸다 — 각 시스템은 소리를 몰라도 된다.

const BANK: SoundBank = preload("res://data/audio/sound_bank.tres")

const BUS_GUNFIRE: StringName = &"Gunfire"
const BUS_ENEMIES: StringName = &"Enemies"
const BUS_AMBIENT: StringName = &"Ambient"
const BUS_MUSIC: StringName = &"Music"
const BUS_RADIO: StringName = &"Radio"
const BUS_UI: StringName = &"UI"
## 설정 키 → 버스.
const VOLUME_KEYS: Dictionary[StringName, StringName] = {
	&"volume_gunfire": BUS_GUNFIRE, &"volume_enemies": BUS_ENEMIES, &"volume_ambient": BUS_AMBIENT,
	&"volume_music": BUS_MUSIC, &"volume_radio": BUS_RADIO, &"volume_ui": BUS_UI,
}
## 잔향을 거는 버스.
const REVERB_BUSES: Array[StringName] = [BUS_GUNFIRE, BUS_ENEMIES]

const _POOL_3D_SIZE: int = 24
const _POOL_2D_SIZE: int = 12

## 지금 깔린 환경음 id(없으면 빈 이름)와 전투 음악 여부.
var ambience: StringName = &""
var combat: bool = false
## 실내 잔향이 켜져 있는가.
var indoor: bool = false
## 마지막으로 낸 소리(테스트·디버그용)와 낸 횟수.
var last_played: StringName = &""
var play_counts: Dictionary[StringName, int] = {}

var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _next_3d: int = 0
var _next_2d: int = 0
var _ambience_player: AudioStreamPlayer
var _calm_player: AudioStreamPlayer
var _combat_player: AudioStreamPlayer
## 0 = 평소 음악만, 1 = 전투 음악만.
var _combat_mix: float = 0.0
var _duck_db: float = 0.0
var _radio_active: bool = false
var _alert_cooldown: float = 0.0
var _impact_cooldown: float = 0.0
var _boss_active: bool = false
var _wave_active: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in _POOL_3D_SIZE:
		var player_3d: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		add_child(player_3d)
		_pool_3d.append(player_3d)
	for i: int in _POOL_2D_SIZE:
		var player_2d: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(player_2d)
		_pool_2d.append(player_2d)
	_ambience_player = _make_loop_player(BUS_AMBIENT)
	_calm_player = _make_loop_player(BUS_MUSIC)
	_combat_player = _make_loop_player(BUS_MUSIC)
	for bus: StringName in REVERB_BUSES:
		var reverb: AudioEffectReverb = AudioEffectReverb.new()
		reverb.room_size = BANK.reverb_room_size
		reverb.wet = BANK.reverb_wet
		var index: int = AudioServer.get_bus_index(bus)
		AudioServer.add_bus_effect(index, reverb)
		AudioServer.set_bus_effect_enabled(index, AudioServer.get_bus_effect_count(index) - 1, false)
	Settings.changed.connect(_on_settings_changed)
	_apply_volumes()
	_connect_events()


# ---------- 재생 ----------

## 위치 없는 소리(UI, 플레이어 자신의 소리).
func play(id: StringName) -> void:
	var entry: SoundEntry = BANK.entry(id)
	if entry == null or entry.streams.is_empty():
		return
	_count(id)
	var player: AudioStreamPlayer = _pool_2d[_next_2d]
	_next_2d = (_next_2d + 1) % _pool_2d.size()
	player.stream = entry.streams[randi() % entry.streams.size()]
	player.bus = entry.bus
	player.volume_db = entry.volume_db
	player.pitch_scale = 1.0 + randf_range(-entry.pitch_variation, entry.pitch_variation)
	player.play()


## 월드의 한 지점에서 나는 소리. 거리 설정이 없는 소리는 위치 없이 낸다.
func play_at(id: StringName, position: Vector3) -> void:
	var entry: SoundEntry = BANK.entry(id)
	if entry == null or entry.streams.is_empty():
		return
	if entry.max_distance <= 0.0:
		play(id)
		return
	_count(id)
	var player: AudioStreamPlayer3D = _pool_3d[_next_3d]
	_next_3d = (_next_3d + 1) % _pool_3d.size()
	player.stream = entry.streams[randi() % entry.streams.size()]
	player.bus = entry.bus
	player.volume_db = entry.volume_db
	player.max_distance = entry.max_distance
	player.unit_size = entry.max_distance * 0.25
	player.pitch_scale = 1.0 + randf_range(-entry.pitch_variation, entry.pitch_variation)
	player.global_position = position
	player.play()


## 음원을 직접 주는 재생(무기 데이터의 발사음 등).
func play_3d(stream: AudioStream, position: Vector3, bus: StringName = BUS_GUNFIRE, volume_db: float = 0.0) -> void:
	if stream == null:
		return
	var player: AudioStreamPlayer3D = _pool_3d[_next_3d]
	_next_3d = (_next_3d + 1) % _pool_3d.size()
	player.stream = stream
	player.bus = bus
	player.volume_db = volume_db
	player.pitch_scale = 1.0
	player.global_position = position
	player.play()


func play_2d(stream: AudioStream, bus: StringName = BUS_UI, volume_db: float = 0.0) -> void:
	if stream == null:
		return
	var player: AudioStreamPlayer = _pool_2d[_next_2d]
	_next_2d = (_next_2d + 1) % _pool_2d.size()
	player.stream = stream
	player.bus = bus
	player.volume_db = volume_db
	player.pitch_scale = 1.0
	player.play()


func times_played(id: StringName) -> int:
	return play_counts.get(id, 0)


# ---------- 환경음 · 음악 ----------

## 스테이지에 들어갈 때: 환경음과 음악을 깔고, 실내면 잔향을 켠다.
func enter_stage(stage: StageData) -> void:
	var id: StringName = stage.ambience
	if id == &"":
		id = BANK.dark_ambience if stage.dark else StringName(BANK.chapter_ambience.get(stage.chapter, &""))
	set_ambience(id)
	set_music(BANK.music_calm, BANK.music_combat)
	_wave_active = false
	_boss_active = false
	_update_combat()


## 메뉴(타이틀·정비·엔딩)에 들어갈 때: 환경음을 끄고 지정한 음악만 깐다.
func enter_menu(music: StringName) -> void:
	set_ambience(&"")
	set_music(music, &"")
	_wave_active = false
	_boss_active = false
	_update_combat()


func set_ambience(id: StringName) -> void:
	ambience = id
	indoor = BANK.indoor_ambiences.has(id)
	for bus: StringName in REVERB_BUSES:
		var index: int = AudioServer.get_bus_index(bus)
		AudioServer.set_bus_effect_enabled(index, AudioServer.get_bus_effect_count(index) - 1, indoor)
	_start_loop(_ambience_player, id)


func set_music(calm_id: StringName, combat_id: StringName) -> void:
	_start_loop(_calm_player, calm_id)
	_start_loop(_combat_player, combat_id)
	_apply_music_mix()


func music_playing(id: StringName) -> bool:
	var entry: SoundEntry = BANK.entry(id)
	if entry == null:
		return false
	for player: AudioStreamPlayer in [_calm_player, _combat_player]:
		if player.playing and player.stream == entry.streams[0]:
			return true
	return false


func _process(delta: float) -> void:
	_alert_cooldown = maxf(_alert_cooldown - delta, 0.0)
	_impact_cooldown = maxf(_impact_cooldown - delta, 0.0)
	var target_mix: float = 1.0 if combat and _combat_player.stream != null else 0.0
	var target_duck: float = BANK.radio_duck_db if _radio_active else 0.0
	if is_equal_approx(_combat_mix, target_mix) and is_equal_approx(_duck_db, target_duck):
		return
	_combat_mix = move_toward(_combat_mix, target_mix, BANK.music_fade_speed * delta)
	_duck_db = move_toward(_duck_db, target_duck, BANK.duck_speed * delta)
	_apply_music_mix()


func _apply_music_mix() -> void:
	_calm_player.volume_db = _loop_volume(_calm_player) + BANK.calm_volume_db + linear_to_db(maxf(1.0 - _combat_mix, 0.0001)) + _duck_db
	_combat_player.volume_db = _loop_volume(_combat_player) + linear_to_db(maxf(_combat_mix, 0.0001)) + _duck_db


func _loop_volume(player: AudioStreamPlayer) -> float:
	return float(player.get_meta(&"base_db", 0.0))


func _make_loop_player(bus: StringName) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


func _start_loop(player: AudioStreamPlayer, id: StringName) -> void:
	var entry: SoundEntry = BANK.entry(id)
	if entry == null or entry.streams.is_empty():
		player.stop()
		player.stream = null
		return
	var stream: AudioStream = entry.streams[0]
	if stream is AudioStreamWAV:
		# 임포트 설정에 기대지 않고 여기서 반복 구간을 잡는다.
		var wav: AudioStreamWAV = stream
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	player.set_meta(&"base_db", entry.volume_db)
	if player.stream == stream and player.playing:
		return
	player.stream = stream
	player.volume_db = entry.volume_db
	player.play()


func _update_combat() -> void:
	combat = _wave_active or _boss_active


# ---------- 설정 ----------

func _on_settings_changed(key: StringName) -> void:
	if key == &"master_volume" or VOLUME_KEYS.has(key):
		_apply_volumes()


func _apply_volumes() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.master_volume, 0.0001)))
	for key: StringName in VOLUME_KEYS:
		var index: int = AudioServer.get_bus_index(VOLUME_KEYS[key])
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(float(Settings.get(key)), 0.0001)))


# ---------- 게임 사건 → 소리 ----------

func _connect_events() -> void:
	EventBus.bullet_impact.connect(_on_bullet_impact)
	EventBus.hit_confirmed.connect(_on_hit_confirmed)
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.enemy_alerted.connect(_on_enemy_alerted)
	EventBus.player_damaged.connect(func(_info: DamageInfo) -> void: play(&"player_hurt"))
	EventBus.search_item_collected.connect(func(_item: Node) -> void: play(&"pickup"))
	EventBus.parts_collected.connect(func(_amount: int) -> void: play(&"pickup"))
	EventBus.collectible_found.connect(func(_collectible: CollectibleData) -> void: play(&"pickup"))
	EventBus.phase_completed.connect(_on_phase_completed)
	EventBus.stage_completed.connect(_on_stage_completed)
	EventBus.stage_failed.connect(_on_stage_failed)
	EventBus.checkpoint_restored.connect(_on_checkpoint_restored)
	EventBus.radio_line_changed.connect(_on_radio_line_changed)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.wave_cleared.connect(_on_wave_cleared)
	EventBus.boss_health_changed.connect(_on_boss_health_changed)
	EventBus.boss_phase_changed.connect(func(_phase: int) -> void: play(&"boss_roar"))
	EventBus.boss_defeated.connect(_on_boss_defeated)


func _count(id: StringName) -> void:
	last_played = id
	play_counts[id] = int(play_counts.get(id, 0)) + 1


func _on_bullet_impact(position: Vector3, _normal: Vector3, surface: StringName) -> void:
	if _impact_cooldown > 0.0:
		return
	_impact_cooldown = BANK.impact_min_interval
	play_at(&"impact_flesh" if surface == &"flesh" else &"impact_default", position)


func _on_hit_confirmed(_zone: int, killed: bool) -> void:
	play(&"kill_tick" if killed else &"hit_tick")


func _on_enemy_died(enemy: Node, _info: DamageInfo) -> void:
	_play_enemy_sound(enemy, "death")


func _on_enemy_alerted(enemy: Node) -> void:
	_play_enemy_sound(enemy, "growl")
	if _alert_cooldown <= 0.0:
		_alert_cooldown = BANK.alert_sting_cooldown
		play(&"alert_sting")


## 적의 종류별 소리(EnemyData.sound_set + "_" + 종류)를 그 적의 자리에서 낸다.
func _play_enemy_sound(enemy: Node, kind: String) -> void:
	var data: Resource = enemy.get(&"data") as Resource
	if data == null or not (enemy is Node3D):
		return
	play_at(StringName("%s_%s" % [data.get(&"sound_set"), kind]), (enemy as Node3D).global_position)


func _on_phase_completed(_index: int, _total: int, _phase: PhaseData) -> void:
	play(&"objective_done")
	_wave_active = false
	_boss_active = false
	_update_combat()


func _on_stage_completed(_stats: StageStats) -> void:
	play(&"stage_clear")
	_wave_active = false
	_boss_active = false
	_update_combat()


func _on_stage_failed(_reason: String) -> void:
	play(&"stage_fail")
	_wave_active = false
	_boss_active = false
	_update_combat()


func _on_checkpoint_restored(_phase_index: int) -> void:
	_wave_active = false
	_boss_active = false
	_update_combat()


func _on_radio_line_changed(_speaker: String, text: String) -> void:
	_radio_active = text != ""
	if _radio_active:
		play(&"radio_static")


func _on_wave_started(_index: int, _total: int) -> void:
	_wave_active = true
	_update_combat()


func _on_wave_cleared(_index: int, _total: int) -> void:
	_wave_active = false
	_update_combat()


func _on_boss_health_changed(_boss_name: String, current: float, _maximum: float) -> void:
	_boss_active = current > 0.0
	_update_combat()


func _on_boss_defeated() -> void:
	_boss_active = false
	_update_combat()
