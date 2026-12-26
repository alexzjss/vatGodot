extends SceneTree

const P := preload("res://scripts/anim/pose.gd")
const Animator := preload("res://scripts/anim/pose_animator.gd")
const Heroes := preload("res://scripts/anim/hero_poses.gd")
const Rig := preload("res://scripts/characters/rig.gd")
const Hair := preload("res://scripts/characters/sway.gd")
const Trunk := preload("res://scripts/characters/trunk.gd")
const Props := preload("res://scripts/characters/props.gd")
const DT := 1.0 / 120.0
var failures := 0


func _initialize() -> void:
	_pose()
	_rig()
	_hair()
	_trunk()
	_props()
	print("Animação e rig: %d falha(s)." % failures)
	quit(failures)


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("Falhou: " + message)
	else:
		print("OK: " + message)


func _pose() -> void:
	var stance := P.clone_pose({"arm": 1, "two": 1})
	var front := Animator.new(stance).update(DT, 0, 1.5)
	var rear := Animator.new(stance).update(DT, 0, -1.5)
	var lateral := Animator.new(stance).update(DT, 1.5, 0)
	_expect(front.LF[2] > front.RF[2] and front.am == 0 and front.two == 1, "frente preserva a guarda em baixa velocidade")
	_expect(rear.LF[2] < rear.RF[2] and rear.LF[4] > 0, "recuo sobre a ponta dos pés")
	_expect(lateral.hr[1] > 60 and absf(lateral.hr[1] + lateral.s[1]) < absf(lateral.hr[1]), "quadril lateral e peito volta ao inimigo")
	var arm_styles := []
	for id in Heroes.HERO_STYLE:
		var variant := Animator.new(stance, Heroes.HERO_STYLE[id]).update(DT, 0, 6)
		_expect(variant.am == 1 and variant.carry == 1 and variant.two == 0,
			"%s leva a arma na corrida (%s)" % [id, Heroes.HERO_STYLE[id].gait])
		arm_styles.append(variant.sw)
	_expect(arm_styles[0] != arm_styles[1] and arm_styles[1] != arm_styles[2] and arm_styles[0] != arm_styles[2], "RUNS distingue os três heróis")
	var who := {}
	var still := P.plant(who, front, Vector3.ZERO, 0, 1, DT, true)
	var root := Vector3(.03, 0, .02)
	var moved := P.plant(who, front, root, .13, 1, DT, true)
	_expect((root + Basis(Vector3.UP, .13) * P.vec(moved.LF)).distance_to(P.vec(still.LF)) < .0001, "pé plantado fica fixo no mundo")
	var changed := P.clip(P.clone_pose({"am": 1}), [{"t": 0, "R": [-.4, .8, 0]}])
	_expect(P.sample(changed, 0).am == 0 and P.sample({}, 0).am == 0 and P.clip(stance, []).is_empty(), "sobrescrita de braço e clipe vazio")
	var poses := Heroes.new()
	var all_present := true
	for id in Heroes.HERO:
		all_present = all_present and not poses.clips(id).is_empty()
	_expect(all_present and poses.hero_strikes("shinkai").has("l1") and Heroes.new({}).clips("ausente").is_empty(), "clipes exportados dos quatro jogáveis e retorno vazio")
	_expect(poses.hero_poses("mikhail").has("forma") and poses.hero_poses("thomas").hang.hang == 1
		and poses.locomotion_style("shinkai").gait == "dart", "poses próprias de forma, descanso e locomoção")
	var action := Heroes.strike(stance, "l1", {"load": {"y": 0}, "hit": {"y": 1, "sp": 355}})
	_expect(P.sample(action, Heroes.AT.l1).y == 1 and P.sample(action, action.dur).sp == 360
		and is_equal_approx(P.snap_time(.15, [.15], .16), .15), "contato, giro e snap preservam os tempos")
	var attack := Heroes.strike(stance, "l1", {"load": {"R": [-.3, 1, 0]}, "hit": {"R": [-.2, 1, .65]}})
	var heavy := Animator.new(stance)
	heavy.weight = true
	heavy.play(attack, {"hits": [.15], "t": .18})
	var followed: Dictionary = heavy.update(DT)
	_expect(P.vec(followed.R).distance_to(P.vec(P.sample(attack, P.snap_time(heavy.time, [.15], .16)).R)) > .01,
		"peso e inércia continuam após o contato")


