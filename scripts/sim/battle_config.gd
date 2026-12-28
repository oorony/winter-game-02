class_name BattleConfig
extends Resource
## 전투 전체에 쓰는 숫자. 값은 data/battle.tres에서 바꾼다.

@export var keep_max_hp: float = 500.0
## 적의 발끝이 왕의 건물 가운데에서 이만큼 안에 오면 공격할 수 있다 (px)
@export var keep_radius: float = 110.0
## 적이 성벽에 붙었을 때 성벽 가운데 선까지의 거리 (px)
@export var wall_contact: float = 30.0
## 건물만 노리는 적이 걸어가며 곁의 유닛을 칠 때의 피해 배율
@export var rush_hit_rate: float = 1.0
## 무게가 이만큼 이상 차이 나면 무거운 쪽이 걸어가며 가벼운 상대를 밀친다
@export var shove_gap: int = 0
## 노리던 상대를 이만큼 따라가도 때리지 못하면 가까운 상대로 바꾼다 (초)
@export var chase_limit: float = 0.0
## 성문 앞과 왕의 건물 앞 유닛이 제자리에서 이만큼 안에 온 적에게만 달려 나간다 (px)
@export var guard_radius: float = 250.0
## 적이 나타날 때 전장 옆 끝에서 떨어지는 거리 (px)
@export var spawn_margin: float = 80.0
## 앞이 막히면 이만큼 꺾어 본다 (도). 앞에서부터 해 보고, 모두 막혔으면 기다린다
@export var detour_angles: Array[float] = []
## 이 시간이 지나도 끝나지 않으면 패배 (초). 전투가 끝없이 이어지는 것을 막는다
@export var time_limit: float = 300.0

@export_group("마나")
## 평타를 한 번 칠 때 차는 양
@export var mana_per_attack: float = 0.0
## 한 대 맞을 때 차는 양
@export var mana_per_hit: float = 0.0

@export_group("부서지는 성벽")
@export var wall_cell_hp: float = 100.0
## 성문 3칸이 함께 쓰는 체력. 일반 칸 하나의 몇 배인지
@export var gate_hp_rate: float = 1.0
## 부서진 일반 칸을 지나는 동안의 빠르기 배율. 부서진 성문은 느려지지 않는다
@export var hole_speed_rate: float = 1.0
## 칸의 양 끝에서 이만큼 안쪽으로 지나간다 (px)
@export var gap_margin: float = 0.0

@export_group("무너진 칸 위의 유닛")
## 체력이 이 비율 이하면 죽는다
@export_range(0.0, 1.0) var fall_death_hp: float = 0.0
## 체력이 넉넉해도 죽을 확률
@export_range(0.0, 1.0) var fall_death_chance: float = 0.0
## 살아서 떨어졌을 때 남는 체력의 비율
@export_range(0.0, 1.0) var fall_hp_min: float = 1.0
@export_range(0.0, 1.0) var fall_hp_max: float = 1.0
