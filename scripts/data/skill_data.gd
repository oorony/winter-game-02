class_name SkillData
extends Resource
## 기술 하나 = 피해 + 모양 + 바꾸는 상태. 새 기술은 이 파일을 .tres로 추가해서 만든다.

@export var id: StringName
@export var display_name: String = ""
## 능력치 창에 보일 한두 줄 설명. 비우면 적지 않는다
@export_multiline var description: String = ""
@export var damage_kind: Combat.DamageKind = Combat.DamageKind.PHYSICAL
@export var phys_type: Combat.PhysType = Combat.PhysType.SLASH
@export var school: Combat.School = Combat.School.NONE
@export var form: Combat.Form = Combat.Form.SINGLE
## 기술계수. AD나 AP에 곱한다
@export var coefficient: float = 1.0
## 다시 쓰기까지 걸리는 시간 (초)
@export var cooldown: float = 1.0
## 몸 바깥끼리 이만큼 떨어져 있어도 닿는다 (px)
@export var attack_range: float = 40.0
## 이보다 가까운 상대는 노리지 못한다 (px). 범위 공격에 휩쓸리는 것은 막지 않는다. 방어시설에만 쓴다
@export var min_range: float = 0.0
## 날아가는 빠르기 (1초에 px). 상대에게 닿을 때 피해와 상태가 들어간다. 0이면 날아가지 않고 바로 맞는다
@export var flight_speed: float = 0.0
## AREA, FIELD의 반지름. CHAIN은 다음 상대로 옮겨 갈 수 있는 거리, LINE은 줄의 가운데에서 옆까지의 폭 (px)
@export var radius: float = 0.0
## CHAIN이 첫 상대 다음으로 옮겨 가는 횟수
@export var chain_count: int = 0
## CHAIN이 한 번 옮겨 갈 때마다 남는 세기 (피해와 상태 모두)
@export_range(0.0, 1.0) var chain_rate: float = 1.0
## NEAREST가 한 번에 맞히는 상대의 수
@export var target_count: int = 1
## LINE이 맞히는 상대의 최대 수. 노린 상대와, 나와 가까운 순서로 나머지. 0이면 줄에 있는 모두
@export var line_limit: int = 0
## 노리던 상대 대신, 사거리 안에서 체력이 가장 많은 상대를 맞힌다. 스킬에만 쓴다
@export var aims_at_toughest: bool = false
## 상대의 남은 방어력을 이 비율만큼 무시한다. 방어관통력과 균열로 먼저 깎은 뒤에 센다
@export_range(0.0, 1.0) var armor_ignore: float = 0.0
## 한 번 쓰면 이만큼 이어서 친다. 스킬에만 쓴다
@export var shots: int = 1
## 이어서 칠 때 사이의 시간 (초)
@export var shot_gap: float = 0.0
## 첫 번을 치기 전에 조준하는 시간 (초). 0이면 바로 친다. 스킬에만 쓴다
@export var aim_time: float = 0.0
## 마지막 한 번을 친 뒤 제자리에 서서 자세를 거두는 시간 (초). aim_time이 있는 스킬과 도발, 물약에만 쓴다
@export var rest_time: float = 0.0
## 도발: 0보다 크면 상대를 치는 대신, attack_range 안의 적이 이만큼 나를 때리게 한다 (초). 스킬에만 쓴다
@export var taunt_time: float = 0.0
## 약점: 상대가 이만큼 동안, 맞을 때마다 피해를 이만큼 더 받는다 (초, 비율). 화상과 출혈의 피해는 그대로다. 다시 맞으면 시간만 새로 센다
@export var weak_time: float = 0.0
@export_range(0.0, 1.0) var weak_rate: float = 0.0
## 공중의 상대를 이만큼 동안 땅에 떨어뜨린다 (초). 땅에서는 걷고 싸운다
@export var fall_time: float = 0.0
## 맞은 상대를 뒤로 민다. 무게가 1인 상대가 밀리는 거리이고, 무거우면 무게로 나눈 만큼만 밀린다 (px)
@export var push: float = 0.0
## 새를 날려 보내는 스킬이면 그 숫자. 사거리와 상관없이 전장 전체에서 노릴 적을 고른다. 스킬에만 쓴다
@export var bird: BirdData
## 아군에게 물약을 던지는 스킬이면 그 숫자. 상대를 치지 않는다. 스킬에만 쓴다
@export var cure: CureData

@export_group("상태 변화")
## 화염은 양수, 냉기는 음수
@export_range(-100.0, 100.0) var heat: float = 0.0
@export_range(0.0, 100.0) var wet: float = 0.0
@export_range(0.0, 100.0) var crack: float = 0.0
## 맞힐 때마다 출혈을 일으킬 확률 (%). 쌓이지 않는다
@export_range(0.0, 100.0) var bleed: float = 0.0
## 맞힐 때마다 기절시킬 확률 (%). 충격을 쌓지 않고 바로 터진다
@export_range(0.0, 100.0) var stun: float = 0.0
@export_range(0.0, 100.0) var shock: float = 0.0


## 상대를 치는 기술인지. 도발과 아군에게 던지는 물약은 피해를 주지 않아서 위력과 유형이 없다
func deals_damage() -> bool:
	return taunt_time <= 0.0 and cure == null
