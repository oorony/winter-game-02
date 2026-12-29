class_name Battlefield
extends Node2D
## 전투와 배치의 바탕. 마을과 같은 그림을 같은 자리에 깐다. 단위는 마을의 자리(px)이고, 전투의 좌표는 FieldSpot으로 바꾼다.
## 유닛이 성벽의 뒤와 앞에 설 수 있게 여러 층(z_index)으로 나눈다:
##   0 땅 / 1 성벽 밖의 유닛(BattleView) / 2 정면 성벽 / 3 밭, 집, 건물, 그 위에 본성 뒤의 유닛(BattleView)
##   / 4 본성 덮개, 그 위에 나머지 유닛과 표시, 배치 칸
## 망루, 농부, 주민은 병사를 가리지 않게 그리지 않는다.

const GROUND: Texture2D = preload("res://assets/art/town/ground.png")
## 정면 성벽이 없을 때의 땅
const WALL_GROUND: Texture2D = preload("res://assets/art/town/wall_ground.png")

@export var cover: WallCover
@export var fields: FieldMap
@export var shadows: TownArt
@export var things: TownArt
@export var keep: KeepCover

## 지금 그려 둔 건물의 자리, 짓는 중인 건물, 마지막 밭의 아래쪽 끝
var _drawn: Array = []


## 마을에 서 있는 건물의 자리와 그 가운데 짓는 중인 것
func show_town(spots: Dictionary[StringName, Vector2], sites: Array[StringName], village: Village) -> void:
	fields.show_village(village)
	var bottom: float = FieldMap.bottom_of(FieldMap.shown_count(village))
	if [spots, sites, bottom] == _drawn:
		return
	_drawn = [spots.duplicate(), sites.duplicate(), bottom]
	var standing: Array[TownArt.Thing] = TownArt.gather(spots, sites, [], bottom)
	shadows.show_things(standing)
	things.show_things(standing)
	keep.show_keep(standing)


func _draw() -> void:
	draw_texture_rect(GROUND, Rect2(Vector2.ZERO, Town.AREA), false)
	draw_texture_rect(WALL_GROUND, Rect2(WallArt.corner(), WALL_GROUND.get_size() * Town.DOT), false)
