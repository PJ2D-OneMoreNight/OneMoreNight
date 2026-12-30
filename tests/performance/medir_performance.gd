extends Node
## Enche cada nível de armadilhas, começa a run e mede os FPS e o tempo de física.
## Abrir medir_performance.tscn e carregar em F6. O resultado sai na consola e num CSV,
## para comparar dispositivos. Não passa nem falha: só mede.

const DadosDeTeste := preload("res://testes/auxiliares/dados_de_teste.gd")
const CENA_LEVEL_MENU: String = "res://src/menus/level_menu/level_menu.tscn"
## Segundos à espera que o morcego chegue e os shaders compilem, sem medir.
const AQUECIMENTO: float = 3.0
const COLUNAS: String = "dispositivo;nivel;armadilhas;fps_medio;fps_1_por_cento_pior;frame_ms_maximo;fisica_ms_media;fisica_ms_maxima;draw_calls_maximo"

@export var segundos_por_nivel: float = 10.0
## Armadilhas a tentar colocar, à vez entre os 7 tipos.
@export var armadilhas: int = 14
@export var bloodied: bool = false


func _ready() -> void:
	if not DadosDeTeste.isolar():
		printerr("Não foi possível separar os dados de teste. Nada foi medido.")
		get_tree().quit(2)
		return
	DadosDeTeste.repor_estado()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	seed(1)

	var linhas: Array[String] = [COLUNAS]
	print("\n", COLUNAS)
	for indice in LevelManager.LEVEL_SCENES.size():
		var linha := await _medir_nivel(indice)
		linhas.append(linha)
		print(linha)

	var caminho := "user://performance.csv"
	var ficheiro := FileAccess.open(caminho, FileAccess.WRITE)
	if ficheiro == null:
		printerr("Não foi possível guardar o CSV.")
	else:
		ficheiro.store_string("\n".join(linhas) + "\n")
		ficheiro.close()
		print("\nGuardado em ", ProjectSettings.globalize_path(caminho))
	get_tree().quit()


func _medir_nivel(indice: int) -> String:
	LevelManager.start_new_run()
	LevelManager.current_level_index = indice
	LevelManager.current_level_number = indice + 1
	var menu := (load(CENA_LEVEL_MENU) as PackedScene).instantiate() as LevelMenu
	menu.sandbox_mode = true
	add_child(menu)
	await get_tree().process_frame
	var colocadas := _encher(menu.map)
	menu.start()
	await get_tree().create_timer(AQUECIMENTO, true, false, true).timeout

	var frames: Array[float] = []
	var fisica: Array[float] = []
	var draw_calls := 0
	var anterior := Time.get_ticks_usec()
	var fim := anterior + int(segundos_por_nivel * 1_000_000.0)
	while anterior < fim:
		await get_tree().process_frame
		var agora := Time.get_ticks_usec()
		frames.append((agora - anterior) / 1000.0)
		anterior = agora
		fisica.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		draw_calls = maxi(draw_calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	menu.queue_free()
	await get_tree().process_frame

	frames.sort()
	var piores := frames.slice(int(frames.size() * 0.99))
	return ";".join([
		OS.get_model_name() if OS.has_feature("mobile") else OS.get_processor_name(),
		str(indice + 1),
		str(colocadas),
		"%.1f" % (1000.0 / _media(frames)),
		"%.1f" % (1000.0 / _media(piores)),
		"%.1f" % frames[-1],
		"%.2f" % _media(fisica),
		"%.2f" % fisica.max(),
		str(draw_calls),
	])


## Coloca as armadilhas em sítios válidos ao acaso (sempre os mesmos, por causa do seed).
func _encher(mapa: Map) -> int:
	var limites := mapa.get_used_rect()
	var colocadas := 0
	for i in armadilhas:
		var cena: PackedScene = ItemsManager.item_change_scenes[i % ItemsManager.item_change_scenes.size()]
		if bloodied:
			cena = ItemsManager.get_bloodied_version(cena)
		var item := cena.instantiate() as Item
		mapa.add_child(item)
		item.deactivate()
		var colocado := false
		for tentativa in 400:
			var celula := limites.position + Vector2i(randi() % limites.size.x, randi() % limites.size.y)
			var sitio := mapa.find_placement_at(item, celula)
			if not sitio.is_empty():
				colocado = mapa.place_item(item, sitio["cell"], sitio["rotation"])
				break
		if colocado:
			colocadas += 1
		else:
			item.queue_free()
	return colocadas


func _media(valores: Array) -> float:
	var soma := 0.0
	for valor: float in valores:
		soma += valor
	return soma / maxi(valores.size(), 1)