func _rest() -> Dictionary:
	var j := {"hips": Vector3(0, .9, 0), "spine": Vector3(0, 1.02, 0), "mid": Vector3(0, 1.14, 0),
		"chest": Vector3(0, 1.32, 0), "neck": Vector3(0, 1.51, 0), "head": Vector3(0, 1.64, 0)}
	for side in ["L", "R"]:
		var sg := 1.0 if side == "L" else -1.0
		for row: Array in [["clav", .1, 1.4, 0], ["up", .19, 1.4, 0], ["ut", .3, 1.4, 0],
			["fo", .47, 1.4, 0], ["fw", .6, 1.4, 0], ["ha", .72, 1.4, 0],
			["th", .095, .9, 0], ["sh", .095, .51, 0], ["ft", .095, .11, 0], ["to", .095, .04, .14]]:
			j[row[0] + side] = Vector3(row[1] * sg, row[2], row[3])
		for finger in range(5):
			for part in range(3):
				j["f%d%d%s" % [finger, part, side]] = Vector3((.76 + .02 * part) * sg, 1.4, finger * .018)
	return j


func _rig() -> void:
	_expect(Rig.BONES.size() == 56 and Rig.BI.haL == 11 and Rig.PARENT.f42R == "f41R"
		and Rig.JOINT.elbow == 146 and Rig.JOINT.knee == 148 and Rig.JOINT.pronation == 82
		and Rig.JOINT.gripBack == 8 and Rig.JOINT.gripTurn == 72 and Rig.JOINT.neckYaw == 74
		and Rig.JOINT.hipFlex == 130, "hierarquia e limites JOINT")
	for arm in [true, false]:
		var ik := Rig.two_bone(Vector3.ZERO, Vector3(0, -.001, 0), Vector3.BACK, .4, .4, arm)
		var middle: Vector3 = ik.middle
		var end: Vector3 = ik.end
		var bend := rad_to_deg(middle.angle_to(end - middle))
		_expect(absf(bend - (146 if arm else 148)) < .01 and middle.z > 0,
			"flexão e plano anatômico: %s" % ("cotovelo" if arm else "joelho"))
	var grip := Rig.grip(Vector3.UP, Vector3.BACK, Vector3.DOWN, Vector3.RIGHT, Vector3.BACK, 1)
	var twisted := Rig.grip(Vector3.UP, Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, 1)
	_expect(Vector3(grip.dir).dot(Vector3.UP) >= -sin(deg_to_rad(8)) - .00001
		and absf(rad_to_deg(twisted.turn)) <= 72.001 and absf(rad_to_deg(twisted.turn)) > 70,
		"gripBack bloqueia lâmina invertida e gripTurn limita a torção")
	var rig := Rig.new(_rest())
	var a := Animator.new(P.clone_pose({"am": 1}))
	var at := {}
	for i in range(200):
		at = a.update(DT)
	var bones := rig.solve(at)
	for side in ["L", "R"]:
		var upper: Vector3 = bones["fo" + side].origin - bones["up" + side].origin
		var lower: Vector3 = bones["ha" + side].origin - bones["fo" + side].origin
		_expect(at.hang == 1 and at.am == 0 and upper.dot(Vector3.DOWN) > .2
			and absf(rad_to_deg(upper.angle_to(lower))) < 7, "parado estica o braço %s" % side)
	_expect(Rig.new().solve(at).is_empty() and Rig.two_bone(Vector3.ZERO, Vector3.DOWN, Vector3.BACK, 0, .3).is_empty(),
		"rig vazio e membro inválido não são resolvidos")


