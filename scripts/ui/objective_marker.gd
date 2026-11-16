class_name ObjectiveMarker
extends Control
## 목표 위치 표시: 화면에 마름모와 거리. 화면 밖이면 가장자리에 붙는다.
## 그레이박스에는 조명·색 안내가 없어 기본으로 켜 둔다. Settings.objective_markers 로 끌 수 있다.

@export var color: Color = Color(1.0, 0.45, 0.1, 0.95)
@export var diamond_size: float = 9.0
@export var edge_margin: float = 80.0
## 거리 문구 갱신 간격(초).
@export var text_interval: float = 0.25

var _active: bool = false
var _target: Vector3 = Vector3.ZERO
var _text_timer: float = 0.0

@onready var _distance: Label = $Distance


func _ready() -> void:
	color = Settings.accent_color(color.a)
	Settings.changed.connect(_on_accent_setting_changed)
	visible = false
	EventBus.objective_marker_changed.connect(_on_marker_changed)


func _process(delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if not _active or camera == null or not Settings.objective_markers:
		visible = false
		return
	# 카메라 평면 위(바로 발밑 등)에 있으면 화면 좌표를 구할 수 없다.
	var depth: float = (camera.global_transform.affine_inverse() * _target).z
	if absf(depth) < 0.05:
		visible = false
		return
	visible = true
	var view: Vector2 = get_viewport_rect().size
	var center: Vector2 = view * 0.5
	var screen: Vector2 = camera.unproject_position(_target)
	if depth > 0.0:
		# 뒤에 있으면 반대쪽 가장자리로 밀어낸다.
		screen = center + (center - screen).normalized() * view.length()
	var limit: Vector2 = center - Vector2(edge_margin, edge_margin)
	var offset: Vector2 = screen - center
	var scale_down: float = maxf(maxf(absf(offset.x) / limit.x, absf(offset.y) / limit.y), 1.0)
	position = center + offset / scale_down

	_text_timer -= delta
	if _text_timer <= 0.0:
		_text_timer = text_interval
		_distance.text = "%dm" % roundi(camera.global_position.distance_to(_target))


func _draw() -> void:
	var points: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, -diamond_size), Vector2(diamond_size, 0.0), Vector2(0.0, diamond_size), Vector2(-diamond_size, 0.0), Vector2(0.0, -diamond_size)])
	draw_polyline(points, color, 2.0, true)


func _on_marker_changed(active: bool, target: Vector3) -> void:
	_active = active
	_target = target
	_text_timer = 0.0


func _on_accent_setting_changed(key: StringName) -> void:
	if key == &"hud_accent":
		color = Settings.accent_color(color.a)
		queue_redraw()
