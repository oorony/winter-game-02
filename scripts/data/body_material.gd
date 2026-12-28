class_name BodyMaterial
extends Resource
## 몸의 재질. 상태가 얼마나 잘 쌓이는지와 시작 상태를 정한다.
## 배율 1 = 보통, 0 = 전혀 안 쌓임, 2 = 두 배로 쌓임. 출혈과 충격의 배율은 물리 평타의 출혈과 기절 확률에도 곱한다

@export var heat_rate: float = 1.0
@export var wet_rate: float = 1.0
@export var crack_rate: float = 1.0
@export var bleed_rate: float = 1.0
@export var shock_rate: float = 1.0

@export_group("시작 상태")
@export_range(-100.0, 100.0) var start_heat: float = 0.0
@export_range(0.0, 100.0) var start_wet: float = 0.0
