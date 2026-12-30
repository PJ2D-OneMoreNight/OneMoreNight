extends "res://testes/auxiliares/teste_base.gd"
## Sala de 20x14: teto em y=0, chão em y=13, paredes em x=0 e x=19.

const Sala := preload("res://testes/auxiliares/sala.gd")
const ALHO: String = "res://src/items/garlic/garlic.tscn"
const ESTACAS: String = "res://src/items/spikes/spikes.tscn"
const TRAMPOLIM: String = "res://src/items/jumper/jumper.tscn"
const ASPERSOR: String = "res://src/items/holy_sprinkler/holy_sprinkler.tscn"
const CACADEIRA: String = "res://src/items/shotgun/shotgun.tscn"

var mapa: Map


func antes_de_cada() -> void:
	mapa = Sala.criar(self)


func _novo(caminho: String) -> Item:
	var item := (load(caminho) as PackedScene).instantiate() as Item
	mapa.add_child(item)
	item.deactivate()
	return item


func test_eadgyth_comeca_no_centro() -> void:
	var jogadora := Sala.jogadora(mapa)
	verdade(jogadora != null, "devia estar colocada")
	igual(jogadora.grid_position, Vector2i(8, 4), "célula")
	igual(mapa.occupancy.size(), 18, "ocupa 3x6 células")


func test_celulas_e_posicoes() -> void:
	igual(mapa.world_to_cell(Vector2(0, 0)), Vector2i(0, 0), "origem")
	igual(mapa.world_to_cell(Vector2(33, 65)), Vector2i(1, 2), "dentro")
	igual(mapa.world_to_cell(Vector2(-1, -1)), Vector2i(-1, -1), "fora, em negativo")
	verdade(mapa.is_point_inside(Vector2(100, 100)), "dentro da sala")
	falso(mapa.is_point_inside(Vector2(-5, 100)), "fora da sala")
	verdade(mapa.is_cell_wall(Vector2i(0, 5)), "parede")
	falso(mapa.is_cell_wall(Vector2i(5, 5)), "fundo")


func test_colocar_ocupa_as_celulas() -> void:
	var alho := Sala.colocar(mapa, ALHO, Vector2i(2, 2))
	verdade(alho != null, "devia caber")
	igual(alho.position, Vector2(64, 64), "posição")
	igual(mapa.get_item_at_cell(Vector2i(3, 3)), alho, "ocupa o canto oposto")
	verdade(mapa.get_item_at_cell(Vector2i(4, 4)) == null, "não ocupa mais")
	igual(mapa.get_item_at(Vector2(70, 70)), alho, "encontrado pela posição")


func test_nao_sobrepoe_itens() -> void:
	Sala.colocar(mapa, ALHO, Vector2i(2, 2))
	verdade(Sala.colocar(mapa, ALHO, Vector2i(3, 3)) == null, "em cima de outro alho")
	verdade(Sala.colocar(mapa, ALHO, Vector2i(8, 4)) == null, "em cima da Eadgyth")
	verdade(Sala.colocar(mapa, ALHO, Vector2i(4, 2)) != null, "ao lado cabe")


func test_nao_coloca_fora_da_sala() -> void:
	verdade(Sala.colocar(mapa, ALHO, Vector2i(19, 5)) == null, "metade de fora")
	verdade(Sala.colocar(mapa, ALHO, Vector2i(-3, -3)) == null, "toda de fora")
	var alho := _novo(ALHO)
	verdade(mapa.is_item_fully_outside_playable_area(Vector2i(30, 5), alho.grid_shape), "toda de fora")
	falso(mapa.is_item_fully_outside_playable_area(Vector2i(19, 5), alho.grid_shape), "metade de fora")


func test_nao_atravessa_uma_parede_interior() -> void:
	var fonte := mapa.tile_set.get_source_id(0)
	mapa.set_cell(Vector2i(4, 4), fonte, Vector2i(1, 2))
	verdade(Sala.colocar(mapa, ALHO, Vector2i(4, 4)) == null, "atravessava o chão")
	verdade(Sala.colocar(mapa, ALHO, Vector2i(4, 3)) != null, "assente no chão cabe")


