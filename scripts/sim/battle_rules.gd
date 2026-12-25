class_name BattleRules
extends Resource
## 유닛 능력치가 아닌, 전투 전체에 쓰는 숫자. 값은 data/battle_rules.tres에 넣는다.

## 왕의 건물 능력치. max_hp가 시작 체력이다
@export var keep: StatBlock
## 왕의 건물 가운데에서 이만큼 안쪽이면 닿은 것으로 본다 (px)
@export var keep_radius: float = 0.0
## 성벽 두께의 절반. 이 안쪽은 성문으로만 지나간다 (px)
@export var wall_half_thickness: float = 0.0
## 성문 너비의 절반 (px)
@export var gate_half_width: float = 0.0
## 기술 사거리가 이 값 이하면 근접 유닛이다 (px)
@export var melee_range: float = 0.0
## 적이 아군을 알아보고 다가가는 거리 (px)
@export var enemy_sight: float = 0.0
## 성문 앞 아군이 제자리에서 이만큼 안에 들어온 적을 막으러 나간다 (px)
@export var guard_range: float = 0.0
## 적이 나타나는 곳의 양옆 여백 (px)
@export var spawn_margin: float = 0.0
## 이 시간(초)이 지나도 안 끝나면 막아내지 못한 것으로 보고 LOSE
@export var max_time: float = 0.0
