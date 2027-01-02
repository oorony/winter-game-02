class_name GearButton
extends BookButton
## 병력 명부의 장비 단추. 낀 장비는 넓은 칸(누르면 뺌), 남은 장비는 그림 아래에 이름이 있는 작은 칸(누르면 낌)이다.

const WORN_SIZE: Vector2 = Vector2(202.0, 68.0)
const STOCK_SIZE: Vector2 = Vector2(68.0, 84.0)
## 그림은 모두 28x28칸이다
const PICTURES: Dictionary[StringName, Texture2D] = {
	&"sword": preload("res://assets/art/ui/item_sword.png"), &"spear": preload("res://assets/art/ui/item_spear.png"), &"staff": preload("res://assets/art/ui/item_staff.png"),
	&"armor": preload("res://assets/art/ui/item_armor.png"), &"shield": preload("res://assets/art/ui/item_shield.png"),
	&"bone_sword": preload("res://assets/art/ui/item_bone_sword.png"), &"bone_spear": preload("res://assets/art/ui/item_bone_spear.png"),
	&"bone_armor": preload("res://assets/art/ui/item_bone_armor.png"), &"bone_shield": preload("res://assets/art/ui/item_bone_shield.png"),
	&"iron_sword": preload("res://assets/art/ui/item_iron_sword.png"), &"iron_spear": preload("res://assets/art/ui/item_iron_spear.png"),
	&"iron_armor": preload("res://assets/art/ui/item_iron_armor.png"), &"iron_shield": preload("res://assets/art/ui/item_iron_shield.png"),
}

## 비어 있으면 빈 자리
var item: ItemData
## 남은 장비의 수. 낀 장비는 0
var count: int


func _init(new_item: ItemData, is_off: bool, new_count: int = 0) -> void:
	item = new_item
	count = new_count
	disabled = is_off or item == null
	custom_minimum_size = WORN_SIZE if count == 0 else STOCK_SIZE


func _off_shade() -> Color:
	return Color.WHITE if item == null else OFF_SHADE


func _draw_face() -> void:
	if item == null:
		BookArt.well(self, Rect2(Vector2.ZERO, WORN_SIZE))
		BookArt.text(self, "빈 자리", Vector2(0.0, 16.0), BookArt.DIM, BookArt.BIG, HORIZONTAL_ALIGNMENT_CENTER, WORN_SIZE.x)
	elif count == 0:
		BookArt.plate(self, Rect2(Vector2.ZERO, WORN_SIZE), BookArt.WOOD_DEEP, BookArt.WOOD_DARK, BookArt.GOLD)
		BookArt.well(self, Rect2(6.0, 6.0, 56.0, 56.0), BookArt.SLOT)
		_draw_item(Vector2(6.0, 6.0))
		BookArt.text(self, item.display_name, Vector2(68.0, 4.0), BookArt.PAPER)
		if not disabled:
			BookArt.text(self, "누르면 뺌", Vector2(70.0, 40.0), BookArt.WORD, BookArt.SMALL)
	else:
		BookArt.plate(self, Rect2(2.0, 0.0, 64.0, 64.0), BookArt.WOOD_DEEP, BookArt.SLOT, BookArt.DIM)
		_draw_item(Vector2(6.0, 2.0))
		if count > 1:
			BookArt.rect(self, 42.0, 44.0, 24.0, 20.0, BookArt.INK)
			BookArt.text(self, "x%d" % count, Vector2(42.0, 46.0), BookArt.SHINE, BookArt.SMALL, HORIZONTAL_ALIGNMENT_CENTER, 24.0)
		# 다섯 글자 이름은 칸보다 조금 넓다
		BookArt.text(self, item.display_name, Vector2(-6.0, 68.0), BookArt.WORD, BookArt.SMALL, HORIZONTAL_ALIGNMENT_CENTER, STOCK_SIZE.x + 12.0)


func _draw_item(at: Vector2) -> void:
	if item.id in PICTURES:
		BookArt.picture(self, PICTURES[item.id], at)
