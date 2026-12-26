extends RefCounted

const COIL = 0.1
const UP = 9.7
const RISE = 28.0
const FALL = 44.0
const CAP = 30.0


static func gravity(vertical: float, dt: float) -> float:
	return maxf(-CAP, vertical - (RISE if vertical > 0 else FALL) * dt)
