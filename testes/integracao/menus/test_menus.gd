extends "res://testes/auxiliares/teste_base.gd"

const MENU_PRINCIPAL: String = "res://src/menus/main_menu/main_menu.tscn"


func _abrir_como_cena(caminho: String) -> Node:
	get_tree().change_scene_to_file(caminho)
	await esperar_frames(3)
	return get_tree().current_scene


## Volta a uma cena vazia, para o menu aberto não ficar a correr nos testes seguintes.
func depois_de_cada() -> void:
	get_tree().paused = false
	var vazia := PackedScene.new()
	var raiz := Node.new()
	raiz.name = "CenaVazia"
	vazia.pack(raiz)
	raiz.free()
	get_tree().change_scene_to_packed(vazia)
	await esperar_frames(3)


func test_menu_principal_comeca_run_nova() -> void:
	DamageManager.add_damage(500.0)
	var menu := await _abrir_como_cena(MENU_PRINCIPAL)
	menu._open_level()
	await esperar_frames(3)
	perto(DamageManager.score, 0.0, "pontos a zero")
	igual(LevelManager.current_level_number, 1, "nível 1")
	igual(ItemsManager.item_scenes.size(), 4, "quatro itens")
	verdade(get_tree().current_scene.scene_file_path.contains("first_cutscene"), "abre a cutscene")


func test_tutorial_so_aparece_depois_de_jogar() -> void:
	var menu := await _abrir_como_cena(MENU_PRINCIPAL)
	falso(menu.tutorial_button.visible, "antes de jogar")
	TutorialManager.mark_played()
	menu = await _abrir_como_cena(MENU_PRINCIPAL)
	verdade(menu.tutorial_button.visible, "depois de jogar")


func test_voltar_do_ecra_de_derrota() -> void:
	var menu := await _abrir_como_cena(LevelMenu.LOSE_SCENE_PATH)
	menu.back_button.pressed.emit()
	await esperar_frames(3)
	igual(get_tree().current_scene.scene_file_path, MENU_PRINCIPAL, "menu principal")


func test_voltar_do_ecra_de_vitoria() -> void:
	var menu := await _abrir_como_cena(LevelMenu.WIN_SCENE_PATH)
	menu._on_back_button_pressed()
	await esperar_frames(3)
	igual(get_tree().current_scene.scene_file_path, MENU_PRINCIPAL, "menu principal")


func test_voltar_da_sandbox() -> void:
	var sandbox := await _abrir_como_cena("res://src/menus/sandbox/sandbox.tscn")
	sandbox.back_button.pressed.emit()
	await esperar_frames(3)
	igual(get_tree().current_scene.scene_file_path, MENU_PRINCIPAL, "menu principal")
