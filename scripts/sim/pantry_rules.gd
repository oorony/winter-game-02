class_name PantryRules
extends Resource
## 식량 창고에 쓰는 숫자. 값은 data/pantry.tres에서 바꾼다. 규칙은 docs/food.md

## 금화 1로 사는 식량. 팔 때의 값은 VillageRules.food_per_gold
@export var food_bought_per_gold: int = 0
