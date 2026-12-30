extends Node
## Enche cada nível de armadilhas, começa a run e mede os FPS e o tempo de física.
## Não passa nem falha: só mede. Não guarda nada no dispositivo.
## [br]- No editor: abrir medir_performance.tscn e carregar em F6. Os resultados saem no Output.
## [br]- Android: exportar o preset "Android performance". Os resultados ficam no ecrã até se tocar.

const CENA_LEVEL_MENU: String = "res://src/menus/level_menu/level_menu.tscn"
## Segundos à espera que o morcego chegue e os shaders compilem, sem medir.
const AQUECIMENTO: float = 3.0
## Segundos em que os resultados ignoram toques, para não fecharem sem querer.
const ESPERA_PARA_FECHAR: float = 1.5
const CAMADA: int = 120
const MEDIDAS: Array[String] = [
	"Armadilhas", "FPS médio", "FPS 1% pior", "Frame máx. (ms)", "Física média (ms)", "Física máx. (ms)",
	"Processo médio (ms)", "Draw calls máx.",
]

@export var segundos_por_nivel: float = 10.0
## Armadilhas a tentar colocar, à vez entre os 7 tipos.
@export var armadilhas: int = 14
@export var bloodied: bool = false

var _camada: CanvasLayer
var _pode_fechar: bool = false


func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.screen_set_keep_on(true)
	Engine.max_fps = 0
	_bloquear_toques()

	var niveis: Array[PackedStringArray] = []
	for indice in LevelManager.LEVEL_SCENES.size():
		print("A medir o nível %d..." % (indice + 1))
		niveis.append(await _medir_nivel(indice))

	_escrever_resultados(niveis)
	if OS.has_feature("editor"):
		get_tree().quit()
		return
	_mostrar_resultados(niveis)
	await get_tree().create_timer(ESPERA_PARA_FECHAR).timeout
	_pode_fechar = true


func _input(event: InputEvent) -> void:
	if _pode_fechar and (event is InputEventScreenTouch or event is InputEventMouseButton) and event.is_pressed():
		get_tree().quit()


