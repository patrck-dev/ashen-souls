# Sanctuary, UI & Recruitment 1.0

Entrega local de 10/12/2026. O jogo abre no Santuário em F5. A sequência é **Ir para a arena → abrir pacotes → Batalhar → resultados → Santuário**.

## Capturas do Godot

Frames do viewport da cena real em OpenGL Compatibility. O teste aciona botões por eventos de mouse. Para registrar as telas de resultado, o cenário controlado encerra uma tentativa pela queda da torre e outra pela derrota do chefe.

| Tela | 1280 × 720 | 3440 × 1440 |
| --- | --- | --- |
| Loja após a primeira compra | [PNG](1280x720/00-loja-apos-compra.png) | [PNG](3440x1440/00-loja-apos-compra.png) |
| Santuário · Maestrias | [PNG](1280x720/01-santuario-maestrias.png) | [PNG](3440x1440/01-santuario-maestrias.png) |
| Santuário · Coleção e ficha | [PNG](1280x720/02-santuario-colecao.png) | [PNG](3440x1440/02-santuario-colecao.png) |
| Recrutamento · antes da abertura | [PNG](1280x720/03-recrutamento-fechado.png) | [PNG](3440x1440/03-recrutamento-fechado.png) |
| Recrutamento · abertura em andamento | [PNG](1280x720/04-recrutamento-abrindo.png) | [PNG](3440x1440/04-recrutamento-abrindo.png) |
| Recrutamento · formação pronta | [PNG](1280x720/05-recrutamento-pronto.png) | [PNG](3440x1440/05-recrutamento-pronto.png) |
| Combate | [PNG](1280x720/06-combate.png) | [PNG](3440x1440/06-combate.png) |
| Resultado · derrota | [PNG](1280x720/07-derrota.png) | [PNG](3440x1440/07-derrota.png) |
| Resultado · vitória | [PNG](1280x720/08-vitoria.png) | [PNG](3440x1440/08-vitoria.png) |

## Alterações

- **U01.** `iron_shop.tscn`, `iron_shop.gd`, `inventory_slot.gd` e `b01_iron.tres` integram loja, inventário e navegação. `mastery_tree_view.gd` incorpora arraste, zoom no cursor, centralização e foco por classe à árvore existente de 89 nós. O catálogo integral continua sujeito ao validador geométrico.
- **U02.** `run_overlay.tscn`, `session_screen.gd`, `game_session.gd` e `pack_pool.gd` exibem e retomam a fila, persistem os resultados antes da apresentação e iniciam o combate na mesma instância.
- **U03.** `hero_collection.gd`, `hero_codex.gd`, `progress_save.gd` e `run_result.gd` registram pares descobertos, histórico de recrutamento por variante, novidades e recorde. A ficha usa os recursos de combate e a matriz de elegibilidade.
- **U04.** `sanctuary.gd` usa compra, navegação, abertura manual, fila automática, reinício durante a abertura, duplicata, ficha, atalho, vitória e derrota. `session.gd` cobre migração v2, cópia anterior à migração e continuidade da sequência de sorteio após acrescentar uma reserva.

## Validação

- Suíte `tools/validate.py --test-input` aprovada. Inclui o marcador `GODOT_SMOKE_OK`, regressões de movimentação, ataque, habilidades, IA, reposicionamento, cristais, morte, economia, maestria, saves e Hero Lab.
- Ciclo B04 com simulação de combate a 60 Hz. Seed 704 perdeu no nível 2. Seeds 21 e 88 venceram no nível 3. A seed 88 usou cinco heróis com maestrias e estoque ampliado.
- Matriz gráfica em 11 tamanhos, incluindo 1280 × 720, 1920 × 1080, 2560 × 1440 e 3440 × 1440. Exercitou bordas renderizadas, enquadramento, redimensionamento, tela cheia e controles recortados.
- Smoke do Studio aprovado na importação e na inicialização de cena. A importação do Studio emitiu o diagnóstico `Safe save failed` e entregou os artefatos esperados.

## Persistência e arte provisória

O save v3 conserva o nome do arquivo ativo para migrar o perfil existente. O primeiro v2 migrado recebe uma cópia `.pre-v3`. Descobertas históricas de v2 são recuperáveis a partir de reservas abertas com raridade conhecida. Ao fechar durante o combate, o próximo início recupera a reserva comprada e revelada para reiniciar a tentativa com a mesma seed.

A entrega reaproveita Cinzel, Alegreya, molduras e ícones existentes. A abertura usa deslocamento do sprite e troca de retrato. Tipografia pixel dedicada, molduras próprias de ferro e bronze e quadros desenhados de abertura ficam para refinamento artístico.

## Reproduzir

Abra o projeto no Godot e pressione **F5**. O script de captura usa um perfil isolado e configura o tamanho da janela a partir do nome do diretório de saída.

```powershell
$studio = Resolve-Path (Get-Content .studio-path)
$tools = Get-Content -Raw (Join-Path $studio 'config/tools.local.json') | ConvertFrom-Json
& $tools.python tools/validate.py --test-input
& $tools.godot --path . --fixed-fps 60 --script res://tests/adaptive_viewport.gd
& $tools.godot --path . --fixed-fps 60 --script res://tests/sanctuary.gd -- --capture-dir "$PWD/docs/sanctuary-qa/1280x720"
```

Próxima tarefa — aceite artístico e playtest humano no perfil do jogador.
