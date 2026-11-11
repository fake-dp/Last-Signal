class_name SoundBank
extends Resource
## 게임의 모든 소리 목록과 믹싱 수치. tools/gen_audio.py 가 음원과 함께 만든다.

@export var entries: Array[SoundEntry] = []

@export_group("환경음")
## 장 번호 → 그 장의 기본 환경음 id.
@export var chapter_ambience: Dictionary = {}
## 어두운(실내·지하) 스테이지의 환경음.
@export var dark_ambience: StringName = &""
## 이 환경음이 깔리는 곳은 실내로 보고 총성·적 소리에 잔향을 건다.
@export var indoor_ambiences: Array[StringName] = []

@export_group("음악")
@export var music_calm: StringName = &""
@export var music_combat: StringName = &""
@export var music_title: StringName = &""
## 평소 ↔ 전투 음악이 섞이는 속도(1/초).
@export var music_fade_speed: float = 0.0
## 평소 음악의 음량 보정(dB).
@export var calm_volume_db: float = 0.0
## 무전 대사가 나오는 동안 음악을 줄이는 양(dB)과 줄어드는 속도(dB/초).
@export var radio_duck_db: float = 0.0
@export var duck_speed: float = 0.0

@export_group("잔향")
@export var reverb_room_size: float = 0.0
@export var reverb_wet: float = 0.0

@export_group("적 · 알림")
## 쫓아오는 적이 울음소리를 내는 간격(초)과, 플레이어에게서 이 거리 안일 때만.
@export var growl_interval_min: float = 0.0
@export var growl_interval_max: float = 0.0
@export var growl_max_distance: float = 0.0
## 발각 알림음이 다시 날 수 있을 때까지(초).
@export var alert_sting_cooldown: float = 0.0
## 착탄음 사이 최소 간격(초) — 산탄이 한꺼번에 울리지 않게.
@export var impact_min_interval: float = 0.0

var _index: Dictionary[StringName, SoundEntry] = {}


func entry(id: StringName) -> SoundEntry:
	if _index.is_empty():
		for item: SoundEntry in entries:
			_index[item.id] = item
	return _index.get(id)


func has(id: StringName) -> bool:
	return entry(id) != null
