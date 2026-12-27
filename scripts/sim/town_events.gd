class_name TownEvents
extends RefCounted
## 많은 이주민, 가뭄, 전염병이 언제 생기는지 정하고 마을에 적용한다. 화면은 없다.

var rules: TownEventRules
## 마지막으로 나쁜 일이 생긴 웨이브. 아직 없으면 0
var _bad_wave: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(new_rules: TownEventRules, random_seed: int) -> void:
	rules = new_rules
	_rng.seed = random_seed


## 하루가 끝난 뒤 한 번 부른다. 생긴 일을 돌려주고, 없으면 null. 하루에 하나까지만 생긴다.
func roll(village: Village, soldiers: int, wave_number: int) -> TownEvent:
	if can_be_bad(wave_number) and _rng.randf() < rules.bad_chance:
		_bad_wave = wave_number
		var bad: TownEvent = TownEvent.new(TownEvent.Kind.DROUGHT if _rng.randf() < 0.5 else TownEvent.Kind.PLAGUE)
		if bad.kind == TownEvent.Kind.PLAGUE:
			bad.people = _share_of(village.people, rules.plague_share)
		return bad
	if has_plenty(village, soldiers) and _rng.randf() < rules.migrants_chance:
		var migrants: TownEvent = TownEvent.new(TownEvent.Kind.MIGRANTS)
		migrants.people = _share_of(village.people, rules.migrants_share)
		migrants.morale = -rules.upset_drop if _rng.randf() < rules.upset_chance else 0.0
		return migrants
	return null


## 이번 웨이브에 나쁜 일이 생길 수 있는지
func can_be_bad(wave_number: int) -> bool:
	return _bad_wave == 0 or wave_number - _bad_wave >= rules.bad_every


## 이주민이 올 만큼 식량이 넉넉한지
func has_plenty(village: Village, soldiers: int) -> bool:
	return village.food >= village.meals(soldiers) * rules.migrants_food_days


## 이주민을 받았거나 나쁜 일이 생겼을 때 한 번 부른다. 이주민을 거절하면 부르지 않는다.
func apply(event: TownEvent, village: Village, morale: Morale) -> void:
	match event.kind:
		TownEvent.Kind.MIGRANTS:
			village.people += event.people
			if event.morale != 0.0:
				morale.change(event.morale)
		TownEvent.Kind.PLAGUE:
			village.people = maxi(village.people - event.people, 0)
			village.workers = mini(village.workers, village.people)
		TownEvent.Kind.DROUGHT:
			# 본성까지 공격당했을 때와 같이 모든 밭이 2씩 내려간다
			village.trample_fields(true)
	village.changed.emit()


## 아무리 적어도 한 명
func _share_of(people: int, share: Vector2) -> int:
	return maxi(roundi(people * _rng.randf_range(share.x, share.y)), 1)
