# Viewport adaptativo e independência de resolução

## Diagnóstico

A auditoria de 11/12/2026 encontrou o stretch desativado no `project.godot`, snapping de transformações habilitado e um offset calculado pela arena para alinhar a origem da câmera à grade. A área lógica seguia o tamanho físico da janela e os spawns usavam apenas os corredores da referência. Em clientes maiores, o mundo ficava mais exposto e os inimigos podiam surgir dentro da câmera. O terreno já era extensível, a HUD já usava `CanvasLayer` e a entrada já convertia do viewport ao mundo pela inversa do canvas. A arena da sessão e a do Hero Lab compartilham esses caminhos.

A especificação v0.2, o plano v0.2 e a especificação do Santuário foram consultados nas cópias locais do repositório oficial do Studio. O padrão de escala segue a [documentação do Godot sobre múltiplas resoluções](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html). No painel **Game** do editor, selecione **Stretch to Fit** para entregar a área disponível ao jogo.

## Regras vigentes

| Configuração | Valor |
| --- | --- |
| Referência de composição | 1280 × 720 |
| Modo inicial e janela mínima | Borderless Fullscreen na resolução detectada. Cliente em janela a partir de 960 × 540, limitado pela área útil |
| Stretch | `canvas_items`, `expand`, escala 1.0, modo `fractional` |
| Sprite | Filtro Linear global, movimento subpixel |
| Câmera | Zoom 1×, base da torre no centro |
| Área lógica visível | 1280 × 720 em 16:9, expansão no eixo necessário nos demais formatos |

O Godot escala o canvas em conjunto, incluindo torre, personagens, terreno, projéteis, efeitos e interface. Ao expandir a área lógica, o terreno preenche as regiões extras. A filtragem bilinear suaviza as transições em escalas fracionárias. [Validação da filtragem Linear](TEXTURE_FILTERING.md)

- **Combat Bounds** é o retângulo fixo de 1280 × 720 px de mundo centrado na torre. O sprite inteiro do herói deve caber nele para o drop ser válido. A detecção acompanha a posição do herói e a movimentação respeita tanto o limite compartilhado de afastamento da torre quanto o envelope de mundo de 1504 × 944.
- **Camera Bounds** vem da transformação inversa do canvas aplicada ao retângulo lógico do viewport. A entrada chega em coordenadas lógicas e a mesma inversa converte o mouse para o mundo. Alterações de tamanho atualizam câmera, terreno e prévia de arraste por evento. A HUD usa camadas independentes da câmera e âncoras do viewport.
- **Spawn** sorteia a origem de referência nas quatro faixas históricas. Depois prolonga a mesma rota para fora da câmera do lado de origem, preservando pelo menos 12 px de margem da silhueta. O portal roxo abre atrás do inimigo, que ganha opacidade em 0,22 s e espera 1 s no ponto de spawn. O portal termina aos 1,12 s.
- **Approach** usa o segmento até o primeiro cruzamento da rota de referência com Combat Bounds. O inimigo percorre esse segmento à velocidade normal do seu tipo. O resize conserva a rota dos inimigos já gerados e aplica o novo enquadramento aos spawns seguintes.
- **Combat** restaura colisões e habilita alvos e ataques. A cadência de horda e o tempo de entrada usam somente a simulação.
- O terreno mantém os polígonos centrais e reflete suas extensões em coordenadas de mundo. O script redesenha ao mudar o enquadramento. Tilemaps e decoração podem ser incorporados nessa camada de cenário. A loja e a árvore usam o espaço adaptativo. Preparação e resultados mantêm a composição centralizada sobre o cenário. HUD, pausa e confirmação de reinício usam o layout de controles do Godot.

**F2**, ou `-- --inspect-arena`, abre a inspeção com cliente, viewport, aspecto, escala, zoom, retângulos de câmera e combate, faixas de referência e rotas efetivas dos cinco inimigos vivos mais recentes. **F11** alterna fullscreen exclusivo na janela independente e restaura o modo anterior.

