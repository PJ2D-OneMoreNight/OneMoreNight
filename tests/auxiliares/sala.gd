extends RefCounted
## Cria uma sala retangular vazia com o mapa do jogo: chão, teto e paredes à volta, fundo no meio.

const CENA_MAPA: String = "res://src/map/map.tscn"
const TAMANHO := Vector2i(20, 14)


static func criar(teste: Node, tamanho: Vector2i = TAMANHO) -> Map:
	var mapa := (load(CENA_MAPA) as PackedScene).instantiate() as Map
	mapa.clear()
	var fonte := mapa.tile_set.get_source_id(0)
	for y in tamanho.y:
		for x in tamanho.x:
			var coluna := 0 if x == 0 else (2 if x == tamanho.x - 1 else 1)
			var linha := 0 if y == 0 else (2 if y == tamanho.y - 1 else 1)
			mapa.set_cell(Vector2i(x, y), fonte, Vector2i(coluna, linha))
	teste.juntar(mapa)
	return mapa


static func jogadora(mapa: Map) -> Player:
	for item in mapa.placed_items:
		if item is Player:
			return item
	return null


## Coloca um item novo na sala. Devolve null se não couber.
static func colocar(mapa: Map, caminho: String, celula: Vector2i, rotacao: int = 0) -> Item:
	var item := (load(caminho) as PackedScene).instantiate() as Item
	mapa.add_child(item)
	item.deactivate()
	if not mapa.place_item(item, celula, rotacao):
		item.queue_free()
		return null
	return item
