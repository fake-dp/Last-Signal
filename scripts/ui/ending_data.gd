class_name EndingData
extends Resource
## 엔딩 화면에 차례로 띄우는 글. data/story/ending.tres

@export var title: String = ""
## 한 화면에 한 장씩. Enter 로 넘긴다.
@export_multiline var pages: Array[String] = []
## 마지막 장 아래에 붙는 제작 정보.
@export_multiline var credits: String = ""
## 장이 바뀔 때 글이 떠오르는 시간(초).
@export var fade_time: float = 0.0
## 떠오른 직후 실수로 넘기지 않게 입력을 받지 않는 시간(초).
@export var input_delay: float = 0.0
