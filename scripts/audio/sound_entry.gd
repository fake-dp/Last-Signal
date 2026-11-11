class_name SoundEntry
extends Resource
## 소리 하나의 재생 설정. data/audio/sound_bank.tres 안에 들어 있다.

@export var id: StringName = &""
## 여러 개면 재생할 때마다 무작위로 고른다.
@export var streams: Array[AudioStream] = []
@export var bus: StringName = &"UI"
@export var volume_db: float = 0.0
## 재생할 때마다 음높이를 ±이만큼 흔든다(같은 소리가 반복돼도 덜 기계적이게).
@export var pitch_variation: float = 0.0
## 3D 로 재생할 때 들리는 최대 거리(m). 0이면 위치 없는 소리.
@export var max_distance: float = 0.0
## 반복 재생(환경음·음악).
@export var looping: bool = false