## Validação da escala fracionária

A matriz cobre 14 tamanhos de cliente, de 960 × 540 a 5120 × 1440. Verifica câmera, bordas, interface da run e do Hero Lab, seleção, reposicionamento e transições de janela. A simulação mede 48 spawns por tamanho e verifica os atributos, a ativação das colisões e a velocidade antes da entrada em combate. A amostragem Linear é verificada no teste de filtragem.

| Cliente | Área lógica visível | Escala nominal | Distância até a entrada | Tempo até a entrada |
| --- | --- | ---: | ---: | ---: |
| 1280 × 720 | 1280 × 720 | 1× | 14,8–117,8 px | 1,317–3,733 s |
| 1600 × 900 | 1280 × 720 | 1,25× | 14,8–117,8 px | 1,317–3,733 s |
| 1920 × 1080 | 1280 × 720 | 1,5× | 14,8–117,8 px | 1,317–3,733 s |
| 2560 × 1440 | 1280 × 720 | 2× | 14,8–117,8 px | 1,317–3,733 s |
| 3840 × 2160 | 1280 × 720 | 3× | 14,8–117,8 px | 1,317–3,733 s |
| 2560 × 1080 | 1706 × 720 | 1,5× | 14,8–324,6 px | 1,317–8,517 s |
| 3440 × 1440 | 1720 × 720 | 2× | 14,8–332,4 px | 1,317–8,717 s |

A seed 704 reproduziu os mesmos spawns, pontos de entrada e ticks de chegada em todos os tamanhos 16:9. Em ultrawide, cada faixa lateral ganhou cerca de 213 px ou 220 px de extensão horizontal, respectivamente. Os intervalos da tabela incluem as quatro direções e o chefe, com velocidade máxima observada de 50 px/s e espera de 1 s incluída no tempo.

O teste gráfico operou o fluxo real da sessão, o Hero Lab e seu Survival Test. Conferiu o framebuffer inteiro nas bordas, a HUD, o arraste ativo durante resize e o reposicionamento por clique no Lab. As sete resoluções passaram em janela nativa. O monitor disponível de 1920 × 1080 permitiu testar maximização em 1920 × 1009 e fullscreen em 1920 × 1080, com restauração ao modo anterior. 4K e ultrawide foram conferidos em alvos nativos de janela maiores que o monitor.

Na abertura da janela decorada, o ambiente Windows/Godot ajustou o cliente solicitado de 1920 × 1080 para 1920 × 1061, com área lógica de 1302 × 720. O fullscreen exclusivo usou todo o monitor. O B04 fixa seu cliente em 1280 × 720 antes de simular as seeds de referência, pois a extensão do trajeto de spawn em outros aspectos pode mudar o desfecho de uma partida.

O B04 gráfico passou com derrota na seed 704 e vitórias nas seeds 21 e 88. As runs terminaram com 26, 47 e 48 cristais, respectivamente. A suíte `tools/validate.py --test-input` passou nas 21 etapas, incluindo o smoke da cena principal.

## Resultados históricos da primeira implementação fracionária

Seed 704, 48 inimigos por execução, sem heróis interferindo. Goblin, Skeleton e Zombie nas hordas 1 e 2, com um chefe. O teste compara o tick de spawn, o tick de chegada, a origem de referência, o ponto de entrada, a textura e o HP. Em todas as linhas, o tempo observado foi de **0,333 a 2,733 s simulados**, com **0% de diferença por inimigo** em relação a 1280 × 720. A leitura no primeiro tick após a transição divergiu até 4,96% do tempo contínuo calculado, com granulação de 1/60 s.