## A auto-rotação: o jogo escolhe a primeira rotação que encaixa na superfície.
func test_estacas_rodam_para_a_superficie() -> void:
	var casos := {
		"chão": [Vector2(3, 12), 0],
		"parede esquerda": [Vector2(0, 3), 90],
		"teto": [Vector2(3, 0), 180],
	}
	for nome: String in casos:
		var estacas := _novo(ESTACAS)
		var resultado := mapa.find_placement_at(estacas, casos[nome][0])
		igual(resultado.get("rotation", -1), casos[nome][1], "rotação no sítio: %s" % nome)
	var direita := mapa.find_placement_at(_novo(ESTACAS), Vector2(18, 3))
	igual(direita.get("rotation", -1), 270, "rotação na parede direita")


func test_estacas_nao_ficam_no_ar() -> void:
	verdade(mapa.find_placement_at(_novo(ESTACAS), Vector2(3, 5)).is_empty(), "sem superfície")


func test_itens_so_nas_suas_superficies() -> void:
	verdade(Sala.colocar(mapa, TRAMPOLIM, Vector2i(2, 11)) != null, "trampolim no chão")
	verdade(Sala.colocar(mapa, TRAMPOLIM, Vector2i(2, 0)) == null, "trampolim no teto")
	verdade(mapa.find_placement_at(_novo(ASPERSOR), Vector2(12, 0)).has("cell"), "aspersor no teto")
	verdade(mapa.find_placement_at(_novo(ASPERSOR), Vector2(12, 11)).is_empty(), "aspersor no chão")
	var na_parede := mapa.find_placement_at(_novo(CACADEIRA), Vector2(0, 4))
	verdade(na_parede.get("rotation", -1) in [90, 270], "caçadeira na parede")
	verdade(mapa.find_placement_at(_novo(CACADEIRA), Vector2(5, 5)).is_empty(), "caçadeira no ar")


func test_rodar_escolhe_so_rotacoes_validas() -> void:
	var estacas := Sala.colocar(mapa, ESTACAS, Vector2i(5, 12))
	igual(mapa.find_next_valid_rotation(estacas), 0, "no chão só há uma")
	var alho := Sala.colocar(mapa, ALHO, Vector2i(3, 4))
	igual(mapa.find_next_valid_rotation(alho), 90, "no fundo roda à vontade")


func test_mover_liberta_as_celulas() -> void:
	var alho := Sala.colocar(mapa, ALHO, Vector2i(2, 2))
	mapa.release_item(alho)
	verdade(mapa.place_item(alho, Vector2i(14, 5), 0), "novo sítio")
	verdade(mapa.get_item_at_cell(Vector2i(2, 2)) == null, "sítio antigo livre")
	igual(mapa.placed_items.count(alho), 1, "não fica repetido")


func test_apagar_liberta_as_celulas() -> void:
	var alho := Sala.colocar(mapa, ALHO, Vector2i(2, 2))
	mapa.remove_item(alho)
	falso(mapa.placed_items.has(alho), "sai da lista")
	verdade(mapa.get_item_at_cell(Vector2i(2, 2)) == null, "célula livre")


func test_limpar_deixa_a_eadgyth() -> void:
	Sala.colocar(mapa, ALHO, Vector2i(2, 2))
	Sala.colocar(mapa, ESTACAS, Vector2i(5, 12))
	mapa.clear_placed_items()
	igual(mapa.placed_items.size(), 1, "só um item")
	verdade(Sala.jogadora(mapa) != null, "é a Eadgyth")


func test_so_uma_eadgyth() -> void:
	esperar_erro("cannot place more than one player")
	var outra := (load("res://src/player/player.tscn") as PackedScene).instantiate() as Player
	juntar(outra)
	falso(mapa.place_item(outra, Vector2i(2, 2), 0), "não devia colocar outra")
