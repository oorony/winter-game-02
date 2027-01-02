class_name BirdData
extends Resource
## 새를 날려 보내는 스킬의 숫자. 새는 체력이 가장 낮은 적에게 내리꽂히고, 그 적이 쓰러지면 다시 날아올라 되풀이한다.
## 돌아오면 내리꽂은 만큼 주인의 평타가 강해진다.

## 한 번 내리꽂을 때마다, 다음 번에 남는 피해의 비율. 횟수에는 한도가 없다
@export_range(0.0, 1.0) var redive_rate: float = 0.8
## 강해진 평타. 내리꽂은 수만큼 평타 대신 나간다
@export var charged: SkillData
## 강해진 평타를 치면 상대의 오른쪽 뒤로 돌아간다. 상대에게서 오른쪽과 뒤로 이만큼 떨어진 곳에 선다 (px)
@export var sidestep: float = 38.0

@export_group("시간 (초)")
## 곧게 솟구치기
@export var climb_time: float = 0.6
## 꼭대기에서 노릴 적을 고르기
@export var hover_time: float = 0.25
## 내리꽂기
@export var dive_time: float = 0.35
## 맞힌 자리에 머무는 시간
@export var hit_time: float = 0.05
## 적이 쓰러졌을 때, 포물선으로 다시 꼭대기까지 오르기
@export var rise_time: float = 0.6
## 적이 쓰러지지 않았을 때, 중간까지 지나가며 오르기
@export var pass_time: float = 0.4
## 주인에게 돌아오기
@export var home_time: float = 0.8
## 돌아온 새에게서 힘을 받느라 주인이 서 있는 시간
@export var charge_time: float = 0.6
## 강해진 평타를 크게 휘두르는 시간. 이동안은 새가 어깨에 붙어 있어서 날아가지 않는다
@export var swing_time: float = 0.8
