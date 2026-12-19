# Projeto de jogo 2D

Instalar [rapier 2d](https://github.com/appsinacup/godot-rapier-physics/releases/tag/v0.36.1) para usar a engine correta (projeto usa v0.36.1).

### Instalação:
1. Abrir o projeto no godot
2. Abrir a aba da asset store e pesquisar pelo nome do plugin
3. Fazer o download
4. Verificar que a engine está corretamente definida (project -> project settings -> physics -> 2d -> physics engine)

### Exportar:
1. Criar pasta exports e as pastas `exports/windows` e `exports/linux` dependendo da exportação necessária
2. Abrir project -> export
3. Selecionar o preset de exportação e carregar no export project.

### Assinatura Android (release no GitHub):
O workflow `Create release` assina o APK com uma keystore guardada nos secrets do repositório, para que todas as versões usem a mesma chave (necessário para instalar atualizações por cima).

1. Gerar a keystore (só uma vez, guardar o ficheiro e a password num sítio seguro):
   ```bash
   keytool -genkeypair -v -keystore release.keystore -alias onemorenight \
     -keyalg RSA -keysize 2048 -validity 10000
   ```
   A password da chave tem de ser igual à da keystore (o Godot usa só uma).
2. Converter para base64:
   ```bash
   base64 -w0 release.keystore
   ```
3. Em Settings -> Secrets and variables -> Actions, criar os secrets:
   - `ANDROID_KEYSTORE_BASE64`: o output do passo 2
   - `ANDROID_KEYSTORE_ALIAS`: o alias (ex. `onemorenight`)
   - `ANDROID_KEYSTORE_PASSWORD`: a password da keystore

Nunca fazer commit da keystore. Se a chave mudar, quem tem o jogo instalado tem de o desinstalar antes de instalar a nova versão.

### Desenvolvimento:
`ctrl+shift+G` liga e desliga o modo de debug com algumas funcionalidades úteis.

- `P` pausa e resume a física
- As setas e o espaço permitem controlar a ragdoll
