extends "res://testes/auxiliares/teste_base.gd"

const Sala := preload("res://testes/auxiliares/sala.gd")


func _mapa_do_nivel(indice: int) -> Map:
	var nivel := juntar(LevelManager.LEVEL_SCENES[indice].instantiate())
	return nivel.get_node_or_null("Map") as Map


func _cabe(mapa: Map, caminho: String) -> bool:
	var item := (load(caminho) as PackedScene).instantiate() as Item
	mapa.add_child(item)
	item.deactivate()
	var limites := mapa.get_used_rect()
	var cabe := false
	for y in range(limites.position.y, limites.end.y):
		for x in range(limites.position.x, limites.end.x):
			if not mapa.find_placement_at(item, Vector2(x, y)).is_empty():
				cabe = true
				break
		if cabe:
			break
	item.queue_free()
	return cabe


func test_todos_tem_mapa_e_uma_eadgyth_colocada() -> void:
	for i in LevelManager.LEVEL_SCENES.size():
		var mapa := _mapa_do_nivel(i)
		verdade(mapa != null, "nível %d sem Map" % (i + 1))
		if mapa != null:
			verdade(Sala.jogadora(mapa) != null, "nível %d sem Eadgyth colocada" % (i + 1))


func test_todas_as_armadilhas_cabem_em_todos_os_niveis() -> void:
	for i in LevelManager.LEVEL_SCENES.size():
		var mapa := _mapa_do_nivel(i)
		for cena in ItemsManager.item_change_scenes:
			verdade(_cabe(mapa, cena.resource_path), "%s não cabe no nível %d" % [cena.resource_path, i + 1])


func test_props_podem_ser_recriados_no_reinicio() -> void:
	for i in LevelManager.LEVEL_SCENES.size():
		var nivel := juntar(LevelManager.LEVEL_SCENES[i].instantiate())
		for prop in get_tree().get_nodes_in_group("props"):
			if nivel.is_ancestor_of(prop):
				verdade(prop is Node2D, "%s não é Node2D" % prop.name)
				falso(prop.scene_file_path.is_empty(), "%s não tem cena de origem" % prop.name)


func test_candelabro_parte_e_tem_pausa_entre_golpes() -> void:
	var candelabro := criar_cena("res://src/levels/props/chandelier/chandelier.tscn") as Chandelier
	candelabro.activate()
	var inicial := candelabro.durability
	candelabro.lose_durability()
	candelabro.lose_durability()
	igual(candelabro.durability, inicial - 1, "o segundo golpe seguido não conta")
	while candelabro.durability > 0:
		candelabro.can_take_hit = true
		candelabro.lose_durability()
	verdade(candelabro.lights_joint.node_a.is_empty(), "solta-se do teto")


func test_alcapao_partido_liga_a_luz() -> void:
	var feixe := criar_cena("res://src/levels/props/sunlight_beam/sunlight_beam.tscn") as SunlightBeam
	falso(feixe.sunlight.can_do_damage, "começa apagada")
	while feixe.durability > 0:
		feixe.can_take_hit = true
		feixe.lose_durability()
	verdade(feixe.sunlight.can_do_damage, "luz ligada")
	falso(feixe.trapdoor.visible, "alçapão escondido")


func test_tocha_queima_uma_vez() -> void:
	var mapa := Sala.criar(self)
	var eadgyth := Sala.jogadora(mapa)
	var tocha := criar_cena("res://src/levels/props/torch/torch.tscn") as Torch
	tocha.activate()
	tocha._on_touch_area_body_entered(eadgyth.body_lower)
	perto(eadgyth.damage_taken, 0.0, "não queima o morcego")
	eadgyth.is_active = true
	tocha._on_touch_area_body_entered(eadgyth.body_lower)
	tocha._on_touch_area_body_entered(eadgyth.body_lower)
	perto(eadgyth.damage_taken, Torch.DAMAGE, "queima uma vez")


func test_cacador_segue_os_estados() -> void:
	esperar_erro("invalid transition")
	var cacador := criar_cena("res://src/levels/props/hunter/hunter.tscn") as Hunter
	igual(cacador.get_state(), Hunter.StateId.SITTING, "começa sentado")
	falso(cacador.state_machine.transition_to(Hunter.StateId.SHOOTING), "não dispara sentado")
	cacador.activate()
	cacador.alert()
	igual(cacador.get_state(), Hunter.StateId.GETTING_READY, "levanta-se")
	cacador.deactivate()
	igual(cacador.get_state(), Hunter.StateId.SITTING, "o reinício volta a sentá-lo")