func _hair() -> void:
	var positions := PackedVector3Array([Vector3.ZERO, Vector3(.1, 0, 0), Vector3(.11, 0, 0), Vector3(.11, 0, 0)])
	var folds := PackedVector3Array([Vector3.ZERO, Vector3(0, 1, 0), Vector3(0, 0, .18), Vector3(0, 1, 0)])
	var colors := PackedColorArray([Color.BLACK, Color.BLACK, Color.BLACK, Color.BLACK])
	var weights := Hair.weigh(positions, PackedFloat32Array([3, 3, 3, 1]), folds, colors)
	_expect(weights[0] == 0 and weights[1] == 1 and weights[2] == 1 and weights[3] == 0,
		"cabelo: raiz e pele fixas, tinta acompanha a ponta")
	var spring := Hair.new("shinkai")
	var head := Transform3D.IDENTITY
	_expect(spring.update(DT, head) == Vector3.ZERO, "cabelo em repouso")
	var displacement := Vector3.ZERO
	for i in range(120):
		head.origin.x += 6.0 * DT
		displacement = spring.update(DT, head)
	_expect(displacement.x < -.025 and displacement.length() <= .05001, "cabelo atrasa com velocidade sem passar do alcance")
	_expect(Hair.new("kaizerluz").update(DT, head) == Vector3.ZERO and Hair.weigh(positions, [], folds, colors)[0] == 0,
		"cabelo desativado fora do trio e sem atributos")


func _trunk() -> void:
	var surface := {"position": PackedVector3Array([Vector3(.2, 1.06, .1), Vector3(.55, 1.5, .02)])}
	var s: Dictionary = Trunk.shape_trunk("shinkai", surface)
	var m: Dictionary = Trunk.shape_trunk("mikhail", surface)
	var t: Dictionary = Trunk.shape_trunk("thomas", surface)
	_expect(t.position[0].x > m.position[0].x and m.position[0].x > s.position[0].x
		and s.position[0].x > surface.position[0].x, "perfis de tronco distintos")
	var net := Trunk.shape_net("thomas", {"P": [.55, 1.5, .02]})
	_expect(t.position[1].y < m.position[1].y and is_equal_approx(t.position[1].y, net.P[1])
		and Trunk.shape_trunk("kaizerluz", surface) == surface, "braço de Thomas, mesma deformação na malha e no tecido")


func _props() -> void:
	var props := Props.new()
	var rig := Rig.new(_rest())
	rig.solve(P.NEUTRAL)
	_expect(props.catalog.size() >= 35 and props.prop("spool").has("hold") and props.equip("kazerehai", "rifle"),
		"catálogo de armas e acessórios importado")
	var drawn := props.attachments(rig)
	_expect(drawn.has("hand") and drawn.hand.id == &"kazerehai" and drawn.has("back") and drawn.back.id == &"rifle",
		"arma na mão, rifle nas costas")
	_expect(props.wield(1) and props.attachments(rig).hand.id == &"rifle" and props.attachments(rig).back.id == &"kazerehai",
		"alternância da arma entre mão e costas")
	_expect(props.equip("kazerehai", "pistola") and props.attachments(rig).has("hip")
		and not props.equip("inexistente") and not props.wield(3), "pistola no quadril e equipamento inválido rejeitado")
	_expect(props.accessory(rig, "spool").has("transform") and props.accessory(rig, "ironfoot", "R").has("transform")
		and props.accessory(rig, "shield").has("transform") and props.accessory(rig, "ironfoot", "X").is_empty(),
		"pontos de encaixe de carretel, botas e escudo")
	var config := {"y0": .12, "y1": 1.05, "belt": .22, "r": .02}
	var scabbard := props.solve_sheath(rig, config, 0, false)
	rig.weapon = scabbard
	var fitted := props.solve_sheath(rig, config, DT, true)
	_expect(scabbard.origin != Vector3.ZERO and scabbard.basis.y.z < 0 and props.fit > 0
		and is_equal_approx(fitted.basis.determinant(), 1), "bainha presa à faixa segue a lâmina")
	_expect(props.solve_sheath(Rig.new(), {}, DT, false) == fitted, "bainha conserva estado sem rig")
