---
name: game-build
description: Gera e verifica builds Godot Windows x64 no GameDev Studio.
---

# Exportação Windows x64

1. Localize a raiz do Studio. Em um jogo gerado, leia `.studio-path` a partir da raiz do jogo. Use `python tools/build.py --check-templates` na raiz do Studio para conferir os templates oficiais da mesma versão do Godot.
2. Execute `python tools/build.py CAMINHO_DO_PROJETO --version 0.1.0 --mode release --zip --smoke`. Use `--mode debug` para depuração. `--smoke` roda o jogo Windows em headless por até 120 quadros e verifica o marcador do Starter Kit.
3. Confira o executável, o PCK e, se solicitado, o ZIP em `builds/` do Studio. Distribua o ZIP completo ou mantenha o executável junto de seu PCK e das DLLs exportadas.
4. Use o preset `Windows x64` do projeto. Mantenha as exclusões do preset e as credenciais fora da árvore de recursos. As pastas de builds e templates locais ficam fora do Git.

Se necessário, peça a leitura explícita deste `SKILL.md`. O README do Studio documenta a instalação oficial dos templates e o uso do pipeline.