| Cliente | Viewport lógico | Headless e renderização nativa | Pico na aproximação |
| --- | --- | --- | ---: |
| 1024 × 768 | 1280 × 960 | Passou | 482 px/s |
| 1280 × 720 | 1280 × 720 | Passou | 50 px/s |
| 1366 × 768 | 1280 × 720 | Passou | 50 px/s |
| 1600 × 900 | 1280 × 720 | Passou | 50 px/s |
| 1920 × 1080 | 1280 × 720 | Passou | 50 px/s |
| 1920 × 1200 | 1280 × 800 | Passou | 194 px/s |
| 2560 × 1440 | 1280 × 720 | Passou | 50 px/s |
| 2560 × 1080 | 1706 × 720 | Passou | 355 px/s |
| 3440 × 1440 | 1720 × 720 | Passou | 365 px/s |
| 3840 × 2160 | 1280 × 720 | Passou | 50 px/s |
| 5120 × 1440 | 2560 × 720 | Passou | 966 px/s |

O alvo de renderização nativo foi dimensionado nos onze casos e as bordas da arena, da loja e da preparação foram verificadas pixel a pixel. O monitor disponível é 1920 × 1080. Os tamanhos maiores foram verificados em janelas com alvo de renderização equivalente e parcialmente fora do monitor. As checagens incluem loja, maestria, confirmação de reinício, preparação, HUD, pausa e resultados. A automação também valida redimensionamento com um inimigo em aproximação e drag ativo, maximização, restauração e fullscreen. A suíte integra 1×, 2× e 4× e o smoke `GODOT_SMOKE_OK`.

No editor, a arena incorporada passou de 1600 × 900 para 1908 × 960 durante uma run com **Stretch to Fit**. O cenário ocupou o cliente, a torre manteve a base no centro e o Mage pôde ser arrastado após a maximização, com a recarga no HUD. A matriz completa em janela nativa e headless serve de equivalente para os tamanhos sem monitor físico ou área de editor correspondente.

O ciclo B04 produziu os mesmos resultados no headless 16:9 e na janela 5120 × 1440. A seed 4039292340 perdeu em 75,82 s com 27 cristais, a seed 26 venceu com 57 cristais e a seed 88 venceu com cinco heróis. Na seed 26, a torre terminou com 28 HP em 110,77 s. O registro histórico A01 mostrava 30 HP em 113,63 s. A mudança do início das colisões e da aquisição de alvos pode alterar o andamento de uma run em comparação ao legado.

## Arquivos da primeira implementação

- Novos componentes de janela e terreno em [display_layout.gd](../scripts/ui/display_layout.gd) e [arena_ground.gd](../scripts/arena_ground.gd), com seus metadados Godot. Nova matriz em [adaptive_viewport.gd](../tests/adaptive_viewport.gd) e este registro técnico.
- Configuração e layout em `project.godot`, `scenes/arena.tscn` e `scenes/session.tscn`. Câmera e inspeção em `scripts/arena.gd` e `scripts/arena_inspection.gd`.
- Simulação e entrada em `scripts/combat/{arena_combat,combat_unit,enemy,hero_drag}.gd`. Centralização de janela removeu configurações locais de `scripts/main.gd`, `scripts/sprite_preview.gd`, `scripts/session/game_session.gd` e `scripts/ui/b01_preview.gd`.
- Regressão em `tools/validate.py` e `tests/{b02_b,b04_playtest,combat,heroes,movement,reposition}.gd`. Regras atualizadas no README e em `docs/{CONTEXT,DECISIONS,GAME_DESIGN,TASKS,UI_DESIGN}.md`.

## Reprodução e aceite manual

```powershell
$studioTools = Get-Content ../../studio/config/tools.local.json | ConvertFrom-Json
& $studioTools.python tools/validate.py --test-input
& $studioTools.godot --path . --fixed-fps 60 --script res://tests/adaptive_viewport.gd
```

Para guardar capturas, acrescente `-- --capture-dir <diretório existente>` ao comando gráfico. A próxima conferência é observar a aproximação lateral e o uso da HUD em um monitor físico ultrawide.
