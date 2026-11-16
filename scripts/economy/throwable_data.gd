class_name ThrowableData
extends Resource
## 투척물 수치. data/throwables/*.tres

@export var id: StringName = &""
@export var display_name: String = ""
## 스테이지 시작 시 가지고 있는 개수와 최대 소지 수.
@export var start_count: int = 0
@export var max_count: int = 0

@export_group("던지기")
## 던지는 속도(m/s)와 위쪽으로 더해지는 속도.
@export var throw_speed: float = 0.0
@export var throw_lift: float = 0.0
## 던진 뒤 다음에 던질 수 있을 때까지(초).
@export var cooldown: float = 0.0
## 터질 때까지(초). detonate_on_impact 면 무엇이든 닿는 순간 터진다.
@export var fuse_time: float = 0.0
@export var detonate_on_impact: bool = false

@export_group("폭발")
## 중심 피해와 반경 끝 피해.
@export var damage: float = 0.0
@export var edge_damage: float = 0.0
@export var radius: float = 0.0
## 던진 사람이 받는 피해 배율.
@export var self_damage_multiplier: float = 0.0
## 터질 때의 소리 id(SoundBank).
@export var sound: StringName = &"explosion"
## AI가 듣는 소리 크기(m).
@export var noise_radius: float = 0.0

@export_group("불길")
## 0보다 크면 터진 자리에 불길이 남는다(초).
@export var burn_duration: float = 0.0
@export var burn_radius: float = 0.0
## 불길 피해 간격(초)과 한 번의 피해.
@export var burn_tick: float = 0.0
@export var burn_damage: float = 0.0

@export_group("표시")
@export var color: Color = Color.GRAY
@export var effect_color: Color = Color.ORANGE
## 폭발 섬광이 보이는 시간(초).
@export var flash_time: float = 0.0
