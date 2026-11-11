class_name MenuBuilder
extends RefCounted
## 메뉴 화면(정비·일시정지·설정)을 코드로 조립할 때 쓰는 공통 부품. 모양은 scenes/ui/menu_theme.tres.

const THEME: Theme = preload("res://scenes/ui/menu_theme.tres")
const BOLD: FontFile = preload("res://assets/fonts/Pretendard-SemiBold.ttf")
const ACCENT: Color = Color(1.0, 0.45, 0.1)
const TEXT: Color = Color(0.92, 0.94, 0.94)
const DIM: Color = Color(0.92, 0.94, 0.94, 0.6)


static func label(text: String, size: int = 20, color: Color = TEXT, bold: bool = false) -> Label:
	var node: Label = Label.new()
	node.text = text
	node.add_theme_font_size_override(&"font_size", size)
	node.add_theme_color_override(&"font_color", color)
	if bold:
		node.add_theme_font_override(&"font", BOLD)
	return node


static func button(text: String, on_pressed: Callable) -> Button:
	var node: Button = Button.new()
	node.text = text
	node.pressed.connect(on_pressed)
	node.pressed.connect(AudioManager.play.bind(&"ui_click"))
	return node


static func rule() -> ColorRect:
	var node: ColorRect = ColorRect.new()
	node.custom_minimum_size = Vector2(0.0, 1.0)
	node.color = Color(0.92, 0.94, 0.94, 0.3)
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func spacer(width: float = 0.0, height: float = 0.0) -> Control:
	var node: Control = Control.new()
	node.custom_minimum_size = Vector2(width, height)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL if width == 0.0 and height == 0.0 else Control.SIZE_FILL
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


static func vbox(separation: int = 10) -> VBoxContainer:
	var node: VBoxContainer = VBoxContainer.new()
	node.add_theme_constant_override(&"separation", separation)
	return node


static func hbox(separation: int = 10) -> HBoxContainer:
	var node: HBoxContainer = HBoxContainer.new()
	node.add_theme_constant_override(&"separation", separation)
	return node


## 화면 전체를 덮는 어두운 배경.
static func backdrop(alpha: float) -> ColorRect:
	var node: ColorRect = ColorRect.new()
	node.color = Color(0.03, 0.04, 0.05, alpha)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return node
