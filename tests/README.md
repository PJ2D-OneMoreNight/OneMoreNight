# Testes

Não é preciso instalar nada: o corredor é um script deste projeto.

## Correr

- **No editor:** abrir `tests/auxiliares/correr_testes.tscn` e carregar em F6. O resultado sai no Output.
- **Na linha de comandos** (o código de saída é 0 se passar tudo):

  ```bash
  godot --headless --path . res://tests/auxiliares/correr_testes.tscn
  godot --headless --path . res://tests/auxiliares/correr_testes.tscn -- filtro=inventory
  ```

  Com `--headless`, o teste da passagem de nível completa é saltado, porque precisa de janela.
- **Performance no PC:** abrir `tests/performance/medir_performance.tscn` e carregar em F6. Demora cerca de 40 s,
  mostra os valores por nível no Output e fecha. No Inspector dá para mudar o número de armadilhas, a duração e
  usar as versões bloodied.
- **Performance no Android:** exportar o preset `Android performance` e instalar o APK. É uma app à parte, ao lado
  do jogo. Mede logo ao abrir, mostra os resultados no ecrã e fecha com um toque.

Os testes usam uma pasta de dados temporária (`OneMoreNight-testes`), por isso não mexem nos highscores,
conquistas nem definições de quem os corre. É apagada no fim. Se fecharem a meio, é apagada na vez seguinte.

Alguns testes provocam erros de propósito, que aparecem a vermelho no Output. O que conta é o resumo no fim.

## Pastas

| Pasta | O que tem |
|---|---|
| `unitarios/` | Lógica isolada: singletons, itens e mapa |
| `integracao/` | Cenas a correr: armadilhas, inventário, níveis e menus |
| `performance/` | Medição de FPS e física por nível |
| `auxiliares/` | Corredor, base dos testes e sala vazia para testar |

## Escrever um teste

Criar um ficheiro `test_*.gd` em `unitarios/` ou `integracao/`. Cada função começada por `test_` é um teste:

```gdscript
extends "res://tests/auxiliares/teste_base.gd"


func test_exemplo() -> void:
	DamageManager.add_damage(10.0)
	perto(DamageManager.score, 10.0, "pontos")
```

- Verificações: `igual`, `perto`, `verdade`, `falso`.
- `juntar(no)` e `criar_cena(caminho)` põem um nó na árvore e apagam-no no fim.
- `esperar_frames`, `esperar_fisica` e `esperar_ate` esperam pelo jogo (com `await`).
- `esperar_erro("texto")` declara um `push_error` que o teste provoca de propósito. Qualquer outro erro faz o
  teste falhar.
