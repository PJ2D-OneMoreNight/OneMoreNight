extends Node
## Corre todos os test_*.gd de tests/unitarios e tests/integracao.
## No editor: abrir correr_testes.tscn e carregar em F6. Ver tests/README.md para a linha de comandos.

const TesteBase := preload("res://tests/auxiliares/teste_base.gd")
const ApanhaErros := preload("res://tests/auxiliares/apanha_erros.gd")
const DadosDeTeste := preload("res://tests/auxiliares/dados_de_teste.gd")
const PASTAS: Array[String] = ["res://tests/unitarios", "res://tests/integracao"]

var _apanha_erros := ApanhaErros.new()
var _passaram: int = 0
var _saltados: int = 0
var _falhados: Array[String] = []


func _ready() -> void:
	if not DadosDeTeste.isolar():
		printerr("Não foi possível separar os dados de teste. Nada foi corrido.")
		get_tree().quit(2)
		return
	# Passa para fora da cena atual: há testes que mudam de cena, e isso apagava o corredor.
	_soltar.call_deferred()


func _soltar() -> void:
	var cena := Node.new()
	cena.name = "CenaVazia"
	reparent(get_tree().root)
	get_tree().root.add_child(cena)
	get_tree().current_scene = cena
	_correr()


func _correr() -> void:
	OS.add_logger(_apanha_erros)
	var filtro := _ler_filtro()
	var inicio := Time.get_ticks_msec()
	var ficheiros: Array[String] = []
	for pasta in PASTAS:
		_procurar(pasta, ficheiros)
	ficheiros.sort()

	for ficheiro in ficheiros:
		if filtro.is_empty() or ficheiro.contains(filtro):
			await _correr_ficheiro(ficheiro)

	OS.remove_logger(_apanha_erros)
	DadosDeTeste.repor_estado()
	DadosDeTeste.apagar()
	print("\n%d passaram, %d falharam, %d saltados (%.1f s)" % [
		_passaram, _falhados.size(), _saltados, (Time.get_ticks_msec() - inicio) / 1000.0
	])
	for nome in _falhados:
		print("  FALHOU  ", nome)
	if _passaram + _falhados.size() + _saltados == 0:
		printerr("Nenhum teste encontrado.")
		get_tree().quit(2)
		return
	get_tree().quit(0 if _falhados.is_empty() else 1)


func _correr_ficheiro(ficheiro: String) -> void:
	var nome_curto := ficheiro.trim_prefix("res://tests/").trim_suffix(".gd")
	print("\n", nome_curto)
	var script := load(ficheiro) as GDScript
	if script == null or not script.can_instantiate():
		_falhados.append(nome_curto + " (o script não compila)")
		print("  FALHOU  o script não compila")
		_apanha_erros.recolher()
		return

	var teste := script.new() as TesteBase
	add_child(teste)
	for metodo in script.get_script_method_list():
		var nome: String = metodo["name"]
		if nome.begins_with("test_"):
			await _correr_teste(teste, nome, nome_curto)
	teste.queue_free()


func _correr_teste(teste: TesteBase, nome: String, nome_curto: String) -> void:
	teste.falhas.clear()
	teste.erros_esperados.clear()
	teste.verificacoes = 0
	teste.motivo_salto = ""
	DadosDeTeste.repor_estado()
	_apanha_erros.recolher()

	await teste.antes_de_cada()
	await teste.call(nome)
	await teste.depois_de_cada()
	await teste.limpar_criados()
	get_tree().paused = false

	var falhas := teste.falhas.duplicate()
	falhas.append_array(_comparar_erros(_apanha_erros.recolher(), teste.erros_esperados))
	if falhas.is_empty() and not teste.motivo_salto.is_empty():
		_saltados += 1
		print("  saltado ", nome, ": ", teste.motivo_salto)
		return
	if falhas.is_empty() and teste.verificacoes == 0:
		falhas.append("o teste não verificou nada")
	if falhas.is_empty():
		_passaram += 1
		print("  ok      ", nome)
		return
	_falhados.append("%s > %s" % [nome_curto, nome])
	print("  FALHOU  ", nome)
	for falha in falhas:
		print("            ", falha)


func _comparar_erros(erros: Array[String], esperados: Array[String]) -> Array[String]:
	var falhas: Array[String] = []
	for erro in erros:
		if not esperados.any(func(texto: String) -> bool: return erro.contains(texto)):
			falhas.append("erro inesperado: " + erro)
	for texto in esperados:
		if not erros.any(func(erro: String) -> bool: return erro.contains(texto)):
			falhas.append("faltou o erro esperado: " + texto)
	return falhas


func _procurar(pasta: String, resultado: Array[String]) -> void:
	for ficheiro in DirAccess.get_files_at(pasta):
		if ficheiro.begins_with("test_") and ficheiro.ends_with(".gd"):
			resultado.append(pasta.path_join(ficheiro))
	for subpasta in DirAccess.get_directories_at(pasta):
		_procurar(pasta.path_join(subpasta), resultado)


## Texto depois de "filtro=" nos argumentos, para correr só alguns ficheiros.
func _ler_filtro() -> String:
	for argumento in OS.get_cmdline_user_args():
		if argumento.begins_with("filtro="):
			return argumento.trim_prefix("filtro=")
	return ""
