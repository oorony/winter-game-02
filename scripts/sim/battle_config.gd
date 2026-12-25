class_name BattleConfig
extends Resource
## 전투 전체에 쓰는 숫자. 값은 data/battle.tres에서 바꾼다.

@export var keep_max_hp: float = 500.0
## 적의 발끝이 왕의 건물 가운데에서 이만큼 안에 오면 공격할 수 있다 (px)
@export var keep_radius: float = 110.0
## 적이 성벽에 붙었을 때 성벽 가운데 선까지의 거리 (px)
@export var wall_contact: float = 30.0
## 성문으로 지나갈 수 있는 폭 (px)
@export var gate_width: float = 200.0
## 적이 이만큼 안에 있는 성문 앞 유닛에게 달려든다. 성문 앞에서 막아설 수 있는 이유 (px)
@export var enemy_sight: float = 180.0
## 성문 앞 유닛이 제자리에서 이만큼 안에 온 적에게만 달려 나간다 (px)
@export var guard_radius: float = 250.0
## 적이 나타날 때 전장 옆 끝에서 떨어지는 거리 (px)
@export var spawn_margin: float = 80.0
## 이 시간이 지나도 끝나지 않으면 패배 (초). 전투가 끝없이 이어지는 것을 막는다
@export var time_limit: float = 300.0
