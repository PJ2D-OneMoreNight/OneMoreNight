extends "res://testes/auxiliares/teste_base.gd"

const ALHO_BLOODIED: String = "res://src/items/bloodied/garlic/bloodied_garlic.tscn"

var inventario: Inventory


func antes_de_cada() -> void:
	inventario = criar_cena("res://src/inventory/inventory.tscn") as Inventory
	inventario.populate(ItemsManager.item_scenes)
	await esperar_frames(1)


func _botao(prateleira: int) -> Button:
	return inventario._get_swap_button(inventario._get_shelf_slots()[prateleira])


func test_quatro_itens_por_ordem() -> void:
	var spawners := inventario.get_item_spawners()
	igual(spawners.size(), 4, "quantidade")
	for i in spawners.size():
		igual(spawners[i].item_scene, ItemsManager.item_scenes[i], "prateleira %d" % i)
		verdade(spawners[i].texture_normal != null, "prateleira %d sem imagem" % i)


func test_encher_outra_vez_nao_duplica() -> void:
	inventario.clear_item_spawners()
	igual(inventario.get_item_spawners().size(), 0, "vazio")
	inventario.populate(ItemsManager.item_scenes)
	igual(inventario.get_item_spawners().size(), 4, "cheio outra vez")


func test_itens_a_mais_da_erro() -> void:
	esperar_erro("item list cannot contain more than")
	inventario.clear_item_spawners()
	inventario.populate(ItemsManager.item_change_scenes)
	igual(inventario.get_item_spawners().size(), 0, "não enche")


func test_desligar_e_ligar() -> void:
	inventario.disable()
	verdade(inventario.start_button.disabled, "botão Start")
	verdade(inventario.get_item_spawners().all(func(s: ItemSpawner) -> bool: return s.disabled), "prateleiras")
	inventario.enable()
	falso(inventario.start_button.disabled, "botão Start")
	falso(inventario.get_item_spawners().any(func(s: ItemSpawner) -> bool: return s.disabled), "prateleiras")


func test_botao_bloodied_so_com_sangue() -> void:
	inventario.set_bloodied_swap_visible(true)
	verdade(_botao(0).visible, "visível")
	verdade(_botao(0).disabled, "sem sangue não dá")
	DamageManager.add_damage(2500.0)
	inventario.set_bloodied_swap_visible(true)
	falso(_botao(0).disabled, "com sangue dá")
	igual(BloodiedSwapButton.get_affordable_count(), 2, "dá para dois")
	inventario.set_bloodied_swap_visible(false)
	falso(_botao(0).visible, "escondido fora da troca")


func test_trocar_para_bloodied_e_voltar() -> void:
	DamageManager.add_damage(1000.0)
	inventario.set_bloodied_swap_visible(true)
	_botao(0).pressed.emit()
	igual(inventario.get_item_spawners()[0].item_scene.resource_path, ALHO_BLOODIED, "item na prateleira")
	igual(ItemsManager.item_scenes[0].resource_path, ALHO_BLOODIED, "item guardado")
	igual(DamageManager.get_blood(), 0, "sangue gasto")
	verdade(_botao(0).disabled, "bloqueado logo a seguir")
	_botao(0).pressed.emit()
	igual(ItemsManager.item_scenes[0].resource_path, ALHO_BLOODIED, "dois cliques seguidos não desfazem")
	await get_tree().create_timer(inventario.swap_cooldown + 0.1, true, false, true).timeout
	_botao(0).pressed.emit()
	falso(ItemsManager.is_bloodied(ItemsManager.item_scenes[0]), "voltou ao normal")
	igual(DamageManager.get_blood(), 1000, "sangue devolvido")
	await get_tree().create_timer(inventario.swap_cooldown + 0.1, true, false, true).timeout


## Nós criados e nunca apagados ocupam memória até o jogo fechar.
func test_encher_nao_deixa_nos_perdidos() -> void:
	inventario.clear_item_spawners()
	await esperar_frames(3)
	var antes := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for i in 3:
		inventario.populate(ItemsManager.item_scenes)
		await esperar_frames(3)
		inventario.clear_item_spawners()
		await esperar_frames(3)
	var depois := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	igual(depois - antes, 0, "nós perdidos ao encher 3 vezes")
