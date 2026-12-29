class_name FieldMap
extends Control
## 마을 아래쪽의 밭. 단계마다 그림이 다르다. 밭 보기(2)를 켜면 밭마다 오늘 만드는 식량과 사람 수를 적고, 내일 자랄 밭과 시들 밭에 화살표를 붙인다. 농부는 TownArt가 그린다.

const FONT_SIZE: int = 32
const UP: Texture2D = preload("res://assets/art/town/icon_up.png")
const DOWN: Texture2D = preload("res://assets/art/town/icon_down.png")
## 밭과 마을 사이의 길에 적는 설명의 자리
const HELP_PLACE: Vector2 = Vector2(740.0, 2396.0)
## 사람이 덜 찬 밭의 글자색
const SHORT_COLOR: Color = Color("ff8c73")
const FOOD_COLOR: Color = Color("ffe08a")
const REST_PLACE: Vector2 = Vector2(2180.0, 2396.0)

## 1단계부터: 흙, 새싹, 초록, 이삭, 황금빛
@export var pictures: Array[Texture2D] = []
## 숫자와 화살표를 그리는 곳. 농부에게 가려지지 않게 맨 위에 둔다. 밭 보기를 켤 때만 보인다
@export var labels: Control

var _village: Village
## 지금 그려 둔 밭마다의 단계
var _levels: Array[int] = []


func _ready() -> void:
	labels.draw.connect(_draw_labels)


func show_village(village: Village) -> void:
	_village = village
	var levels: Array[int] = []
	for i: int in shown_count(village):
		levels.append(village.field_level(i))
	if levels != _levels:
		_levels = levels
		queue_redraw()
	labels.queue_redraw()


## 그릴 수 있는 밭의 수. 더 많으면 글로 적는다
static func shown_count(village: Village) -> int:
	return mini(village.field_count(), TownLayout.data["fields"].size())


## 밭의 그림이 놓이는 네모
static func place_of(index: int) -> Rect2:
	var field: Dictionary = TownLayout.data["fields"][index]
	return Rect2(TownLayout.to_vector(field["at"]) * Town.DOT, TownLayout.to_rect(field["region"]).size * Town.DOT)


## 밭이 이만큼 있을 때 마지막 밭의 아래쪽 끝 (마을의 자리)
static func bottom_of(count: int) -> float:
	var bottom: float = place_of(0).position.y
	for i: int in count:
		bottom = maxf(bottom, place_of(i).end.y)
	return bottom


func _draw() -> void:
	for i: int in _levels.size():
		draw_texture_rect_region(pictures[mini(_levels[i], pictures.size()) - 1], place_of(i), TownLayout.to_rect(TownLayout.data["fields"][i]["region"]))


func _draw_labels() -> void:
	if _village == null:
		return
	for i: int in _levels.size():
		# 뒷줄의 두 농부 사이
		var feet: Array = TownLayout.data["fields"][i]["farmers"]
		var middle: Vector2 = (TownLayout.to_vector(feet[0]) + TownLayout.to_vector(feet[1])) / 2.0 * Town.DOT
		var food: String = "+%d" % (_village.farmers_in(i) * _village.rules.food_by_level[_levels[i] - 1])
		_draw_text(middle + Vector2(-68.0, -6.0), food, FOOD_COLOR)
		var room: int = _village.rules.farmers_per_field
		_draw_text(middle + Vector2(-8.0, -6.0), "%d/%d" % [_village.farmers_in(i), room], Color.WHITE if _village.farmers_in(i) == room else SHORT_COLOR)
		var change: int = _village.field_change(i)
		if change != 0:
			_draw_arrow(middle + Vector2(60.0, -16.0), change > 0)
	_draw_arrow(HELP_PLACE + Vector2(-18.0, -8.0), true)
	_draw_text(HELP_PLACE, "%d명이 차면 자람" % _village.rules.farmers_per_field)
	_draw_arrow(HELP_PLACE + Vector2(284.0, -8.0), false)
	_draw_text(HELP_PLACE + Vector2(304.0, 0.0), "비면 시듦")
	if _village.field_count() > _levels.size():
		_draw_text(REST_PLACE, "그 밖에 %d곳" % (_village.field_count() - _levels.size()))


func _draw_arrow(center: Vector2, is_up: bool) -> void:
	labels.draw_texture_rect(UP if is_up else DOWN, TownArt.icon_rect(center), false)


func _draw_text(at: Vector2, text: String, color: Color = Color.WHITE) -> void:
	var font: Font = get_theme_default_font()
	labels.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 6, Color.BLACK)
	labels.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
