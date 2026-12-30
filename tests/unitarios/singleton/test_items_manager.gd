extends "res://testes/auxiliares/teste_base.gd"

const ALHO: PackedScene = preload("res://src/items/garlic/garlic.tscn")
const ALHO_BLOODIED: PackedScene = preload("res://src/items/bloodied/garlic/bloodied_garlic.tscn")
const CACADEIRA: PackedScene = preload("res://src/items/shotgun/shotgun.tscn")


func test_todos_os_itens_tem_versao_bloodied() -> void:
	for cena in ItemsManager.item_change_scenes:
		var bloodied := ItemsManager.get_bloodied_version(cena)
		verdade(bloodied != null, "%s sem versão bloodied" % cena.resource_path)
		verdade(ItemsManager.is_bloodied(bloodied), "devia ser bloodied")
		igual(ItemsManager.get_normal_version(bloodied), cena, "volta ao normal")


func test_versoes_de_null() -> void:
	falso(ItemsManager.is_bloodied(null), "null não é bloodied")
	verdade(ItemsManager.get_toggled_version(null) == null, "null não tem outra versão")


func test_comprar_bloodied_custa_sangue() -> void:
	DamageManager.add_damage(1500.0)
	igual(ItemsManager.toggle_bloodied(0), ALHO_BLOODIED, "item novo")
	igual(ItemsManager.item_scenes[0], ALHO_BLOODIED, "fica no inventário")
	igual(DamageManager.get_blood(), 500, "sangue que sobra")


func test_sem_sangue_nao_compra() -> void:
	DamageManager.add_damage(999.0)
	verdade(ItemsManager.toggle_bloodied(0) == null, "não devia comprar")
	igual(ItemsManager.item_scenes[0], ALHO, "o item fica igual")
	igual(DamageManager.get_blood(), 999, "o sangue fica igual")


func test_desfazer_compra_devolve_sangue() -> void:
	DamageManager.add_damage(1000.0)
	ItemsManager.toggle_bloodied(0)
	igual(ItemsManager.toggle_bloodied(0), ALHO, "volta ao normal")
	igual(DamageManager.get_blood(), 1000, "sangue devolvido")


func test_depois_de_confirmar_nao_devolve() -> void:
	DamageManager.add_damage(1000.0)
	ItemsManager.toggle_bloodied(0)
	ItemsManager.confirm_bloodied_purchases()
	ItemsManager.toggle_bloodied(0)
	igual(DamageManager.get_blood(), 0, "a compra já era definitiva")


func test_trocar_item_acabado_de_comprar_devolve_sangue() -> void:
	DamageManager.add_damage(1000.0)
	ItemsManager.toggle_bloodied(0)
	ItemsManager.set_item_scene(0, CACADEIRA)
	igual(DamageManager.get_blood(), 1000, "sangue devolvido")
	igual(ItemsManager.item_scenes[0], CACADEIRA, "item trocado")


func test_bloodied_gratis_no_modo_debug() -> void:
	DebugManager.free_bloodied = true
	verdade(ItemsManager.toggle_bloodied(0) == null, "grátis só com o modo debug ligado")
	DebugManager.debug_mode = true
	igual(ItemsManager.toggle_bloodied(0), ALHO_BLOODIED, "grátis em debug")
	ItemsManager.toggle_bloodied(0)
	igual(DamageManager.get_blood(), 0, "desfazer não pode dar sangue")


func test_indice_invalido_da_erro() -> void:
	esperar_erro("no item in inventory slot")
	verdade(ItemsManager.toggle_bloodied(-1) == null, "índice negativo")
	verdade(ItemsManager.toggle_bloodied(4) == null, "índice a mais")


func test_inventario_aleatorio_sem_repetidos() -> void:
	for tentativa in 50:
		ItemsManager.randomize_inventory()
		var vistos := {}
		for cena in ItemsManager.item_scenes:
			vistos[cena.resource_path] = true
		if vistos.size() != ItemsManager.INVENTORY_DEFAULT_SIZE:
			verdade(false, "itens repetidos ou em falta: %s" % [vistos.keys()])
			return
	verdade(true, "sem repetidos")


func test_ter_o_bloodied_exclui_o_normal() -> void:
	var excluidos: Array[PackedScene] = [ALHO_BLOODIED]
	var total := ItemsManager.item_change_scenes.size() - 1
	var oferecidos := ItemsManager.get_random_item_scenes(excluidos, total)
	igual(oferecidos.size(), total, "quantidade")
	falso(oferecidos.has(ALHO), "o alho normal não devia aparecer")
	igual(excluidos.size(), 1, "a lista de quem chama não muda")


func test_pedir_itens_a_mais_da_erro() -> void:
	esperar_erro("not enough available item scenes")
	verdade(ItemsManager.get_random_item_scenes([], 99).is_empty(), "devia vir vazio")
