---
name: pixel-art-pipeline
description: Processa, valida e exporta pixel art local para os jogos do GameDev Studio.
---

# Pipeline de pixel art

Para geração ou edição generativa de imagens-base, carregue explicitamente a [skill pixel-art-pixellab](../pixel-art-pixellab/SKILL.md).

1. Use `tiles` para texturas simples, protótipos e recursos técnicos procedurais determinísticos quando solicitados. Use Aseprite para desenhar e animar manualmente. Reutilize `tools/art_pipeline.py` na raiz do Studio para conversão, transparência, paleta, validação e exportação.
2. Num jogo gerado, leia `.studio-path` a partir da raiz do jogo para localizar o Studio. Execute os exemplos do README do Studio com caminhos para os assets do jogo.
3. Mantenha os editáveis em `assets/source/`. Use `to-aseprite` para material PNG, `export` para estáticos e `sheet` para animações. Grave PNG e JSON em `assets/runtime/`. O lote preserva as fontes e exige destinos disponíveis.
4. Use `validate` com dimensões esperadas e, quando solicitado, arquivo de paleta. Use `process` com destino separado para ajustar transparência. Valide a importação do jogo com `python tools/validate.py` a partir da raiz do jogo.
5. Priorize ferramentas locais e gratuitas. Solicite autorização explícita antes de usar serviços pagos.

Para carregamento explícito, peça a leitura deste `SKILL.md` e da seção Pipeline de pixel art no README do Studio.
