extends "res://testes/auxiliares/teste_base.gd"
## Um caminho "res://" escrito num script não dá erro enquanto não for usado. Este teste
## encontra os que ficaram para trás quando se mudou um ficheiro de pasta.


func test_caminhos_nos_scripts_existem() -> void:
	var regex := RegEx.create_from_string("\"(res://[^\"%]+\\.[a-z0-9]+)\"")
	var scripts: Array[String] = []
	_procurar("res://src", scripts)
	verdade(scripts.size() > 0, "não encontrou scripts")
	for script in scripts:
		var linhas := FileAccess.get_file_as_string(script).split("\n")
		for i in linhas.size():
			for resultado in regex.search_all(linhas[i]):
				var caminho := resultado.get_string(1)
				verdade(ResourceLoader.exists(caminho), "%s:%d usa %s, que não existe" % [script, i + 1, caminho])


func _procurar(pasta: String, resultado: Array[String]) -> void:
	for ficheiro in DirAccess.get_files_at(pasta):
		if ficheiro.ends_with(".gd"):
			resultado.append(pasta.path_join(ficheiro))
	for subpasta in DirAccess.get_directories_at(pasta):
		_procurar(pasta.path_join(subpasta), resultado)
