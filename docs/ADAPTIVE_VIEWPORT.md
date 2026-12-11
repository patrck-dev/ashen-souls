# Viewport adaptativo e independência de resolução

## Diagnóstico

A configuração anterior combinava `viewport`, aspecto padrão `keep` e escala `integer`. A saída de 1280 × 720 permanecia em 1× nas janelas de 1600 × 900 e 1920 × 1080. Sobravam, respectivamente, 160 e 320 px em cada lateral, e 90 e 180 px no topo e na base. A câmera dividia o tamanho desse viewport fixo pelo zoom. A arena também recortava as zonas de spawn pelo mundo fixo de 1504 × 944, usava um piso com a mesma extensão e validava o drop de heróis pelo retângulo visível. Mudar apenas o stretch exporia o exterior do piso, aumentaria a área de drop e poderia eliminar zonas de spawn. A árvore das cenas jogáveis usa o viewport raiz.

O painel **Game** do editor possui uma política adicional. **Fixed Size** conserva uma área de jogo fixa e **Keep Aspect Ratio** pode deixar margens no painel. Use **Stretch to Fit** para o editor entregar a área disponível ao jogo. A escala uniforme é aplicada pelo projeto dentro dessa área. A janela nativa e seu fullscreen são controlados pelo jogo.

## Regras vigentes

| Configuração | Valor |
| --- | --- |
| Referência de composição | 1280 × 720 |
| Janela inicial e mínima | 1600 × 900 e 960 × 540 |
| Stretch | Desativado, viewport igual ao cliente físico |
| Sprite | Filtro nearest e alinhamento da transformação à grade de pixels |
| Câmera | Zoom 1×, torre centralizada e origem alinhada à grade |
| Limite da área visível | 1280 × 720 px de mundo |

Cada pixel do sprite ocupa um pixel do framebuffer. O piso se estende pela janela inteira. Em dimensões ímpares, o centro da câmera pode ficar deslocado em meio pixel para que a origem caia em coordenadas inteiras.

- **Combat Bounds** é o retângulo fixo de 1280 × 720 px de mundo centrado na torre. O sprite inteiro do herói deve caber nele para o drop ser válido. A detecção acompanha a posição do herói e a movimentação respeita tanto o limite compartilhado de afastamento da torre quanto o envelope de mundo de 1504 × 944.
- **Camera Bounds** vem da transformação inversa do canvas aplicada ao retângulo lógico do viewport. O mesmo canvas converte o mouse para o mundo. Alterações de tamanho atualizam câmera, terreno e prévia de arraste por evento. O estado da run continua avançando pelo relógio de simulação.
- **Spawn Bounds** são quatro faixas fixas com 48 px de profundidade. O spawn fica fora da referência de combate, com pelo menos 12 px de margem da silhueta. O portal roxo abre atrás do inimigo, que ganha opacidade em 0,22 s e espera 1 s no ponto de spawn. O portal termina aos 1,12 s.
- **Approach** usa o segmento do spawn até o primeiro cruzamento de Combat Bounds a caminho da base. O inimigo percorre esse segmento à velocidade normal do seu tipo, em qualquer janela ou modo de visão.
- **Combat** restaura colisões e habilita alvos e ataques. A cadência de horda e o tempo de entrada usam somente a simulação.
- O terreno mantém os polígonos centrais e reflete suas extensões em coordenadas de mundo. O script redesenha ao mudar o enquadramento. Tilemaps e decoração podem ser incorporados nessa camada de cenário. A loja e a árvore usam o espaço adaptativo. Preparação e resultados mantêm a composição centralizada sobre o cenário. HUD, pausa e confirmação de reinício usam o layout de controles do Godot.

**F2**, ou `-- --inspect-arena`, abre a inspeção com cliente, viewport, aspecto, escala, zoom, retângulos de câmera e combate, faixas de spawn e dados dos cinco inimigos vivos mais recentes. **F11** alterna tela cheia na janela independente e restaura o modo anterior.

## Validação da escala inteira

A matriz gráfica cobre 14 tamanhos de cliente, de 960 × 540 a 5120 × 1440. Compara os pixels de uma textura de origem com os blocos do framebuffer em fatores inteiros, verifica a câmera, as bordas do canvas, a interface e o arraste durante redimensionamento. Também verifica a renderização em tela cheia. A simulação compara 48 spawns por cenário com a referência e mede a velocidade antes da entrada em combate.

## Resultados históricos da escala fracionária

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

## Arquivos da entrega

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

Para guardar capturas, acrescente `-- --capture-dir <diretório existente>` ao comando gráfico. Próxima conferência manual: acompanhar a leitura da interface e a percepção da aproximação lateral em um monitor físico ultrawide a 1×, 2× e 4× e testar o alcance de um herói reposicionado junto à borda lógica.
