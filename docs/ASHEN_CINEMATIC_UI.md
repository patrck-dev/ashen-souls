# Ashen Cinematic UI

**Ciclo encerrado em 16/12/2026.** UI-R01 a UI-R06 implementadas, verificadas e aprovadas pelo desenvolvedor. A verificação abaixo registra a cobertura técnica já executada. O aceite encerra o ciclo de interface e não abre uma nova etapa.

| Etapa | Implementado no F5 | Validação registrada |
| --- | --- | --- |
| UI-R01 | Santuário com loja, saldo, seleção, compra explícita, reservas e equipamento da próxima jornada. | `GODOT_SANCTUARY_HOME_OK`. Compra, recarga, foco, hover, rolagem e retorno da preparação. |
| UI-R02 | Galeria de Heróis com descoberta, filtros, atributos e maestria individual. Maestria Global com zoom, requisitos, custos e compras reais. | `GODOT_CINEMATIC_METAPROGRESSION_OK`. Compras nas duas moedas e geometria de 26 nós visuais e 25 conexões, sem cruzamentos ou travessias de nós. O grafo representa 42 compras globais. |
| UI-R03 | Coleção de 20 relíquias com descoberta, efeitos, capacidade e equipar/remover. Bestiário com 30 comuns e 9 chefes, filtros, atributos e histórico. Passivas de maestria dos comuns conforme as regras vigentes. | `GODOT_CINEMATIC_COLLECTIONS_OK`. Descoberta, filtros, persistência, carga, histórico, maestria e foco. |
| UI-R04 | Preparação com confirmação, HUD independente da câmera, Barra de Almas, vida, recursos, reposicionamento e cartas animadas com fila. As 13 cartas ativas usam resolução automática. | `GODOT_SOUL_CARD_PRESENTATION_OK`. Cartas consecutivas, Esc e clique direito sem consumo ou reroll, pausa, reposicionamento, HUD, HP do chefe e ensaio pontual com 180 comuns E11. |
| UI-R05 | Avisos de chefes, painel independente de eventos, baú intermediário com recompensas elegíveis e resultados de vitória/derrota com dados reais e retorno ao Santuário. | `GODOT_CINEMATIC_ENCOUNTERS_OK`, `GODOT_WORLD_EVENTS_MAIN_OK` e `GODOT_DEMON_LORD_TERMINAL_OK`. Crédito único, fila antes da transição, falha de gravação e nova tentativa, vitória/derrota, retorno e guarda terminal. |
| UI-R06 | Splash, menu com Jogar/Continuar, Configurações e Sair, carregamento do Santuário com progresso real, transições leves, pausa, diálogos, tooltips e cursores. | `GODOT_CINEMATIC_NAVIGATION_OK` e smoke `GODOT_SMOKE_OK`, com rechecagens das etapas anteriores. Fluxo integrado com mouse e teclado, foco, pausa, retorno, confirmação e reversão de vídeo, 12 idiomas em Configurações e menu em 1280×720, 1600×900, 1920×1080 e 1600×720. |

As validações focais usaram perfis descartáveis quando havia progresso ou configurações a gravar. Os registros detalhados, capturas e instruções de conferência ficam no histórico da entrega em `docs/TASKS.md` no projeto Godot.

## Arquitetura e ajustes no Inspector

Os caminhos abaixo são relativos a `res://` no projeto Godot. A apresentação consome o perfil, os catálogos, a jornada e o serviço de Configurações existentes. As cenas organizam a leitura e encaminham ações aos respectivos serviços.

| Recurso | Responsabilidade e pontos de ajuste |
| --- | --- |
| `data/ui/sanctuary_home_theme.tres` | Theme central. Ajuste fontes, cores, margens, espaçamentos e StyleBoxes por variação. Inspecione normal, hover, foco, pressionado e desabilitado nos botões e seletores. Painéis, slots, barras, tooltips e diálogos também usam esse Theme. |
| `scenes/ui/cinematic_backdrop.tscn` | Fundo reutilizado. Na instância, ajuste textura, enquadramento e modulação de **Art**, intensidade dos gradientes e `reveal_duration`. Preserve o recorte proporcional e a legibilidade nas zonas de leitura. |
| `scenes/ui/metaprogression_view.tscn` e `scenes/ui/cinematic_collection.tscn` | Galeria e árvore compartilham a primeira cena. Relíquias e Bestiário compartilham grade, filtros, slots e ficha na segunda. Ajuste os fundos e larguras/largura relativa de detalhe exportados em metaprogressão e os Containers nas coleções. Preserve IDs, topologia e disponibilidade por descoberta. |
| `scenes/ui/arena_run_hud.tscn` | Ajuste âncoras, separações e `soul_fill_duration`. `sample_interval` controla a frequência de atualização visual. Vida da torre e do chefe reage a sinais. |
| `scenes/ui/arena_encounter_view.tscn` e `scenes/ui/run_results_view.tscn` | Ajuste `fade_duration`, `notice_duration` e `chest_frame_duration` para apresentação e `victory_art`/`defeat_art` para fundos de resultado. O crédito e as regras de encerramento pertencem à jornada e ao perfil. |
| `scenes/ui/main_menu.tscn`, `scenes/ui/arena_pause.tscn`, `scenes/ui/settings_screen.tscn` e `scenes/ui/sanctuary_home.tscn` | Ajuste a opacidade da cobertura e `reveal_duration` nos modais e menu, ou `entry_reveal_duration` no Santuário. Preserve o ciclo de foco, os retornos por Esc e a confirmação de vídeo de 15 s. Splashes são configuradas em **Project Settings → Application → Boot Splash**. |

Para uma revisão visual futura, abra pelo F5 e confira o contexto alterado com mouse e teclado, em janela redimensionada e em EN/PT-BR. Use a janela separada para aplicar e reverter modo de vídeo.

## Assets

- `assets/runtime/ui/cinematic/` contém Candlelight, atlas de recursos e contratos, fundos de Heróis, Maestria, Relíquias e Bestiário, emblemas, estados, `basic-attacks/`, `hero-skills/`, `boss-reward-chest.png` e `results/{victory,defeat}.png`.
- `assets/runtime/ui/cinematic/entry/` contém `ruined-abbey.png`, `pixel-wordmark.png`, `forgotten-knowledge.png`, `splash-screen.png` e `cursors.png`. Os cinco PNGs da UI-R06 coincidem por SHA-256 com a origem. O atlas de cursores usa quatro regiões em memória, com ponteiros ancorados na ponta e retículo no centro.
- `assets/runtime/cards/` contém frente, verso e atlas de cartas reaproveitados. `data/ui/` contém as regiões de atlas. Sprites de heróis e inimigos e ícones de relíquias usam os catálogos já importados. [Biblioteca oficial](https://github.com/patrck-dev/codex-game-studio/tree/main/ashen-souls/visual-assets)

## Limitações e pendências conhecidas

- As chaves novas têm EN e PT-BR, com fallback EN nos demais idiomas. A disponibilidade dos 12 idiomas em Configurações foi verificada.
- O loading do Santuário pode durar poucos quadros. A arena já preparada e as transições de profundidade reutilizam a instância existente.
- O preview B01 referencia a antiga `tower/sprite.png`. Há um recorte de rótulo conhecido na GameSession legada. Ambos ficam fora do fluxo principal aprovado.
- O ensaio E11 desta entrega foi pontual. Metas de desempenho em escala seguem o registro operacional próprio. O wireframe de mira manual permanece referência histórica diante da resolução automática vigente.
