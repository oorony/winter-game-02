class_name CensusRules
extends Resource
## 세금에 쓰는 숫자. 값은 data/census.tres에서 바꾼다. 인구가 느는 비율은 VillageRules에 있다. 규칙은 docs/gold.md

## 하루에 금화 1을 내는 인구. 모자라면 날마다 쌓여서, 100이면 50명은 이틀에 금화 1
@export_range(1, 1000) var people_per_gold: int = 1
