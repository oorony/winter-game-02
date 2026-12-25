class_name BestRecord
extends RefCounted
## 가장 많이 막아 낸 웨이브 수를 파일에 남긴다. 게임을 꺼도 남아 있다.

const DEFAULT_PATH: String = "user://record.cfg"

var waves: int = 0

var _path: String


func _init(path: String = DEFAULT_PATH) -> void:
	_path = path
	var file: ConfigFile = ConfigFile.new()
	if file.load(_path) == OK:
		waves = file.get_value("record", "waves", 0)


## 기록을 넘었으면 저장하고 true.
func submit(cleared: int) -> bool:
	if cleared <= waves:
		return false
	waves = cleared
	var file: ConfigFile = ConfigFile.new()
	file.set_value("record", "waves", waves)
	file.save(_path)
	return true
