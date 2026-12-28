class_name HospitalRules
extends Resource
## 병원의 숫자. 값은 data/hospital.tres에서 바꾼다. 규칙은 docs/hospital.md

@export var beds: int = 0
## 누운 유닛이 하루에 낫는 최대 체력의 비율. 누워 있지 않으면 GrowthRules.daily_heal
@export var daily_heal: float = 0.0
## 의사가 앉아 있으면 더 낫는 비율
@export var doctor_heal: float = 0.0
