extends "res://testes/auxiliares/teste_base.gd"
## Verificações às cenas de todos os itens, normais e bloodied.


func _todas_as_cenas() -> Array[String]:
	var cenas: Array[String] = []
	for normal: String in ItemsManager.BLOODIED_VERSIONS:
		cenas.append(normal)
		cenas.append(ItemsManager.BLOODIED_VERSIONS[normal])
	return cenas


func test_cenas_bem_preenchidas() -> void:
	for caminho in _todas_as_cenas():
		var item := criar_cena(caminho) as Item
		verdade(item != null, "%s não é um Item" % caminho)
		if item == null:
			continue
		verdade(item.is_valid_grid_shape(item.grid_shape), "%s: forma inválida" % caminho)
		verdade(item.max_durability > 0, "%s: sem durabilidade" % caminho)
		verdade(item.icon_texture != null, "%s: sem ícone" % caminho)
		verdade(item.allowed_surfaces != 0, "%s: não se pode colocar em lado nenhum" % caminho)
		falso(item.description.begins_with("This is an item"), "%s: sem descrição" % caminho)


func test_bloodied_ocupa_o_mesmo_espaco_que_o_normal() -> void:
	for normal: String in ItemsManager.BLOODIED_VERSIONS:
		var a := criar_cena(normal) as Item
		var b := criar_cena(ItemsManager.BLOODIED_VERSIONS[normal]) as Item
		igual(b.grid_shape, a.grid_shape, "forma de %s" % normal)
		igual(b.allowed_surfaces, a.allowed_surfaces, "superfícies de %s" % normal)
		igual(b.can_rotate, a.can_rotate, "rotação de %s" % normal)
