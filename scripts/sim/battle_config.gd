class_name BattleConfig
extends Resource
## 전투 전체에 쓰는 숫자. 값은 data/battle.tres에서 바꾼다.

@export var keep_max_hp: float = 500.0
## 적이 성벽에 붙었을 때 성벽 가운데 선까지의 거리 (px)
@export var wall_contact: float = 30.0
## 성벽 안쪽에서 성벽 가운데 선까지의 거리 (px). 그림의 성벽 밑을 완전히 벗어나는 만큼이다
@export var wall_contact_inside: float = 30.0
## 건물만 노리는 적이 걸어가며 곁의 유닛을 칠 때의 피해 배율
@export var rush_hit_rate: float = 1.0
## 무게가 이만큼 이상 차이 나면 무거운 쪽이 걸어가며 가벼운 상대를 밀친다
@export var shove_gap: int = 0
## 노리던 상대를 이만큼 따라가도 때리지 못하면 가까운 상대로 바꾼다 (초)
@export var chase_limit: float = 0.0
## 싸울 상대가 없어진 아군이 제자리로 돌아가기 전에 기다리는 시간 (초)
@export var return_delay: float = 0.0
## 상대를 고르는 거리 띠의 폭 (px). 다가가 싸우는 유닛은 때리는 사거리 다음부터, 제자리에서 쏘는 유닛은 처음부터 나눈다
@export var chaser_band: float = 80.0
@export var shooter_band: float = 100.0
## 적이 나타날 때 전장 옆 끝에서 떨어지는 거리 (px)
@export var spawn_margin: float = 80.0
## 앞이 막히면 이만큼 꺾어 본다 (도). 앞에서부터 해 보고, 모두 막혔으면 기다린다
@export var detour_angles: Array[float] = []
## 이만큼 안에 있는 동료와 무리를 짓는다 (px). 전장을 이 크기의 칸으로 나눠 옆 칸까지 본다
@export var flock_radius: float = 100.0
## 밀려나는 유닛이 미끄러지는 빠르기 (px/초)
@export var push_speed: float = 0.0
## 이 시간이 지나도 끝나지 않으면 패배 (초). 전투가 끝없이 이어지는 것을 막는다
@export var time_limit: float = 300.0

@export_group("적의 사기")
## 대장이 죽은 곳, 또는 rout_window초 안에 이 반지름 안에서 rout_deaths마리가 죽은 곳의 둘레가 겁을 먹는다 (px)
@export var rout_radius: float = 0.0
@export var rout_window: float = 0.0
@export var rout_deaths: int = 1
## 겁을 먹고 물러나는 시간 (초)
@export var rout_time: float = 0.0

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