func _medir_nivel(indice: int) -> PackedStringArray:
	LevelManager.start_new_run()
	DamageManager.start_new_run()
	LevelManager.current_level_index = indice
	LevelManager.current_level_number = indice + 1
	var menu := (load(CENA_LEVEL_MENU) as PackedScene).instantiate() as LevelMenu
	# O modo sandbox não guarda conquistas nem tutoriais.
	menu.sandbox_mode = true
	add_child(menu)
	await get_tree().process_frame
	var colocadas := _encher(menu.map)
	menu.start()
	await _esperar(menu, AQUECIMENTO)

	var frames: Array[float] = []
	var fisica: Array[float] = []
	var processo: Array[float] = []
	var draw_calls := 0
	var anterior := Time.get_ticks_usec()
	var fim := anterior + int(segundos_por_nivel * 1_000_000.0)
	while anterior < fim:
		await get_tree().process_frame
		_manter_run(menu)
		var agora := Time.get_ticks_usec()
		frames.append((agora - anterior) / 1000.0)
		anterior = agora
		fisica.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		processo.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		draw_calls = maxi(draw_calls, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	menu.queue_free()
	await get_tree().process_frame

	frames.sort()
	var piores := frames.slice(int(frames.size() * 0.99))
	return PackedStringArray([
		str(colocadas),
		"%.1f" % (1000.0 / _media(frames)),
		"%.1f" % (1000.0 / _media(piores)),
		"%.1f" % frames[-1],
		"%.2f" % _media(fisica),
		"%.2f" % fisica.max(),
		"%.2f" % _media(processo),
		str(draw_calls),
	])


func _esperar(menu: LevelMenu, segundos: float) -> void:
	var fim := Time.get_ticks_msec() + int(segundos * 1000.0)
	while Time.get_ticks_msec() < fim:
		await get_tree().process_frame
		_manter_run(menu)


## Sem isto, a run reiniciava quando a Eadgyth ficasse parada 5 segundos, e media-se um nível parado.
func _manter_run(menu: LevelMenu) -> void:
	menu.player_idle_time = 0.0


## Coloca as armadilhas em sítios válidos ao acaso (sempre os mesmos em cada nível).
func _encher(mapa: Map) -> int:
	var limites := mapa.get_used_rect()
	var colocadas := 0
	# Gerador próprio: o do jogo também é usado por outras coisas e mudava os sítios.
	var sorte := RandomNumberGenerator.new()
	sorte.seed = 1
	for i in armadilhas:
		var cena: PackedScene = ItemsManager.item_change_scenes[i % ItemsManager.item_change_scenes.size()]
		if bloodied:
			cena = ItemsManager.get_bloodied_version(cena)
		var item := cena.instantiate() as Item
		if item is BloodiedShotgun:
			# O tiro instável dava uma conquista a sério.
			item.unstable_shot_chance = 0.0
		mapa.add_child(item)
		item.deactivate()
		var colocado := false
		for tentativa in 400:
			var celula := limites.position + Vector2i(
				sorte.randi_range(0, limites.size.x - 1), sorte.randi_range(0, limites.size.y - 1)
			)
			var sitio := mapa.find_placement_at(item, celula)
			if not sitio.is_empty():
				colocado = mapa.place_item(item, sitio["cell"], sitio["rotation"])
				break
		if colocado:
			colocadas += 1
		else:
			item.queue_free()
	return colocadas


#region Resultados

## Camada transparente por cima do jogo: um toque nos botões estragava a medição.
func _bloquear_toques() -> void:
	_camada = CanvasLayer.new()
	_camada.layer = CAMADA
	add_child(_camada)
	var bloqueio := Control.new()
	bloqueio.set_anchors_preset(Control.PRESET_FULL_RECT)
	_camada.add_child(bloqueio)


func _dispositivo() -> String:
	var modelo := OS.get_model_name() if OS.has_feature("mobile") else OS.get_processor_name()
	var texto := "%s, %s" % [modelo, RenderingServer.get_video_adapter_name()]
	var hz := DisplayServer.screen_get_refresh_rate()
	# Alguns sistemas não indicam a taxa do ecrã.
	if hz > 0.0:
		texto += ", ecrã a %d Hz" % roundi(hz)
	return texto


func _escrever_resultados(niveis: Array[PackedStringArray]) -> void:
	print("\nResultados: ", _dispositivo())
	print("nivel;", ";".join(MEDIDAS))
	for i in niveis.size():
		print(i + 1, ";", ";".join(niveis[i]))


func _mostrar_resultados(niveis: Array[PackedStringArray]) -> void:
	var fundo := ColorRect.new()
	fundo.color = Color(0.08, 0.08, 0.1)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_camada.add_child(fundo)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	fundo.add_child(centro)
	var coluna := VBoxContainer.new()
	coluna.add_theme_constant_override("separation", 20)
	centro.add_child(coluna)

	coluna.add_child(_texto(_dispositivo(), 24))
	var tabela := GridContainer.new()
	tabela.columns = niveis.size() + 1
	tabela.add_theme_constant_override("h_separation", 60)
	tabela.add_theme_constant_override("v_separation", 8)
	coluna.add_child(tabela)
	tabela.add_child(_texto("", 28))
	for i in niveis.size():
		tabela.add_child(_texto("Nível %d" % (i + 1), 28))
	for medida in MEDIDAS.size():
		tabela.add_child(_texto(MEDIDAS[medida], 28))
		for nivel in niveis:
			tabela.add_child(_texto(nivel[medida], 28))
	coluna.add_child(_texto("Tira uma captura de ecrã e toca para fechar.", 24))


func _texto(conteudo: String, tamanho: int) -> Label:
	var texto := Label.new()
	texto.text = conteudo
	texto.add_theme_font_size_override("font_size", tamanho)
	return texto


func _media(valores: Array[float]) -> float:
	var soma := 0.0
	for valor in valores:
		soma += valor
	return soma / maxi(valores.size(), 1)

#endregion
