class_name DefenseChip
extends Control
## 방어시설 하나. 구역에서는 차지하는 칸만큼 크고, 대기 목록에서는 같은 종류를 묶은 카드다. 누르는 것은 부모(구역, 대기 목록)가 받는다.

const CARD_SIZE: Vector2 = Vector2(112.0, 92.0)
const FONT_SIZE: int = 16
const HP_BAR_HEIGHT: float = 6.0
## 병사가 타면 시설은 올리고 병사는 내려서 둘 다 보이게 한다
const LIFT: float = 12.0
const CREW_DROP: float = 24.0

var defense: Defense
## 지금 있는 구역과 칸. 대기 목록에서는 null과 Zone.NO_CELL
var zone: Zone
var cell: Vector2i
## 카드에 묶인 수와 그 가운데 다친 수
var count: int = 1
var hurt: int = 0
var picked: bool = false


func _init(new_defense: Defense, new_zone: Zone = null, new_cell: Vector2i = Zone.NO_CELL) -> void:
	defense = new_defense
	zone = new_zone
	cell = new_cell
	custom_minimum_size = CARD_SIZE if zone == null else Vector2(defense.data.size) * zone.slot_size()
	size = custom_minimum_size
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tooltip_text = text_of(defense)
	mouse_filter = Control.MOUSE_FILTER_PASS
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func text_of(one: Defense) -> String:
	var lines: PackedStringArray = [one.data.display_name, "체력 %d / %d" % [ceili(one.hp), one.data.max_hp]]
	if one.data.needs_crew:
		lines.append("탄 병사: %s" % one.crew.display_name if one.crew != null else "일반 병사를 태워야 움직임")
	if one.data.is_single_use:
		lines.append("1회용. 쓰지 않으면 남음")
	if one.data.max_placed > 0:
		lines.append("한 전투에 %d개까지" % one.data.max_placed)
	return "\n".join(lines)


## 탈 병사가 필요한데 없는지. 눈에 띄게 그린다
func is_empty() -> bool:
	return zone != null and defense.data.needs_crew and defense.crew == null


func _make_custom_tooltip(for_text: String) -> Object:
	var info: UnitInfo = UnitChip.INFO.instantiate()
	info.label.text = UnitInfo.styled(for_text)
	return info


func _get_drag_data(_at_position: Vector2) -> Variant:
	var preview: Control = Control.new()
	var chip: DefenseChip = DefenseChip.new(defense, zone, cell)
	chip.position = -chip.size / 2.0
	chip.modulate.a = 0.8
	preview.add_child(chip)
	set_drag_preview(preview)
	return self


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2.ONE, size - Vector2.ONE * 2.0)
	var look: Vector2 = DefenseArt.SIZES[defense.data.id]
	if zone == null:
		draw_rect(box, Color(0.36, 0.28, 0.2))
		draw_rect(box, UnitChip.PICKED_COLOR if picked else Color(0.0, 0.0, 0.0, 0.5), false, 5.0 if picked else 2.0)
		var scaling: float = minf(1.0, 44.0 / look.y)
		draw_set_transform(Vector2(size.x / 2.0, 28.0), 0.0, Vector2.ONE * scaling)
		DefenseArt.draw(self, defense.data.id, Rect2(-look / 2.0, look))
		draw_set_transform(Vector2.ZERO)
		_line("%s x%d" % [defense.data.display_name, count], 68.0)
		_line("다침 %d" % hurt if hurt > 0 else ("1회용" if defense.data.is_single_use else ""), 86.0)
		return
	var fit: float = minf(1.0, minf(size.x / look.x, size.y / look.y))
	draw_set_transform(size / 2.0 - Vector2(0.0, LIFT if defense.crew != null else 0.0), 0.0, Vector2.ONE * fit)
	DefenseArt.draw(self, defense.data.id, Rect2(-look / 2.0, look), DefenseArt.IDLE_SHADE if is_empty() else Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	if defense.crew != null and SoldierArt.has(defense.crew):
		SoldierArt.draw_shadow(self, size / 2.0 + Vector2(0.0, CREW_DROP))
		SoldierArt.draw(self, defense.crew.id, size / 2.0 + Vector2(0.0, CREW_DROP), SoldierArt.Way.N, SoldierArt.STAND)
	if is_empty():
		draw_rect(box, UnitChip.PICKED_COLOR, false, 3.0)
		_line("병사 없음" if size.x >= 60.0 else "!", size.y / 2.0 + 6.0)
	if defense.hp < defense.data.max_hp:
		var bar: Rect2 = Rect2(4.0, size.y - HP_BAR_HEIGHT - 4.0, size.x - 8.0, HP_BAR_HEIGHT)
		draw_rect(bar, Color(0.0, 0.0, 0.0, 0.7))
		var left: float = defense.hp / defense.data.max_hp
		bar.size.x *= left
		draw_rect(bar, Color.WHITE if left >= 0.5 else Color("ff5a4a"))


func _line(text: String, baseline: float) -> void:
	draw_string_outline(get_theme_default_font(), Vector2(0.0, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE, 6, Color.BLACK)
	draw_string(get_theme_default_font(), Vector2(0.0, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, FONT_SIZE)
