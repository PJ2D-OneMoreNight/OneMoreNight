extends "res://testes/auxiliares/teste_base.gd"
## SlowMotion, TutorialManager, SettingsManager e BloodManager.

const SFX_PITCH: Script = preload("res://src/audio/sfx_pitch.gd")


func test_camara_lenta_so_na_primeira_vez_de_cada_tipo() -> void:
	var ticks := Engine.physics_ticks_per_second
	var alho_a := juntar(load("res://src/items/garlic/garlic.tscn").instantiate())
	var alho_b := juntar(load("res://src/items/garlic/garlic.tscn").instantiate())
	SlowMotion.register_hit(alho_a)
	perto(Engine.time_scale, SlowMotion.SLOW_TIME_SCALE, "abranda")
	igual(Engine.physics_ticks_per_second, ticks * 2, "mais passos de física")
	SlowMotion._stop_slow_motion()
	SlowMotion.register_hit(alho_b)
	perto(Engine.time_scale, 1.0, "outro alho não abranda")
	SlowMotion.reset()
	SlowMotion.register_hit(alho_b)
	perto(Engine.time_scale, SlowMotion.SLOW_TIME_SCALE, "depois do reset volta a abrandar")
	SlowMotion.reset()
	igual(Engine.physics_ticks_per_second, ticks, "física reposta")


func test_camara_lenta_acaba_sozinha() -> void:
	SlowMotion.register_hit(self)
	await get_tree().create_timer(SlowMotion.SLOW_DURATION + 0.2, true, false, true).timeout
	perto(Engine.time_scale, 1.0, "velocidade normal")


func test_camara_lenta_ignora_null() -> void:
	SlowMotion.register_hit(null)
	perto(Engine.time_scale, 1.0, "velocidade normal")


func test_tutoriais_vistos() -> void:
	falso(TutorialManager.is_seen(TutorialManager.PLACEMENT), "começa por ver")
	TutorialManager.mark_seen(TutorialManager.PLACEMENT)
	TutorialManager.mark_played()
	verdade(TutorialManager.is_seen(TutorialManager.PLACEMENT), "fica visto")
	falso(TutorialManager.is_seen(TutorialManager.BLOODIED), "os outros não")
	TutorialManager.reset()
	falso(TutorialManager.is_seen(TutorialManager.PLACEMENT), "o reset esquece")
	verdade(TutorialManager.has_played(), "o reset não esquece que já jogou")


func test_volume_ida_e_volta() -> void:
	for bus: StringName in SettingsManager.BUS_NAMES:
		var original := SettingsManager.get_volume(bus)
		for valor in [0.0, 35.0, 100.0]:
			SettingsManager.set_volume(bus, valor)
			perto(SettingsManager.get_volume(bus), valor, "volume de %s" % bus)
		SettingsManager.set_volume(bus, original)


func test_volume_invalido_da_erro() -> void:
	esperar_erro("volume must be between 0 and 100")
	esperar_erro("unknown audio setting")
	var original := SettingsManager.get_volume(&"master")
	SettingsManager.set_volume(&"master", 150.0)
	SettingsManager.set_volume(&"master", NAN)
	SettingsManager.set_volume(&"nao_existe", 50.0)
	perto(SettingsManager.get_volume(&"master"), original, "fica igual")


func test_sangue_reutilizado_volta_limpo() -> void:
	var mancha := BloodManager.spawn_blood_spatter()
	add_child(mancha)
	mancha.position = Vector2(50, 50)
	mancha.scale = Vector2(3, 3)
	var guardadas := BloodManager._spatter_pool.size()
	BloodManager.release_blood_spatter(mancha)
	BloodManager.release_blood_spatter(mancha)
	igual(BloodManager._spatter_pool.size(), guardadas + 1, "não entra duas vezes")
	igual(mancha.position, Vector2.ZERO, "posição reposta")
	igual(mancha.scale, Vector2.ONE, "escala reposta")
	verdade(mancha.get_parent() == null, "sai da árvore")


func test_sfx_nunca_repete_o_pitch_seguido() -> void:
	var som := juntar(AudioStreamPlayer.new())
	var anterior := -1.0
	for i in 200:
		var pitch: float = SFX_PITCH._next_pitch_scale(som, SFX_PITCH.PITCH_POOL)
		if is_equal_approx(pitch, anterior):
			verdade(false, "repetiu %s" % pitch)
			return
		anterior = pitch
	verdade(true, "sem repetições")
