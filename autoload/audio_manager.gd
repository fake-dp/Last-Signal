extends Node
## 풀링된 3D/2D 효과음 재생. 버스 구성은 default_bus_layout.tres (총성/적/환경/음악/무전/UI).
## 실제 음원은 M5 이후에 들어온다 — stream이 null이면 조용히 무시한다.

const BUS_GUNFIRE: StringName = &"Gunfire"
const BUS_ENEMIES: StringName = &"Enemies"
const BUS_AMBIENT: StringName = &"Ambient"
const BUS_MUSIC: StringName = &"Music"
const BUS_RADIO: StringName = &"Radio"
const BUS_UI: StringName = &"UI"

const _POOL_3D_SIZE: int = 24
const _POOL_2D_SIZE: int = 8

var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_2d: Array[AudioStreamPlayer] = []
var _next_3d: int = 0
var _next_2d: int = 0


func _ready() -> void:
	for i: int in _POOL_3D_SIZE:
		var player_3d: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		add_child(player_3d)
		_pool_3d.append(player_3d)
	for i: int in _POOL_2D_SIZE:
		var player_2d: AudioStreamPlayer = AudioStreamPlayer.new()
		add_child(player_2d)
		_pool_2d.append(player_2d)
	Settings.changed.connect(_on_settings_changed)
	_apply_master_volume()


## 월드 좌표에서 효과음을 재생한다. 풀이 가득 차면 가장 오래된 것을 재사용한다.
func play_3d(stream: AudioStream, position: Vector3, bus: StringName = BUS_GUNFIRE, volume_db: float = 0.0) -> void:
	if stream == null:
		return
	var player: AudioStreamPlayer3D = _pool_3d[_next_3d]
	_next_3d = (_next_3d + 1) % _pool_3d.size()
	player.stream = stream
	player.bus = bus
	player.volume_db = volume_db
	player.global_position = position
	player.play()


## 위치 없는 효과음(UI, 플레이어 자신의 총성 등).
func play_2d(stream: AudioStream, bus: StringName = BUS_UI, volume_db: float = 0.0) -> void:
	if stream == null:
		return
	var player: AudioStreamPlayer = _pool_2d[_next_2d]
	_next_2d = (_next_2d + 1) % _pool_2d.size()
	player.stream = stream
	player.bus = bus
	player.volume_db = volume_db
	player.play()


func _on_settings_changed(key: StringName) -> void:
	if key == &"master_volume":
		_apply_master_volume()


func _apply_master_volume() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Settings.master_volume, 0.0001)))
