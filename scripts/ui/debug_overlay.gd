class_name DebugOverlay
extends CanvasLayer
## 성능 표시(F3): FPS, 프레임 시간, 드로우콜, 삼각형, 활성 적 수, 비디오 메모리.

## 갱신 간격(초).
@export var interval: float = 0.25

var _timer: float = 0.0
var _label: Label


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(56.0, 200.0)
	_label.add_theme_font_override(&"font", MenuBuilder.THEME.default_font)
	_label.add_theme_font_size_override(&"font_size", 16)
	_label.add_theme_color_override(&"font_color", Color(0.92, 0.94, 0.94, 0.9))
	_label.add_theme_color_override(&"font_shadow_color", Color(0.0, 0.0, 0.0, 0.7))
	add_child(_label)
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_overlay"):
		visible = not visible
		_timer = 0.0


func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = interval
	_label.text = report()


func report() -> String:
	var fps: float = Engine.get_frames_per_second()
	return "FPS %d   (%.1f ms)\n드로우콜 %d\n삼각형 %d\n활성 적 %d\n비디오 메모리 %d MB\n3D 해상도 배율 %.2f" % [
		roundi(fps), 1000.0 / maxf(fps, 1.0),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)),
		get_tree().get_nodes_in_group(Enemy.ACTIVE_GROUP).size(),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024 * 1024),
		get_tree().root.scaling_3d_scale]
