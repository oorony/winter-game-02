class_name MarketRules
extends Resource
## 재료와 아이템을 파는 값. 값은 data/market.tres에서 바꾼다. 규칙은 docs/gold.md

## 나무나 돌을 이만큼 팔면 금화 1. 나무와 돌을 섞어 팔지는 못한다
@export_range(1, 100) var goods_per_gold: int = 1
## 아이템 하나를 팔면 받는 금화
@export var gold_per_item: int = 0
