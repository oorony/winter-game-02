class_name StatusRules
extends Resource
## 상태 5종의 기준값. 값은 data/status.tres에서 바꾼다. 뜻은 planning.md 7번.

@export_group("온도")
## 온도가 이 값 이상이면 화상
@export var burn_heat: float = 0.0
## 화상일 때 1초에 받는 피해. 방어력으로 줄지 않는다
@export var burn_damage: float = 0.0
## 온도가 이 값 이하면 둔화
@export var slow_heat: float = 0.0
## 둔화일 때 이동 속도 배율
@export var slow_speed_rate: float = 1.0
## 온도가 이 값 이하면 빙결
@export var freeze_heat: float = 0.0
## 처음 얼었을 때의 빙결 시간
@export var freeze_time: float = 0.0
## 이어서 얼 때마다 빙결 시간에 곱하는 배율. 0.5면 절반씩 짧아진다
@export var refreeze_rate: float = 1.0
## 빙결이 풀린 뒤 이 시간 동안 다시 안 얼면 빙결 시간이 처음으로 돌아온다
@export var refreeze_reset_time: float = 0.0
## 빙결이 풀린 뒤의 온도. 다시 얼리려면 냉기를 더 맞혀야 한다
@export var thaw_heat: float = 0.0

@export_group("급격한 온도 변화")
## 이만큼 뜨거울 때 냉기를, 이만큼 차가울 때 화염을 맞으면 균열이 생긴다
@export var thermal_shock_heat: float = 0.0
## 바뀐 온도 1마다 생기는 균열
@export var thermal_shock_crack: float = 0.0

@export_group("젖음")
## 젖음 100일 때 화염으로 오르는 온도가 줄어드는 비율
@export_range(0.0, 1.0) var wet_fire_resist: float = 0.0
## 젖음 100일 때 냉기로 내려가는 온도가 늘어나는 비율
@export var wet_cold_bonus: float = 0.0
## 젖음이 이 값 이상이면 번개가 옆으로 퍼진다
@export var spread_wet: float = 0.0
## 번개가 퍼지는 거리 (px)
@export var spread_radius: float = 0.0
## 번개가 옆으로 퍼지는 최대 수
@export var spread_count: int = 0
## 퍼진 번개의 피해와 상태 배율
@export var spread_rate: float = 0.0

@export_group("균열, 출혈, 충격")
## 균열이 이 값 이상이면 화면에 균열 상태로 알린다. 방어력은 이 값과 상관없이 줄어든다
@export var crack_mark: float = 0.0
## 출혈이 이 값이 되면 지속 피해가 시작되고 0으로 돌아간다
@export var bleed_limit: float = 0.0
@export var bleed_time: float = 0.0
## 출혈일 때 1초에 받는 피해. 방어력으로 줄지 않는다
@export var bleed_damage: float = 0.0
## 충격이 이 값이 되면 기절하고 0으로 돌아간다
@export var stun_limit: float = 0.0
@export var stun_time: float = 0.0

@export_group("1초에 줄어드는 양")
@export var heat_decay: float = 0.0
@export var wet_decay: float = 0.0
@export var crack_decay: float = 0.0
@export var bleed_decay: float = 0.0
@export var shock_decay: float = 0.0
