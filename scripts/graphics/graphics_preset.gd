class_name GraphicsPreset
extends Resource
## 그래픽 프리셋 하나(낮음/중간/높음/최고). 고르면 아래 값이 Settings 의 개별 옵션에 그대로 들어간다.
## data/graphics/preset_*.tres

@export var display_name: String = ""
## 0~3. 그림자 해상도와 부드러움.
@export_range(0, 3) var shadow_quality: int = 1
@export var ssao: bool = true
@export var volumetric_fog: bool = true
## 3D 해상도 배율 (1.0 = 원본).
@export_range(0.5, 1.0) var render_scale: float = 1.0
## 배율이 1보다 낮을 때 FSR 로 키운다.
@export var fsr: bool = false
## 0 = 없음, 1 = FXAA, 2 = TAA.
@export_range(0, 2) var antialiasing: int = 1
## 0~3. SSAO·안개 등 효과의 내부 품질.
@export_range(0, 3) var effect_quality: int = 1
@export var film_grain: bool = true
