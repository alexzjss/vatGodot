extends SceneTree

const Bank := preload("res://scripts/audio/audio_bank.gd")
const Foley := preload("res://scripts/audio/foley.gd")
const Synth := preload("res://scripts/audio/synth.gd")
const Score := preload("res://scripts/audio/score.gd")
const EngineAudio := preload("res://scripts/audio/audio_engine.gd")
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var foley := Foley.new()
	var engine := EngineAudio.new()
	root.add_child(foley)
	root.add_child(engine)
	var takes := 0
	for group: String in Bank.BANK:
		for i in int(Bank.BANK[group]):
			takes += 1
			_check(foley.recording(group, i) != null, Bank.path(group, i))
	_check(Bank.BANK.size() == 41 and takes == 154, "catálogo contém 41 grupos e 154 MP3s")
	_check(foley.recording("wind", 0) == foley.recording("wind", 0), "cache de MP3")
	_check(foley.take("inventado") == -1 and not foley.play("inventado"), "grupo ausente")
	_check(Bank.path("wind", 1).is_empty(), "tomada fora da faixa")
	var last := foley.take("clash")
	for i in 20:
		var index := foley.take("clash")
		_check(index != last, "não repete a tomada imediatamente")
		last = index
	var cut := Foley.timing(2, 2, {"ends": 0.5})
	_check(is_equal_approx(cut.skip, 1.0) and is_equal_approx(cut.len, 0.5), "sincroniza corte ao fim")
	_check(Foley.timing(2, 1, {"at": 1.0, "ends": 0.5}).is_empty(), "janela de foley inválida")
	_check(foley.play("wind", {"loop": true, "dur": 0.04, "lp": 500, "lp1": 900, "wet": 0.5}), "loop filtrado com reverb no driver Dummy")
	_check(not foley.recording("wind", 0).loop, "loop não muda o cache compartilhado")
	_check(Score.THEMES.size() + Score.ALIASES.size() == 50, "50 IDs de trilha")
	_check(Score.theme("engine") == Score.theme("cronos"), "tema alternativo de Cronos")
	_check(Score.bpm(2, "cronos") != Score.bpm(1, "cronos"), "BPM acompanha a fase")
	_check(Score.bpm(4, "cronos") == 72, "BPM de vitória")
	_check(Score.theme("inventado") == Score.BASE, "tema desconhecido usa a base")
	var tone := Synth.render_tone(440, 0.1, 8000)
	_check(tone.size() == 800 and _peak(tone) > 0.01, "PCM puro tem duração e sinal")
	_check(Synth.render_tone(440, 0).is_empty(), "PCM de duração zero")
	var synth := Synth.new(8000, 17)
	engine.start()
	engine.tell(true)
	engine.set_muted(true)
	engine.set_volume("music", 0.25)
	_check(engine.muted and engine.vol.music == 0.25, "mute e volume no driver Dummy")
	_check(_peak(engine.render_music(synth, 1600)) == 0, "silêncio não agenda notas")
	engine.exploration(3, "hollow")
	_check(engine.level == 3 and engine.theme == "wildfight" and engine.beat == 0, "combate no mundo respeita a fase")
	_check(_peak(engine.render_music(synth, 3000)) > 0.01, "trilha adaptativa gera PCM")
	engine.exploration(0, "hollow")
	_check(engine.level == 1 and engine.theme == "wildhollow", "exploração no Vazio")
	var baseline := AudioServer.bus_count - 1
	foley.queue_free()
	engine.queue_free()
	var deadline := Time.get_ticks_msec() + 100
	while Time.get_ticks_msec() < deadline:
		await process_frame
	_check(AudioServer.bus_count == baseline, "limpa buses das tomadas")
	print("Áudio: %d falha(s)." % _failures)
	quit.call_deferred(1 if _failures else 0)


func _peak(samples: PackedVector2Array) -> float:
	var peak := 0.0
	for sample in samples:
		peak = maxf(peak, absf(sample.x))
	return peak


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failures += 1
		push_error(label)
