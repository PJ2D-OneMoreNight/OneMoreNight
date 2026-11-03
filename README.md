# Projeto de jogo 2D

Instalar [rapier 2d](https://store.godotengine.org/asset/appsinacup/rapier-physics-2d-fast-version-with-parallel-simd-solver/) para usar a engine correta (projeto usa v0.35.2).

### Instalação:
1. Abrir o projeto no godot
2. Abrir a aba da asset store e pesquisar pelo nome do plugin
3. Fazer o download
4. Verificar que a engine está corretamente definida (project -> project settings -> physics -> 2d -> physics engine)

### Exportar:
1. Criar pasta exports e as pastas `exports/windows` e `exports/linux` dependendo da exportação necessária
2. Abrir project -> export
3. Selecionar o preset de exportação e carregar no export project.

### Desenvolvimento:
`ctrl+shift+G` liga e desliga o modo de debug com algumas funcionalidades úteis.

- `P` pausa e resume a física
- As setas e o espaço permitem controlar a ragdoll
