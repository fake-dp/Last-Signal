class_name FlickerData
extends Resource
## 깜빡이는 조명(불·비상등) 수치. data/graphics/flicker_*.tres

@export var color: Color = Color.WHITE
@export var energy: float = 0.0
@export var light_range: float = 0.0
## 밝기가 흔들리는 폭(0~1)과 속도.
@export_range(0.0, 1.0) var flicker_amount: float = 0.0
@export var flicker_speed: float = 0.0
## 카메라에서 이 거리(m)부터 흐려지기 시작해 fade_length 만큼 더 가면 꺼진다(먼 조명 비용 절감). 0이면 끄지 않는다.
@export var fade_begin: float = 0.0
@export var fade_length: float = 0.0
## true 면 불처럼 불규칙하게, false 면 비상등처럼 일정하게 맥동한다.
@export var irregular: bool = true
