extends "res://testes/auxiliares/teste_base.gd"

const ItemSimples := preload("res://testes/auxiliares/item_simples.gd")
const FORMA_L: Array = [[1, 0], [1, 0], [1, 1]]


func _novo_item(forma: Array = FORMA_L) -> Item:
	var item := ItemSimples.new()
	item.grid_shape = forma.duplicate(true)
	juntar(item)
	return item


func test_rodar_90_graus() -> void:
	var item := _novo_item()
	item.rotate_shape()
	igual(item.grid_shape, [[1, 1, 1], [1, 0, 0]], "forma")
	igual(item.rotated, 90, "rotação")
	igual(item.get_grid_shape_size(), Vector2(3, 2), "tamanho")


func test_quatro_rotacoes_voltam_ao_inicio() -> void:
	var item := _novo_item()
	var filho := Node2D.new()
	filho.position = Vector2(10, 20)
	item.add_child(filho)
	for i in 4:
		item.rotate_shape()
	igual(item.grid_shape, FORMA_L, "forma")
	igual(item.rotated, 0, "rotação")
	verdade(filho.position.is_equal_approx(Vector2(10, 20)), "o desenho volta ao sítio: %s" % filho.position)


func test_rotacao_negativa_e_acima_de_360() -> void:
	var item := _novo_item()
	item.set_orientation(-90)
	igual(item.rotated, 270, "-90 é 270")
	item.set_orientation(450)
	igual(item.rotated, 90, "450 é 90")
	igual(item.grid_shape, [[1, 1, 1], [1, 0, 0]], "forma a 90")


func test_ver_outra_rotacao_nao_muda_o_item() -> void:
	var item := _novo_item()
	igual(item.get_grid_shape_for_rotation(180), [[1, 1], [0, 1], [0, 1]], "forma a 180")
	igual(item.grid_shape, FORMA_L, "o item não muda")


func test_item_que_nao_roda() -> void:
	var item := _novo_item()
	item.can_rotate = false
	item.rotate_shape()
	igual(item.rotated, 0, "rotação")
	igual(item.grid_shape, FORMA_L, "forma")


func test_formas_validas() -> void:
	var item := _novo_item()
	verdade(item.is_valid_grid_shape([[1]]), "uma célula")
	verdade(item.is_valid_grid_shape([[0, 1], [1, 1]]), "com buracos")
	falso(item.is_valid_grid_shape([]), "vazia")
	falso(item.is_valid_grid_shape([[]]), "linha vazia")
	falso(item.is_valid_grid_shape([[1, 1], [1]]), "linhas diferentes")
	falso(item.is_valid_grid_shape([[2]]), "valor inválido")


func test_mudar_para_forma_invalida_da_erro() -> void:
	esperar_erro("grid shape must be a matrix")
	var item := _novo_item()
	falso(item.set_grid_shape([[1], [1, 1]]), "não devia aceitar")
	igual(item.grid_shape, FORMA_L, "fica a antiga")


func test_durabilidade_ate_partir() -> void:
	var item := _novo_item()
	item.max_durability = 3
	item.durability = 3
	var partiu := [0]
	item.broken.connect(func() -> void: partiu[0] += 1)
	igual(item.lose_durability(1), 2, "perde 1")
	igual(item.lose_durability(0), 2, "0 não conta")
	igual(item.lose_durability(-5), 2, "negativo não conta")
	igual(item.lose_durability(10), 0, "não passa de 0")
	item.lose_durability(1)
	igual(partiu[0], 1, "só parte uma vez")


func test_ativar_e_desativar() -> void:
	var item := _novo_item()
	item.activate()
	verdade(item.active, "ativo")
	falso(item.grid_sprite.visible, "sem contorno a jogar")
	item.deactivate()
	falso(item.active, "inativo")
	verdade(item.grid_sprite.visible, "com contorno a colocar")
