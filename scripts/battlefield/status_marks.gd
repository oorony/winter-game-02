class_name StatusMarks
extends RefCounted
## 유닛의 상태를 숫자 없이 색과 움직임으로 그린다. 상태마다 그리는 자리가 달라서 겹쳐도 구분된다.
## 네모로만 그린다. 원이나 다각형은 하나씩 따로 그려져서 유닛이 많을 때 느리다.
##   머리 위 = 기절, 화상, 도발(가장 높이) / 몸 = 균열, 둔화, 빙결 / 몸 옆 = 출혈 / 몸 둘레 = 약점 / 발밑 = 젖음

const WET: StringName = &"wet"
## 그리는 순서. 뒤에 있을수록 위에 그려진다
const ORDER: Array[StringName] = [
	WET, StatusEffects.SLOW, StatusEffects.CRACK, StatusEffects.FREEZE,
	StatusEffects.BLEED, StatusEffects.BURN, StatusEffects.STUN, StatusEffects.TAUNT, StatusEffects.WEAK,
]

const OUTLINE: Color = Color("1a1a1a")
const WATER: Color = Color("2f7dff")
const COLD: Color = Color("a8ecff")
const BLOOD: Color = Color("e0002d")
const FLAME: Color = Color("ff7a00")
const STAR: Color = Color("ffe600")
const ANGER: Color = Color("ff2a2a")
const AIM: Color = Color("ff4df0")
## 금이 지나가는 가로 위치. 위에서 아래로, 몸 너비에 대한 비율
const CRACK_PATH: Array[float] = [0.3, 0.6, 0.35, 0.7, 0.45]


## 이 유닛에게 보여줄 표시. wet_limit: 젖음이 이 값 이상이면 젖은 것으로 본다
static func marks_of(unit: BattleUnit, wet_limit: float) -> Array[StringName]:
	return ORDER.filter(func(mark: StringName) -> bool:
		match mark:
			WET:
				return unit.status[Combat.Status.WET] >= wet_limit
			StatusEffects.SLOW:
				# 얼면 어차피 못 움직이므로 얼음만 보여준다
				return unit.has_effect(mark) and not unit.has_effect(StatusEffects.FREEZE)
		return unit.has_effect(mark))


## box: 유닛이 그려진 네모, time: 움직임에 쓰는 시간 (초)
static func draw(canvas: CanvasItem, box: Rect2, marks: Array[StringName], time: float) -> void:
	for mark: StringName in marks:
		match mark:
			WET:
				_draw_wet(canvas, box, time)
			StatusEffects.SLOW:
				_draw_slow(canvas, box, time)
			StatusEffects.CRACK:
				_draw_crack(canvas, box)
			StatusEffects.FREEZE:
				_draw_freeze(canvas, box)
			StatusEffects.BLEED:
				_draw_bleed(canvas, box, time)
			StatusEffects.BURN:
				_draw_burn(canvas, box, time)
			StatusEffects.STUN:
				_draw_stun(canvas, box, time)
			StatusEffects.TAUNT:
				_draw_taunt(canvas, box, time)
			StatusEffects.WEAK:
				_draw_weak(canvas, box, time)


## 발밑에 물웅덩이가 고이고 물방울이 튄다.
static func _draw_wet(canvas: CanvasItem, box: Rect2, time: float) -> void:
	var feet: Vector2 = Vector2(box.get_center().x, box.end.y)
	var half: float = box.size.x * 0.9
	_block(canvas, feet, Vector2(half * 2.0, 7.0), WATER)
	_block(canvas, feet, Vector2(half * 1.5, 13.0), WATER)
	for side: float in [-1.0, 1.0]:
		var jump: float = fposmod(time * 1.2 + side * 0.25, 1.0)
		_draw_drop(canvas, feet + Vector2(side * half * (0.6 + jump * 0.5), -sin(jump * PI) * 14.0), 5.0, WATER)


## 몸이 하얗게 얼어 가고 눈송이가 천천히 떨어진다.
static func _draw_slow(canvas: CanvasItem, box: Rect2, time: float) -> void:
	var frost: Rect2 = box
	frost.position.y += box.size.y * 0.45
	frost.size.y *= 0.55
	canvas.draw_rect(frost, Color(COLD, 0.85))
	for i: int in 3:
		var fall: float = fposmod(time * 0.4 + i / 3.0, 1.0)
		var flake: Vector2 = Vector2(box.position.x + box.size.x * (i * 0.6 - 0.1), box.position.y - 6.0 + box.size.y * fall)
		_block(canvas, flake, Vector2(11.0, 3.0), Color.WHITE)
		_block(canvas, flake, Vector2(3.0, 11.0), Color.WHITE)


## 몸을 위에서 아래로 가로지르는 금. 밝은 테두리가 있어 어두운 몸에서도 보인다.
static func _draw_crack(canvas: CanvasItem, box: Rect2) -> void:
	var step: float = box.size.y / CRACK_PATH.size()
	for pass_color: Color in [Color.WHITE, OUTLINE]:
		var thick: float = 6.0 if pass_color == Color.WHITE else 3.0
		for i: int in CRACK_PATH.size():
			var x: float = box.position.x + box.size.x * CRACK_PATH[i]
			var y: float = box.position.y + step * (i + 0.5)
			_block(canvas, Vector2(x, y), Vector2(thick, step + thick - 3.0), pass_color)
			if i > 0:
				var before: float = box.position.x + box.size.x * CRACK_PATH[i - 1]
				_block(canvas, Vector2((x + before) / 2.0, y - step / 2.0), Vector2(absf(x - before) + thick, thick), pass_color)


