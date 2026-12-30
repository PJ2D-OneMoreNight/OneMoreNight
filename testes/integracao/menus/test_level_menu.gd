extends "res://testes/auxiliares/teste_base.gd"

const CENA: String = "res://src/menus/level_menu/level_menu.tscn"
const ALHO: String = "res://src/items/garlic/garlic.tscn"

var menu: LevelMenu


func antes_de_cada() -> void:
	for tutorial in [
		TutorialManager.PLACEMENT, TutorialManager.FIRST_START, TutorialManager.LAST_RESTART,
		TutorialManager.ITEM_SWAP, TutorialManager.BLOODIED, TutorialManager.FIRST_WIN,
	]:
		TutorialManager.mark_seen(tutorial)


## O modo sandbox salta as animações entre níveis. Depois desliga-se para testar as regras normais.
func _abrir() -> void:
	menu = (load(CENA) as PackedScene).instantiate() as LevelMenu
	menu.sandbox_mode = true
	juntar(menu)
	await esperar_frames(2)
	menu.sandbox_mode = false


## Coloca um item novo no primeiro sítio livre.
func _colocar(caminho: String) -> Item:
	var item := (load(caminho) as PackedScene).instantiate() as Item
	menu.map.add_child(item)
	item.deactivate()
	var limites := menu.map.get_used_rect()
	for y in range(limites.position.y, limites.end.y):
		for x in range(limites.position.x, limites.end.x):
			var sitio := menu.map.find_placement_at(item, Vector2(x, y))
			if not sitio.is_empty():
				menu.map.place_item(item, sitio["cell"], sitio["rotation"])
				return item
	return null


func test_comecar_ativa_os_itens() -> void:
	await _abrir()
	var alho := _colocar(ALHO)
	menu.start()
	verdade(menu.has_started, "começou")
	verdade(alho.active, "o alho está ativo")
	verdade(menu.running_hud.visible, "HUD da run")
	falso(menu.placement_hud.visible, "HUD de colocação escondido")


func test_repetir_a_armadilha_baixa_o_multiplicador() -> void:
	await _abrir()
	var primeiro := _colocar(ALHO)
	menu._update_item_multipliers()
	var base := primeiro.multiplier
	var segundo := _colocar(ALHO)
	menu._update_item_multipliers()
	perto(primeiro.multiplier, base - primeiro.multiplier_reduction, "o primeiro baixa")
	perto(segundo.multiplier, primeiro.multiplier, "ficam iguais")


func test_multiplicador_nunca_baixa_de_meio() -> void:
	await _abrir()
	menu.item_base_multipliers[ALHO] = 0.52
	for i in 5:
		_colocar(ALHO)
	menu._update_item_multipliers()
	for item in menu.map.placed_items:
		if item is Garlic:
			perto(item.multiplier, 0.5, "mínimo")


func test_reiniciar_repoe_itens_e_pontos() -> void:
	await _abrir()
	var alho := _colocar(ALHO)
	var celula := alho.grid_position
	menu.start()
	DamageManager.add_damage(400.0)
	menu._on_player_took_damage(400.0)
	alho.lose_durability()
	menu._on_restart_button_pressed()
	await esperar_frames(2)
	falso(menu.has_started, "volta à colocação")
	perto(DamageManager.score, 0.0, "pontos")
	igual(LevelManager.restarts_used_this_level, 1, "gasta um reinício")
	igual(menu.map.placed_items.size(), 2, "a Eadgyth e o alho")
	var novo := menu.map.get_item_at_cell(celula)
	verdade(novo is Garlic and novo.durability == novo.max_durability, "alho novo no mesmo sítio")


func test_so_avanca_depois_do_objetivo() -> void:
	await _abrir()
	menu.start()
	menu._on_player_took_damage(menu.damage_target - 1.0)
	falso(menu.level_completed, "falta 1")
	verdade(menu.running_hud.next_level_button.disabled, "botão bloqueado")
	menu._on_player_took_damage(menu.damage_target)
	verdade(menu.level_completed, "objetivo cumprido")
	falso(menu.running_hud.next_level_button.disabled, "botão livre")
	igual(menu.current_rank, "D", "rank")


func test_sem_reinicios_acaba_a_run() -> void:
	await _abrir()
	menu.start()
	for i in LevelManager.MAX_RESTARTS_PER_LEVEL:
		menu._on_restart_button_pressed()
		await esperar_frames(2)
		menu.start()
	DamageManager.add_damage(250.0)
	menu._on_restart_button_pressed()
	await esperar_frames(3)
	igual(get_tree().current_scene.scene_file_path, LevelMenu.LOSE_SCENE_PATH, "ecrã de derrota")
	igual(DamageManager.highscores, [250.0] as Array[float], "highscore guardado")


func test_ultimo_nivel_abre_o_ecra_de_vitoria() -> void:
	LevelManager.current_level_index = 2
	LevelManager.current_level_number = 3
	LevelManager._pick_next_level()
	await _abrir()
	menu.start()
	DamageManager.add_damage(menu.damage_target)
	menu._on_player_took_damage(menu.damage_target)
	menu._on_next_level_button_pressed()
	await esperar_frames(3)
	igual(get_tree().current_scene.scene_file_path, LevelMenu.WIN_SCENE_PATH, "ecrã de vitória")
	verdade(AchievementManager.is_unlocked(AchievementManager.GAME_COMPLETED_ID), "conquista")


func test_mudar_controlos_com_item_na_mao() -> void:
	await _abrir()
	menu.inventory.get_item_spawners()[0].spawn_item()
	verdade(is_instance_valid(menu.dragging_item), "item na mão")
	var novo := LevelMenu.PlacementStyle.DRAG_AND_DROP
	if menu.placement_style == novo:
		novo = LevelMenu.PlacementStyle.CLASSIC
	menu._on_control_method_changed(novo)
	await esperar_frames(2)
	falso(is_instance_valid(menu.dragging_item), "larga o item")
	igual(menu.map.placed_items.size(), 1, "não fica nada a mais no mapa")


## Passagem completa do nível 1 para o 2, com as animações. Precisa de uma janela, porque
## o jogo tira uma fotografia ao nível.
func test_passagem_de_nivel_completa() -> void:
	if DisplayServer.get_name() == "headless":
		saltar("precisa de janela (correr sem --headless)")
		return
	menu = (load(CENA) as PackedScene).instantiate() as LevelMenu
	juntar(menu)
	verdade(await esperar_ate(func() -> bool: return not menu.is_transitioning, 15.0), "nível 1 pronto")
	menu.start()
	DamageManager.add_damage(1300.0)
	menu._on_player_took_damage(1300.0)
	menu._on_next_level_button_pressed()
	verdade(await esperar_ate(func() -> bool: return menu.item_change_layer.visible, 40.0), "abre a troca de itens")
	igual(LevelManager.current_level_number, 2, "nível 2")
	igual(DamageManager.get_blood(), 300, "pagou o objetivo em sangue")
	menu._on_item_change_finished(false)
	falso(menu.is_transitioning, "já se pode jogar")
	verdade(menu.map != null, "mapa do nível 2 carregado")
