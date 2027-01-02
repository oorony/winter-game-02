class_name UnitChip
extends Control
## 유닛 한 칸. 구역에 놓인 일반 병사와 그림이 있는 정예는 전투와 같은 도트 그림이고, 나머지는 아직 네모다. 구역에서는 한 명, 대기 목록에서는 같은 종류를 묶은 카드다. 누르는 것은 부모(구역, 대기 목록)가 받는다.
## 구역에서 정예는 가로세로 두 배다. 대기 목록의 일반 병사 카드는 켜고 끄기만 하고 끌리지 않는다.

## 한 자리를 쓰는 유닛의 크기. 가장 좁은 구역(성벽 앞)의 한 자리와 같아서 가득 차도 겹치지 않는다
const SLOT_SIZE: Vector2 = Vector2(24.0, 40.0)
const INFO: PackedScene = preload("res://ui/unit_info.tscn")
const FONT_SIZE: int = 16
const PADDING: float = 24.0
## 대기 목록 카드의 가장 작은 크기
const CARD_SIZE: Vector2 = Vector2(100.0, 92.0)
const ELITE_CARD_SIZE: Vector2 = Vector2(72.0, 92.0)
## 켠 병종의 병사 한 명. 아래의 병종 카드보다 작다
const SINGLE_CARD_SIZE: Vector2 = Vector2(80.0, 62.0)
const HP_BAR_HEIGHT: float = 6.0
const PICKED_COLOR: Color = Color(1.0, 0.85, 0.2)
## 훈련하는 유닛의 오른쪽 위에 붙는 표시
const TAG_SIZE: Vector2 = Vector2(20.0, 20.0)
const TRAINING_COLOR: Color = Color("2f6fb8")

var unit: UnitData
## 지금 있는 구역. null이면 대기 목록
var zone: Zone
## 구역에서 쓰는 칸
var cell: Vector2i
## 카드에 묶인 수
var count: int = 1
## 눌러서 고른 유닛인지. 노란 테두리를 그린다
var picked: bool = false
## 이 유닛의 레벨과 체력. 모르면 null
var soldier: Soldier
## 묶지 않고 이 병사 한 명으로 보여주는지. 병종 카드를 켰을 때 쓴다
var is_single: bool = false
## 카드에 묶인 병사 가운데 다친 수
var hurt: int = 0
## 훈련소의 칸에 있는 유닛인지. 묶은 카드면 그런 병사가 섞여 있는지
var is_training: bool = false:
	set(now):
		is_training = now
		if now:
			tooltip_text += "\n훈련 중: 내보내면 훈련이 끝나고, 얻은 경험치의 일부만 받음"
		queue_redraw()


func _init(new_unit: UnitData, new_zone: Zone, new_count: int = 1, new_cell: Vector2i = Zone.NO_CELL, new_picked: bool = false) -> void:
	unit = new_unit
	zone = new_zone
	count = new_count
	cell = new_cell
	picked = new_picked
	custom_minimum_size = SLOT_SIZE * (2.0 if unit.slot_cost > 1 else 1.0)
	if zone == null:
		custom_minimum_size = ELITE_CARD_SIZE if unit.is_elite else CARD_SIZE
		# 이름이 다 보이게 넓힌다
		custom_minimum_size.x = maxf(custom_minimum_size.x, _text_width(unit.display_name, FONT_SIZE) + PADDING)
	size = custom_minimum_size
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tooltip_text = UnitInfo.text_of(unit)
	# 휠은 카메라로, 놓기는 부모(구역, 대기 목록)로 넘긴다
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## 레벨과 체력도 보여준다. shows_single이면 병사도 정예처럼 한 명짜리 카드가 된다.
func show_soldier(new_soldier: Soldier, shows_single: bool, hurt_count: int = 0) -> void:
	soldier = new_soldier
	is_single = shows_single
	hurt = hurt_count
	if zone == null and is_single and not unit.is_elite:
		custom_minimum_size = SINGLE_CARD_SIZE
		size = custom_minimum_size
	tooltip_text = UnitInfo.text_of(unit, null, null, soldier)
	queue_redraw()


## 마우스를 올리면 뜨는 능력치. 전투에서 유닛을 눌렀을 때와 같은 창이다
func _make_custom_tooltip(for_text: String) -> Object:
	var info: UnitInfo = INFO.instantiate()
	info.label.text = UnitInfo.styled(for_text)
	return info


