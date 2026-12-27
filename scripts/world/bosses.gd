extends RefCounted

const WILD = {"sata": {"name": "Satã", "arena": "wild"}, "mamonwild": {"name": "Mamon", "arena": "wild"}}


static func encounter(id: String, party: Array) -> Dictionary:
	if not WILD.has(id) or party.is_empty():
		return {}
	return {"mode": &"wild", "party": party.duplicate(), "boss": StringName(id), "arena": &"wild"}
