class_name TownNews
extends RefCounted
## 할 일 탁자에 두루마리로 놓이는 이벤트 하나. 아직 읽지 않은 서류, 정찰 보고, 떠나지 않은 상인이다.

var title: String
var note: String
var picture: Letter.Picture
## 이 소식의 주인(서류, 보고, 상인). 같은 것이면 하루 내내 같은 두루마리다
var source: RefCounted


func _init(new_source: RefCounted, new_title: String, new_picture: Letter.Picture, new_note: String = "읽지 않음") -> void:
	source = new_source
	title = new_title
	picture = new_picture
	note = new_note