func _get_drag_data(_at_position: Vector2) -> Variant:
	if _is_group_card():
		return null
	var preview: Control = Control.new()
	var chip: UnitChip = UnitChip.new(unit, zone)
	chip.show_soldier(soldier, is_single)
	chip.position = -chip.size / 2.0
	chip.modulate.a = 0.8
	preview.add_child(chip)
	set_drag_preview(preview)
	return self


func _draw() -> void:
	_draw_body()
	if is_training:
		var tag: Rect2 = Rect2(size.x - TAG_SIZE.x, 0.0, TAG_SIZE.x, TAG_SIZE.y)
		draw_rect(tag, TRAINING_COLOR)
		draw_rect(tag, Color.BLACK, false, 2.0)
		draw_string(_font(), Vector2(tag.position.x, tag.end.y - 5.0), "훈", HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, FONT_SIZE, Color.WHITE)


func _draw_body() -> void:
	var box: Rect2 = Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)
	if zone != null and (SoldierArt.has(unit) or EliteArt.has(unit)):
		_draw_placed_soldier(box)
		return
	draw_rect(box, unit.color)
	draw_rect(box, Color.WHITE if unit.is_elite else Color(0.0, 0.0, 0.0, 0.5), false, 2.0)
	if picked:
		draw_rect(box, PICKED_COLOR, false, 5.0)
	if _is_group_card():
		_draw_line(unit.display_name, FONT_SIZE, size.y * (0.32 if hurt == 0 else 0.2))
		_draw_line("x%d" % count, FONT_SIZE, size.y * (0.7 if hurt == 0 else 0.5))
		if hurt > 0:
			_draw_line("다침 %d" % hurt, FONT_SIZE, size.y * 0.8)
		return
	_draw_hp_bar()
	if zone == null and soldier != null:
		# 정예는 이름과 레벨, 병사는 이미 고른 병종이니 레벨과 체력
		_draw_line(unit.display_name if unit.is_elite else "Lv %d" % soldier.level, FONT_SIZE, size.y * 0.25)
		_draw_line("Lv %d" % soldier.level if unit.is_elite else "%d%%" % soldier.health(), FONT_SIZE, size.y * 0.6)
		return
	# 칸 안은 좁으니 병종 카드를 켠 동안에는 이름 대신 레벨만 보여준다
	var text: String = str(soldier.level) if is_single and soldier != null and not unit.is_elite else unit.display_name
	# 좁아서 이름이 안 들어가면 첫 글자만 보여준다
	if _text_width(text, FONT_SIZE) > size.x:
		text = text.left(1)
	_draw_line(text, FONT_SIZE, size.y / 2.0)


## 전투가 시작될 때와 같은 자리에 적진을 보고 선다. 병종 카드를 켠 동안에는 발밑에 레벨도 보인다.
func _draw_placed_soldier(box: Rect2) -> void:
	SoldierArt.draw_shadow(self, size / 2.0)
	if EliteArt.has(unit):
		EliteArt.draw(self, unit.id, size / 2.0, SoldierArt.Way.N, SoldierArt.STAND)
	else:
		SoldierArt.draw(self, unit.id, size / 2.0, SoldierArt.Way.N, SoldierArt.STAND)
	if picked:
		draw_rect(box, PICKED_COLOR, false, 5.0)
	_draw_hp_bar()
	if is_single and soldier != null:
		var at: Vector2 = Vector2(0.0, size.y - 6.0)
		draw_string_outline(_font(), at, str(soldier.level), HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, 6, Color.BLACK)
		draw_string(_font(), at, str(soldier.level), HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, Color.WHITE)


## 여럿을 묶은 일반 병사의 카드인지
func _is_group_card() -> bool:
	return zone == null and not unit.is_elite and not is_single


## 다친 유닛의 아래쪽에 남은 체력을 그린다. 한 명짜리 카드에는 다치지 않아도 그린다
func _draw_hp_bar() -> void:
	if soldier == null or (zone != null and soldier.health() >= 100):
		return
	var bar: Rect2 = Rect2(4.0, size.y - HP_BAR_HEIGHT - 4.0, size.x - 8.0, HP_BAR_HEIGHT)
	draw_rect(bar, Color(0.0, 0.0, 0.0, 0.7))
	bar.size.x *= soldier.hp / unit.stats.max_hp
	draw_rect(bar, Color.WHITE if soldier.health() >= 50 else Color("ff5a4a"))


func _draw_line(text: String, font_size: int, middle: float) -> void:
	draw_string(_font(), Vector2(0.0, middle + font_size / 2.0 - 2.0), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, font_size, Color.BLACK)


func _text_width(text: String, font_size: int) -> float:
	return _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _font() -> Font:
	return ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() != null else ThemeDB.fallback_font
