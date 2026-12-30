extends Node
## Base de todos os testes. Cada ficheiro test_*.gd faz extends deste script, e cada função
## começada por "test_" é um teste. As funções podem usar await.

## Falhas do teste que está a correr. Lidas e limpas pelo corredor.
var falhas: Array[String] = []
var verificacoes: int = 0
## Motivo para saltar o teste atual, ou "" se correu.
var motivo_salto: String = ""
## Textos de push_error que o teste atual provoca de propósito.
var erros_esperados: Array[String] = []

var _criados: Array[Node] = []


## Corre antes de cada teste. Para substituir nos ficheiros de teste.
func antes_de_cada() -> void:
	pass


## Corre depois de cada teste. Para substituir nos ficheiros de teste.
func depois_de_cada() -> void:
	pass


#region Verificações

func verdade(condicao: bool, mensagem: String) -> void:
	verificacoes += 1
	if not condicao:
		falhas.append(mensagem)


func falso(condicao: bool, mensagem: String) -> void:
	verdade(not condicao, mensagem)


func igual(obtido: Variant, esperado: Variant, mensagem: String = "") -> void:
	verdade(obtido == esperado, "%s: esperado %s, obtido %s" % [mensagem, esperado, obtido])


func perto(obtido: float, esperado: float, mensagem: String = "", margem: float = 0.001) -> void:
	verdade(
		absf(obtido - esperado) <= margem,
		"%s: esperado cerca de %s, obtido %s" % [mensagem, esperado, obtido]
	)


## Marca o teste como saltado. Quem chama deve fazer return a seguir.
func saltar(motivo: String) -> void:
	motivo_salto = motivo


## Declara que o teste vai provocar um push_error que contém [param texto].
## O teste falha se o erro não aparecer, ou se aparecer outro que não foi declarado.
func esperar_erro(texto: String) -> void:
	erros_esperados.append(texto)

#endregion

#region Cenas e tempo

## Junta [param no] à árvore. É apagado sozinho no fim do teste.
func juntar(no: Node) -> Node:
	_criados.append(no)
	add_child(no)
	return no


func criar_cena(caminho: String) -> Node:
	return juntar((load(caminho) as PackedScene).instantiate())


func esperar_frames(quantidade: int = 1) -> void:
	for i in quantidade:
		await get_tree().process_frame


func esperar_fisica(quantidade: int = 1) -> void:
	for i in quantidade:
		await get_tree().physics_frame


## Espera até [param condicao] devolver true, no máximo [param segundos] de jogo.
## Devolve false se o tempo acabar.
func esperar_ate(condicao: Callable, segundos: float) -> bool:
	var ticks := ceili(segundos * Engine.physics_ticks_per_second)
	for i in ticks:
		if condicao.call():
			return true
		await get_tree().physics_frame
	return condicao.call()


func limpar_criados() -> void:
	for no in _criados:
		if is_instance_valid(no):
			no.queue_free()
	_criados.clear()
	await esperar_frames(2)

#endregion
