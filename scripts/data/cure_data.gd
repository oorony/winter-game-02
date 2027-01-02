class_name CureData
extends Resource
## 아군에게 물약을 던지는 스킬의 숫자. 터지는 순간 SkillData.radius 안에 있던 아군이 그때부터 조금씩 낫고, 그동안 내구력이 오른다.
## 던지기 전의 시간은 SkillData.aim_time, 던진 뒤 서 있는 시간은 rest_time, 날아가는 빠르기는 flight_speed에 적는다.

## 낫는 시간 (초). 그동안 또 맞으면 더해지지 않고 처음부터 다시 센다
@export var time: float = 0.0
## 1초에 낫는 양. 최대 체력의 비율. 이번 전투를 시작할 때의 체력까지만 낫는다
@export_range(0.0, 1.0) var heal_rate: float = 0.0
## 낫는 동안 더해지는 내구력. 0.15 = 15%p. 모두 더해서 DamageCalc.MAX_TOUGHNESS를 넘지 않는다
@export_range(0.0, 1.0) var toughness: float = 0.0
