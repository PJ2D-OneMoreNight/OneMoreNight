extends "res://testes/auxiliares/teste_base.gd"
## A Eadgyth cai de verdade em cima das armadilhas, com a física a correr.
## A física não é sempre igual, por isso só se verifica que há reação, e não os valores.

const Sala := preload("res://testes/auxiliares/sala.gd")
## Tempo que o morcego demora a chegar, com folga.
const TEMPO_DE_ENTRADA: float = 4.0

var mapa: Map
var eadgyth: Player


func antes_de_cada() -> void:
	mapa = Sala.criar(self)
	eadgyth = Sala.jogadora(mapa)


## Cobre o chão por baixo da Eadgyth, que ocupa as colunas 8 a 10.
func _forrar_chao(caminho: String, linha: int, largura: int) -> Array[Item]:
	var itens: Array[Item] = []
	var x := 1
	while x + largura <= Sala.TAMANHO.x - 1:
		var item := Sala.colocar(mapa, caminho, Vector2i(x, linha))
		if item != null:
			itens.append(item)
		x += largura
	return itens


func _comecar() -> bool:
	for item in mapa.placed_items:
		item.activate()
	return await esperar_ate(func() -> bool: return eadgyth.is_active, TEMPO_DE_ENTRADA)


func _algum_gasto(itens: Array[Item]) -> bool:
	return itens.any(func(item: Variant) -> bool:
		return not is_instance_valid(item) or item.durability < item.max_durability)


func test_eadgyth_entra_e_cai_no_chao() -> void:
	var altura := eadgyth.get_current_global_position().y
	verdade(await _comecar(), "o morcego devia chegar")
	verdade(await esperar_ate(eadgyth.is_idle, 15.0) , "devia acabar por parar")
	await esperar_fisica(30)
	verdade(eadgyth.get_current_global_position().y > altura + 50.0, "devia ter caído")
	for parte in eadgyth.get_body_parts():
		verdade(mapa.is_point_inside(parte.global_position), "%s saiu da sala" % parte.name)


func test_alho_rebenta() -> void:
	var alhos := _forrar_chao("res://src/items/garlic/garlic.tscn", 12, 2)
	verdade(alhos.size() >= 8, "devia forrar o chão")
	await _comecar()
	verdade(await esperar_ate(_algum_gasto.bind(alhos), 5.0), "nenhum alho rebentou")
	verdade(eadgyth.damage_taken >= Garlic.DAMAGE, "a Eadgyth devia levar dano")


func test_estacas_saem() -> void:
	var estacas := _forrar_chao("res://src/items/spikes/spikes.tscn", 12, 3)
	verdade(estacas.size() >= 5, "devia forrar o chão")
	await _comecar()
	verdade(await esperar_ate(_algum_gasto.bind(estacas), 5.0), "as estacas não saíram")
	verdade(eadgyth.damage_taken > 0.0, "a Eadgyth devia levar dano")


func test_trampolim_faz_saltar() -> void:
	var trampolins := _forrar_chao("res://src/items/jumper/jumper.tscn", 11, 5)
	verdade(trampolins.size() >= 3, "devia forrar o chão")
	await _comecar()
	verdade(await esperar_ate(_algum_gasto.bind(trampolins), 5.0), "não tocou no trampolim")
	verdade(
		await esperar_ate(func() -> bool: return eadgyth.body_lower.linear_velocity.y < -100.0, 1.0),
		"devia ir para cima"
	)


func test_todas_as_armadilhas_ligam_e_desligam_sem_erros() -> void:
	for normal: String in ItemsManager.BLOODIED_VERSIONS:
		for caminho: String in [normal, ItemsManager.BLOODIED_VERSIONS[normal]]:
			var item := (load(caminho) as PackedScene).instantiate() as Item
			mapa.add_child(item)
			item.position = Vector2(96, 96)
			item.activate()
			await esperar_fisica(20)
			verdade(item.active, "%s devia estar ativo" % caminho)
			item.deactivate()
			await esperar_fisica(5)
			falso(item.active, "%s devia estar desligado" % caminho)
			item.queue_free()
			await esperar_frames(1)