## 얼음덩어리 속에 갇힌다. 유일하게 움직이지 않는 표시다.
static func _draw_freeze(canvas: CanvasItem, box: Rect2) -> void:
	var ice: Rect2 = box.grow(6.0)
	canvas.draw_rect(ice, Color(COLD, 0.6))
	for side: float in [0.0, 1.0]:
		_block(canvas, ice.position + ice.size * Vector2(0.5, side), Vector2(ice.size.x + 3.0, 3.0), Color.WHITE)
		_block(canvas, ice.position + ice.size * Vector2(side, 0.5), Vector2(3.0, ice.size.y + 3.0), Color.WHITE)
	# 얼음에 비친 빛
	for i: int in 3:
		_block(canvas, ice.position + ice.size * Vector2(0.45 - i * 0.12, 0.15 + i * 0.1), Vector2(5.0, 5.0), Color.WHITE)


## 몸 양옆에서 핏방울이 떨어진다.
static func _draw_bleed(canvas: CanvasItem, box: Rect2, time: float) -> void:
	for i: int in 4:
		var fall: float = fposmod(time * 1.4 + i * 0.27, 1.0)
		var x: float = box.position.x - 5.0 if i % 2 == 0 else box.end.x + 5.0
		_draw_drop(canvas, Vector2(x, box.position.y + box.size.y * (0.3 + fall * 0.9)), 7.0, BLOOD)


## 머리 위로 불꽃이 일렁인다.
static func _draw_burn(canvas: CanvasItem, box: Rect2, time: float) -> void:
	var width: float = box.size.x / 3.0
	for i: int in 3:
		var base: Vector2 = Vector2(box.position.x + width * (i + 0.5), box.position.y + 4.0)
		var height: float = 17.0 + 5.0 * sin(time * 11.0 + i * 2.1)
		var sway: float = 2.5 * sin(time * 7.0 + i * 1.3)
		# 위로 갈수록 좁아지는 세 층
		for layer: int in 3:
			var center: Vector2 = base + Vector2(sway * layer / 2.0, -height * (layer + 0.5) / 3.0)
			_block(canvas, center, Vector2(width * (1.2 - layer * 0.4), height / 3.0 + 1.0), FLAME)
		_block(canvas, base + Vector2(0.0, -height * 0.25), Vector2(width * 0.5, height * 0.5), STAR)


## 머리 위에서 별이 빙글빙글 돈다. 불꽃보다 높아서 겹치지 않는다.
static func _draw_stun(canvas: CanvasItem, box: Rect2, time: float) -> void:
	var center: Vector2 = Vector2(box.get_center().x, box.position.y - 25.0)
	for i: int in 3:
		var spot: Vector2 = center + Vector2.from_angle(time * 5.0 + TAU * i / 3.0) * Vector2(box.size.x * 0.75, 5.0)
		for edge: float in [3.0, 0.0]:
			var color: Color = OUTLINE if edge > 0.0 else STAR
			_block(canvas, spot, Vector2(12.0 + edge, 4.0 + edge), color)
			_block(canvas, spot, Vector2(4.0 + edge, 12.0 + edge), color)
			_block(canvas, spot, Vector2(7.0 + edge, 7.0 + edge), color)


## 머리 위 높은 곳에서 빨간 느낌표가 들썩인다. 별과 불꽃보다 위라서 겹치지 않는다.
static func _draw_taunt(canvas: CanvasItem, box: Rect2, time: float) -> void:
	var foot: Vector2 = Vector2(box.get_center().x, box.position.y - 40.0 - absf(sin(time * 6.0)) * 4.0)
	for edge: float in [4.0, 0.0]:
		var color: Color = Color.WHITE if edge > 0.0 else ANGER
		_block(canvas, foot, Vector2(6.0 + edge, 5.0 + edge), color)
		_block(canvas, foot - Vector2(0.0, 13.0), Vector2(7.0 + edge, 15.0 + edge), color)


## 몸을 겨눈 조준 표시. 네 귀퉁이가 몸 둘레에서 조였다 풀린다.
static func _draw_weak(canvas: CanvasItem, box: Rect2, time: float) -> void:
	var aim: Rect2 = box.grow(12.0 + sin(time * 5.0) * 2.0)
	var arm: float = 11.0
	for edge: float in [3.0, 0.0]:
		var color: Color = OUTLINE if edge > 0.0 else AIM
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
			var spot: Vector2 = aim.position + aim.size * corner
			var inward: Vector2 = Vector2.ONE - corner * 2.0
			_block(canvas, spot + Vector2(inward.x * arm / 2.0, 0.0), Vector2(arm + 4.0 + edge, 4.0 + edge), color)
			_block(canvas, spot + Vector2(0.0, inward.y * arm / 2.0), Vector2(4.0 + edge, arm + 4.0 + edge), color)


## 어떤 배경에서도 보이도록 테두리를 두른 방울
static func _draw_drop(canvas: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	_block(canvas, center, Vector2(size + 3.0, size + 3.0), Color.WHITE)
	_block(canvas, center, Vector2(size, size), color)


static func _block(canvas: CanvasItem, center: Vector2, size: Vector2, color: Color) -> void:
	canvas.draw_rect(Rect2(center - size / 2.0, size), color)
