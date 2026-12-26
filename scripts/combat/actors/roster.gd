class_name CombatRoster
extends RefCounted

const Tuning := preload("res://scripts/combat/actors/tuning.gd")
const FORM_ICON := {"shinkai": "dourada", "mikhail": "prateada"}
const PORTRAIT_HEROES := ["shinkai", "thomas", "mikhail"]
const FIGHTERS_PATH := Tuning.ASSETS + "fighters/"

var tuning: Tuning
var RULES: Dictionary
var SHAPE: Dictionary
var ILL: Dictionary
var SCENES: Dictionary
var TEAM: Array[StringName]

var _data: Dictionary
var _heroes: Dictionary = {}
var _playable: Array[StringName] = []
var _guests: Array[StringName]


func _init(roster_data: Variant = null, tuning_data: Variant = null) -> void:
	_data = Tuning.read_data("data/roster.json") if roster_data == null else Tuning.as_dict(roster_data)
	tuning = Tuning.new(tuning_data, _data)
	RULES = Tuning.as_dict(_data.get("rules"))
	SHAPE = Tuning.as_dict(_data.get("shape"))
	ILL = Tuning.as_dict(_data.get("ill"))
	SCENES = Tuning.as_dict(_data.get("scenes"))
	TEAM.assign(_data.get("team", []))
	_guests.assign(_data.get("guests", []))
	_playable.assign(_data.get("heroes", []))
	_playable.append_array(_guests)
	var fighters := Tuning.as_dict(_data.get("fighters"))
	for id in _playable:
		var sheet := Tuning.as_dict(fighters.get(id))
		var style := Tuning.as_dict(tuning.MOVES.get(sheet.get("moves")))
		if sheet.is_empty() or style.is_empty():
			continue
		var overrides := Tuning.as_dict(sheet.get("tune"))
		var hero := style.duplicate()
		hero.merge(sheet, true)
		hero.merge(overrides, true)
		hero.tune = overrides
		hero.points = Tuning.as_dict(sheet.get("points"))
		var attr := Tuning.as_dict(sheet.get("attr"))
		hero.attr = Tuning.attr_of(hero.points) if attr.is_empty() else attr
		hero.guest = 1 if is_guest(id) else 0
		_heroes[id] = hero


func get_hero(id: StringName) -> Dictionary:
	return _heroes.get(id, {})


func playable_ids() -> Array[StringName]:
	return _playable.duplicate()


func team_ids() -> Array[StringName]:
	return TEAM.duplicate()


func is_guest(id: StringName) -> bool:
	return _guests.has(id)


func portrait_path(id: StringName, form: StringName = &"") -> String:
	if not PORTRAIT_HEROES.has(String(id)):
		return face_path(id)
	var suffix := "-form" if form != &"" and String(form) == FORM_ICON.get(id) else ""
	return FIGHTERS_PATH + "%s/icon%s.webp" % [id, suffix]


func art_path(id: StringName) -> String:
	return FIGHTERS_PATH + "%s/splash.webp" % id


func face_path(id: StringName) -> String:
	return FIGHTERS_PATH + "%s/face.webp" % id


func focus_of(id: StringName) -> Array:
	return get_hero(id).get("focus", [0.5, 0.3])


func arts_of(id: StringName, moveset: StringName = &"") -> Dictionary:
	var by_fighter := Tuning.as_dict(Tuning.as_dict(_data.get("arts")).get(id))
	var moves: StringName = get_hero(id).get("moves", "") if moveset == &"" else moveset
	return Tuning.as_dict(by_fighter.get(moves))


func skills_of(id: StringName) -> Dictionary:
	return _owned_skills(id, Tuning.as_dict(_data.get("skills")))


func forms_of(id: StringName) -> Dictionary:
	var form: String = get_hero(id).get("form", "")
	var forms := Tuning.as_dict(_data.get("forms"))
	return {form: forms[form]} if forms.has(form) else {}


func signature_of(id: StringName) -> Dictionary:
	return _owned_skills(id, Tuning.as_dict(_data.get("signature")))


func _owned_skills(id: StringName, catalog: Dictionary) -> Dictionary:
	var result := {}
	for key in Tuning.as_dict(_data.get("skill_ids")).get(id, []):
		if catalog.has(key):
			result[key] = catalog[key]
	return result
