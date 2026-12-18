# Roadmap do protótipo

## Sanctuary Lobby Redesign · aguardando aceite

A loja compacta, as relíquias, a formação animada e o acesso à Arena estão disponíveis pelo F5. O teste dirigido do Lobby usa perfis isolados para cobrir a compra, o reroll, a reabertura, a navegação e a igualdade entre a formação exibida e a equipe da Arena. A próxima tarefa é o aceite visual das capturas em 1280 × 720 e 1920 × 1080. [Decisão](DECISIONS.md#17122026--lobby-de-recrutamento-do-sanctuary)

## Ciclo de vida do Lobby e da Arena · aguardando aceite

Implementados o fluxo da Splash Screen ao Sanctuary, o carregamento prévio das cinco abas, o fade de 0,24 s e a liberação das interfaces na confirmação da batalha. O retorno reconstrói o Lobby a partir da sessão preservada. A entrega passou por verificação estática de GDScript e do diff. Próxima tarefa do desenvolvedor no F5: conferir abertura, troca de abas, cancelamento da preparação e ciclos sucessivos de combate e retorno, incluindo progressão e memória. [Decisão](DECISIONS.md#17122026--ciclo-de-vida-do-lobby-e-da-arena)

## Time Distortion, Freeze e Black Hole · aguardando aceite

O relógio agora antecede a Distorção Temporal. Freeze aumentou para 230 px e interrompe ataques dos comuns congelados. Black Hole desenha o sprite acima dos inimigos e mantém a área de influência no chão. Passaram o smoke da cena inicial, o teste focal de cartas e a inspeção renderizada. O próximo passo é o aceite em **F5 → Santuário → Hero Lab → Roguelike Cards**, com **F6** para conferir a geometria. [Parâmetros e procedimento](ROGUELIKE_CARDS_UI.md)

## Revisão das sete cartas ofensivas · aguardando aceite

Os VFX oficiais e as regras revisadas estão disponíveis no F5 em **Santuário → Hero Lab → Roguelike Cards**. Skeleton Army e Raise the Dead compartilham a unidade e a resolução de atributos. A próxima tarefa é validar pelo F5 o visual das cartas, a leitura das áreas e a referência de atributos de Skeleton Army. [Parâmetros, configuração e procedimento](ROGUELIKE_CARDS_UI.md)

Ashen Cinematic UI concluída e aprovada em 16/12/2026. [Registro consolidado](ASHEN_CINEMATIC_UI.md)

O novo 1× usa o ritmo do antigo 2×. Os controles de playtest oferecem 1×, 2× e 3× relativos a essa base. Passaram `GODOT_RUN_SPEED_OK`, `GODOT_SMOKE_OK` e a revisão renderizada da HUD nas três resoluções. O validador geral parou na importação do preview B01, que referencia `assets/runtime/tower/sprite.png` ausente. Próxima conferência pelo F5 em uma partida com a horda ativa.

## Refinamento da HUD de combate · aguardando aprovação

A faixa superior da [HUD](../scenes/ui/arena_run_hud.tscn) mantém profundidade, marcos, relógio e encontro à esquerda, a Barra de Almas centralizada e recursos e pausa à direita. Os marcos dividem a linha do valor da profundidade. O painel da torre usa uma barra de 5 px e a orientação de reposicionamento fica junto à vida. A barra global do chefe e o painel contextual sobem para acompanhar a faixa. Velocidade e FPS ficam alinhados à direita, em duas linhas.

| Elemento | Antes | Depois |
| --- | --- | --- |
| Faixa superior | 1232 × 87 | 1248 × 48 |
| Barra de Almas | 410 × 12 | 214 × 6 |
| Painel da torre | 266 × 82 | 204 × 54 |
| Controles de velocidade | 200 × 40 | 125 × 30 |
| Rótulo de FPS | 96 × 24 | 68 × 17 |

Medidas em pixels lógicos. As três resoluções mantêm a composição lógica de 1280 × 720. As variações `HUDPlate`, `HUDCaption`, `HUDValue` e `HUDButton` no [Theme compartilhado](../data/ui/sanctuary_home_theme.tres) concentram estilo e tipografia. Os espaçamentos, âncoras e tamanhos mínimos estão na cena e podem ser ajustados pelo Inspector. O encaixe dos controles de velocidade e FPS no fluxo da arena está em `scripts/session/sanctuary_flow.gd`.

O [teste visual](../tests/hud_visual_review.gd) passa pelo menu, Santuário, compra de contrato e confirmação da arena com perfil descartável. Capturas comparativas e medições em 1280 × 720, 1600 × 900 e 1920 × 1080. A verificação confere os limites da tela, a faixa de leitura nas três zonas, a centralização da Barra de Almas e a separação entre velocidade e FPS. Resultados `GODOT_HUD_VISUAL_OK` e `GODOT_SOUL_CARD_PRESENTATION_OK`, incluindo pausa, retomada, cartas e HUD de chefe.

## UI-R06 · Menu principal, carregamento, configurações e pausa

O F5 inicia com a splash oficial, seguida do [menu principal](../scenes/ui/main_menu.tscn). **Jogar/Continuar** usa o perfil existente e abre o Santuário. **Configurações** está disponível no menu, no Santuário e na pausa. **Sair** encerra pela ação nativa. O Santuário tem retorno ao menu e **Continuar** recupera o perfil já aberto.

- **Carregamento e transições.** A [cena de carregamento](../scenes/ui/sanctuary_loading.tscn) usa Forgotten Knowledge durante a leitura em segundo plano do Santuário. O indicador acompanha o progresso do recurso e pode aparecer por poucos quadros. A arena começa na instância já preparada e as profundidades reutilizam a arena. As entradas do menu, do Santuário e dos modais usam transições curtas de opacidade, com duração ajustável no Inspector.
- **Configurações, pausa e acabamento.** As [Configurações](../scenes/ui/settings_screen.tscn) reaproveitam o serviço de vídeo, idiomas, presets e confirmação de 15 segundos. O [painel de pausa](../scenes/ui/arena_pause.tscn) usa o estado existente da jornada. Esc volta ao painel a partir de Configurações, restaura o foco e retoma somente na ação seguinte. O Theme cobre tooltips, seletores e confirmações. O atlas oficial alimenta os quatro cursores nativos, com hotspots de ponteiro na ponta e retículo no centro. A revisão também aplicou o cursor de seleção aos controles interativos das telas aprovadas.
- **PNGs desta etapa.** `ruined-abbey.png`, `pixel-wordmark.png`, `forgotten-knowledge.png`, `splash-screen.png` e `cursors.png` em [assets/runtime/ui/cinematic/entry](../assets/runtime/ui/cinematic/entry/), conferidos por SHA-256 com as origens oficiais. [Biblioteca oficial](https://github.com/patrck-dev/codex-game-studio/tree/main/ashen-souls/visual-assets)

| Etapa | Interfaces | Arte usada |
| --- | --- | --- |
| UI-R01 | Santuário, loja, reservas e loadout | Candlelight e atlas de recursos e contratos |
| UI-R02 | Heróis e Maestria Global | Dois fundos, dois emblemas e 28 ícones de ataques e habilidades |
| UI-R03 | Relíquias e Bestiário | Dois fundos, cinco estados e um emblema. Ícones de relíquias e sprites de combate reaproveitados |
| UI-R04 | Preparação, HUD, cartas e prévia de reposicionamento | Frente, verso e atlas oficial das cartas já importados |
| UI-R05 | Chefes, eventos, baús e resultados | Atlas do baú e fundos de vitória e derrota |
| UI-R06 | Menu, splash, carregamento, transições, Configurações e pausa | Cinco PNGs de entrada e cursores |

As seis etapas compartilham o [Theme](../data/ui/sanctuary_home_theme.tres), a [cena de fundo](../scenes/ui/cinematic_backdrop.tscn), controles de navegação e foco, estilos de botões e painéis, slots, coleções, barras e tooltips.

- **Validação da UI-R06.** `GODOT_SMOKE_OK`, `GODOT_CINEMATIC_NAVIGATION_OK`, `GODOT_SANCTUARY_HOME_OK`, `GODOT_SOUL_CARD_PRESENTATION_OK`, `GODOT_WORLD_EVENTS_MAIN_OK` e `GODOT_CINEMATIC_ENCOUNTERS_OK` em perfis descartáveis. O [teste de navegação](../tests/cinematic_navigation.gd) cobre teclado e mouse, retorno às coleções, foco dos modais, mudança e persistência de idioma, prévia, reversão e confirmação de vídeo, preparação, pausa, retomada e retorno ao Santuário. Menu conferido em 1280 × 720, 1600 × 900, 1920 × 1080 e 1600 × 720. Configurações verificadas nos 12 idiomas disponíveis. O teste de derrota passou a conferir o tamanho da textura de ruína configurada na cena, que agora mede 128 × 160.
- **Limitações conhecidas.** O modo de vídeo do jogo é testável na janela separada do Godot. As chaves novas têm EN e PT-BR com fallback em inglês. A referência antiga a `tower/sprite.png` no preview B01 e o recorte de rótulo da GameSession legada ficam fora do fluxo principal.
- **Conferência pelo F5.** Abra Configurações, navegue por Tab e volte com Esc. Use **Jogar/Continuar** e percorra Heróis, Maestria, Relíquias e Bestiário pelo Santuário. Adquira um contrato, confirme **Batalhar**, pressione Esc, abra Configurações e use Esc para voltar à pausa e retomar. O retorno ao menu fica no rodapé do Santuário.
- **Aceite.** UI-R06 aprovada pelo desenvolvedor. Ciclo UI-R01 a UI-R06 encerrado em 16/12/2026.

## UI-R05 · Chefes, eventos, recompensas e resultados

O F5 apresenta avisos breves de chegada e derrota, com o nome e a barra de vida do chefe no HUD quando a entidade entra na arena. A [cena de encontro](../scenes/ui/arena_encounter_view.tscn) usa o Theme compartilhado e expõe duração dos avisos e quadros do baú. Os eventos mantêm [painel próprio](../scenes/ui/world_event_hud.tscn), com objetivo, tempo, estado e recompensa. Uma oferta de cartas tem prioridade visual e o painel do evento volta após a escolha.

- **Recompensas.** O baú intermediário usa os quatro quadros oficiais e mostra carga garantida e relíquia pendente somente quando o serviço a oferece. **Continuar** confirma uma única vez e entrega o controle à fila e à transição existentes.
- **Resultados.** Vitória e derrota compartilham uma [cena com arte própria](../scenes/ui/run_results_view.tscn) e dados do resultado terminal. A ficha mostra profundidade, duração, baixas, recursos e progresso confirmado. Quando a escrita falha, o resultado sinaliza pendência e permite tentar salvar de novo antes de retornar.
- **Arte.** Três PNGs oficiais em [assets/runtime/ui/cinematic](../assets/runtime/ui/cinematic/), com `boss-reward-chest.png` e `results/{victory,defeat}.png`. Os ícones existentes de eventos, recursos, contratos e relíquias foram reaproveitados. [Biblioteca oficial](https://codex-game-studio.vercel.app/ashen-souls/visual-assets/)
- **Validação.** `GODOT_SMOKE_OK`, `GODOT_CINEMATIC_ENCOUNTERS_OK`, `GODOT_WORLD_EVENTS_MAIN_OK` e `GODOT_DEMON_LORD_TERMINAL_OK`. Testes focais no perfil descartável cobriram chegada, HP, evento natural, crédito único do baú, fila, derrota com falha de escrita e nova tentativa, vitória, retorno, recarga e derrota simultânea no encontro final. Capturas EN e PT-BR em 1280 × 720, 1600 × 900 e 1920 × 1080.
- **Aceite.** UI-R05 aprovada pelo desenvolvedor. [Entrega seguinte](#ui-r06--menu-principal-carregamento-configurações-e-pausa)

## UI-R04 · Preparação da arena, HUD e cartas

O F5 usa a [faixa de preparação](../scenes/ui/arena_preparation.tscn) sobre a arena, com retratos dos heróis reencarnados, categoria, PV, carga de relíquias e confirmação **Batalhar**. A arena mantém a mesma instância entre a preparação e o combate. O [HUD](../scenes/ui/arena_run_hud.tscn) mostra profundidade, marcos, relógio, próximo chefe, Barra de Almas e recursos da jornada. Vida da torre e do chefe reagem a sinais. Os demais valores usam amostragem de 0,1 s e atualizações imediatas de fase e pausa. Os indicadores de mundo e a prévia de reposicionamento usam a implementação da arena.

- **Cartas.** A oferta se abre sobre a arena escurecida, com título e atalhos separados do HUD. Entradas, flip, hover, saída e Ashen Burn mantêm as animações e a fila vigentes. A frente, o verso e o atlas já presentes são iguais aos PNGs oficiais. [Biblioteca oficial](https://codex-game-studio.vercel.app/ashen-souls/visual-assets/)
- **Mira.** O wireframe descreve confirmação e cancelamento para cartas com mira. A revisão funcional vigente resolve automaticamente as 13 ativas no F5. A oferta mantém o mesmo ID e as mesmas cartas quando recebe Esc ou clique direito, e o reposicionamento conserva a prévia e a validação do destino. [Direção de interface](https://codex-game-studio.vercel.app/ashen-souls/ui-direction/) · [Regras vigentes](ROGUELIKE_CARDS_UI.md)
- **Validação.** `GODOT_SMOKE_OK` e `GODOT_SOUL_CARD_PRESENTATION_OK` em perfil descartável, com preparação, HUD EN/PT-BR, chegada e HP do chefe, pausa, retomada, reposicionamento, ofertas consecutivas e um ensaio visual curto com 180 inimigos E11. Capturas em 1280 × 720, 1600 × 900, 1920 × 1080 e redimensionamento.
- **Aceite.** UI-R04 aprovada pelo desenvolvedor. [Entrega seguinte](#ui-r05--chefes-eventos-recompensas-e-resultados)

## UI-R03 · Relíquias e Bestiário

As entradas **Relíquias** e **Bestiário** estão disponíveis pelo F5. A [cena de coleção compartilhada](../scenes/ui/cinematic_collection.tscn) usa o Theme e o fundo configurável aprovados, com grade navegável, slots, filtros, painel de detalhes e retorno de Configurações.

- **Relíquias.** Forgotten Vault enquadra a grade de 20 itens, os slots vazios, bloqueados ou equipados e a capacidade real da Maestria Global. A ficha mostra a especialidade e o efeito do catálogo após a descoberta. Ações de equipar e remover passam pelo serviço de carga existente. A novidade vem do recibo da última jornada concluída.
- **Bestiário.** Forbidden Archive reúne 30 monstros e 9 chefes com filtros de nível e classificação, silhuetas para entradas desconhecidas e sprites oficiais no palco. As fichas leem o histórico, os atributos e as habilidades já existentes. Nos monstros, a barra satura no marco e o total de eliminações continua visível, com a passiva e o selo adquirido. Chefes têm ficha e histórico.
- **Arte.** Oito PNGs oficiais em [assets/runtime/ui/cinematic](../assets/runtime/ui/cinematic/), com os fundos finais, cinco ícones de estado em `states/` e o selo `bestiary-emblem-01.png`. Os 20 ícones individuais de relíquias e os sprites de combate já estavam no projeto e foram reaproveitados. [Biblioteca oficial](https://codex-game-studio.vercel.app/ashen-souls/visual-assets/)
- **Validação.** `GODOT_SMOKE_OK` e `GODOT_CINEMATIC_COLLECTIONS_OK`. Em janela e com perfil descartável, a verificação cobriu descoberta, carga, capacidade, persistência, filtros, histórico, maestria, retorno e foco. Capturas EN/PT-BR e inspeção em 1280 × 720, 1600 × 900, 1920 × 1080 e redimensionamento.
- **Aceite.** UI-R03 aprovada pelo desenvolvedor. [Entrega seguinte](#ui-r04--preparação-da-arena-hud-e-cartas)

## UI-R02 · Heróis e Maestria Global

Aprovada a UI-R01, as entradas **Heróis** e **Maestria Global** do Santuário passaram à composição Ashen Cinematic UI. A [cena compartilhada](../scenes/ui/metaprogression_view.tscn) reutiliza o Theme e o fundo configurável da UI-R01. Configurações está disponível nas duas telas e retorna ao contexto aberto.

- **Heróis.** Galeria filtrável por categoria e nome, idle oficial sobre o círculo ritual, silhueta para classe desconhecida e ficha de descoberta. Atributos base e efetivos permanentes, ataque e habilidade vêm do resolver. A trilha I–V mostra estágio, efeito, custo e requisitos. A confirmação usa o serviço de compra existente.
- **Maestria Global.** Seis filtros, arraste, zoom ancorado, legenda e caminho em destaque. A geometria preserva a topologia de 26 nós visuais e 25 conexões, que representa 42 compras em cadeias, e o painel usa os custos, requisitos, saldos e efeitos do progresso real.
- **Arte.** Em [assets/runtime/ui/cinematic](../assets/runtime/ui/cinematic/), os fundos `heroes-background.png` e `mastery-tree-background.png`, dois emblemas estáticos de alma e os 28 ícones em `basic-attacks/` e `hero-skills/` são os PNGs oficiais. Os dois fundos finais estavam disponíveis. [Biblioteca oficial](https://codex-game-studio.vercel.app/ashen-souls/visual-assets/)
- **Validação.** `GODOT_SMOKE_OK`, `GODOT_CINEMATIC_METAPROGRESSION_OK` e teste exclusivo de geometria com 0 cruzamentos e 0 travessias, incluindo o grafo completo atrás dos filtros. Teste em janela com perfil descartável, EN/PT-BR, compras confirmadas nas duas moedas, retorno e foco, 1280 × 720, 1600 × 900, 1920 × 1080 e redimensionamento.
- **Aceite.** UI-R02 aprovada pelo desenvolvedor. [Entrega seguinte](#ui-r03--relíquias-e-bestiário)

## UI-R01 · Ashen Cinematic UI

Após Jogar/Continuar no F5, o Santuário abre com Candlelight em tela cheia, preparação à esquerda e loja à direita. O [Theme compartilhado](../data/ui/sanctuary_home_theme.tres) reúne tipografia, espaçamento, botões, navegação, listas, painéis, slots e tooltip. A [cena de fundo](../scenes/ui/cinematic_backdrop.tscn) permite ajustar o enquadramento, os gradientes e a duração da entrada no Inspector. A interface apresenta as reservas, o loadout e o estoque do perfil, com compra confirmada pelo botão Adquirir e início explícito após a preparação. [Direção Ashen Cinematic UI](https://codex-game-studio.vercel.app/ashen-souls/ui-direction/)

- **Arte.** Os PNGs oficiais `candlelight.png` e `ashes-souls-gold-contracts.png` estão em [assets/runtime/ui/cinematic](../assets/runtime/ui/cinematic/), iguais aos arquivos de origem. As regiões `*_cinematic.tres` em [data/ui](../data/ui/) usam uma única textura para moedas, cinzas, almas e contratos. Os slots de relíquias reaproveitam os ícones existentes e o fallback por especialidade. [Biblioteca oficial](https://codex-game-studio.vercel.app/ashen-souls/visual-assets/)
- **Validação.** `GODOT_SMOKE_OK` na cena inicial e `GODOT_SANCTUARY_HOME_OK` em janela com perfil descartável. Navegação e foco, hover, compra, recarga, preparação, estados das ofertas, rolagem de dez itens, EN/PT-BR e fallback EN em alemão. Inspeção de capturas em 1280 × 720, 1600 × 900 e 1920 × 1080, com testes adicionais de redimensionamento. A suíte geral parou na falha já registrada de enquadramento de um rótulo da GameSession legada.
- **Aceite.** UI-R01 aprovada pelo desenvolvedor. [Entrega seguinte](#ui-r02--heróis-e-maestria-global)

## Áreas elípticas

Implementação disponível no F5. Os limites, os pulsos, o Freeze, a atração do Black Hole e a seleção automática usam a geometria compartilhada. O F6 mostra as áreas reais das ações e das cartas em conjunto com os alcances. Próxima tarefa é a validação manual conforme o [roteiro do Hero Lab](HERO_LAB.md#áreas-elípticas).

- Geometria e alcance em `ground_area.gd`, `ground_area_settings.gd`, `data/ground_area_settings.tres`, `hero_action_area.gd`, `combat_target.gd` e `hero.gd`.
- Aplicação em `hero_skills.gd`, `persistent_damage_areas.gd`, `soul_card_targeting.gd`, `soul_card_casting.gd`, `lightweight_enemy_group.gd`, `boss_special.gd` e `world_event_director.gd`.
- Apresentação em `skill_visuals.gd`, `soul_card_visuals.gd`, `hero_action_effect.gd`, `hero_action_visuals.gd`, `enemy_foundation_lab.gd` e `data/heroes/actions/bard/skill.tres`.
- Validação em `tests/soul_choices.gd` e `tests/hero_skills.gd`. Passaram a importação isolada, `GODOT_SMOKE_OK`, `GODOT_SOUL_CHOICES_OK`, a suíte de chefes supremos e a inspeção renderizada do Hero Lab. Os testes de alcance de Divine Reach e Echoing Anthem passaram após adaptar as posições à elipse. A suíte completa de heróis ainda reproduz falhas também observadas com a proporção circular de 1,0.

Na proporção padrão a superfície coberta cai pela metade, com possível redução de alvos quando eles se distribuem pelo eixo vertical. A regra de dano, cura e cadência permanece a mesma. As verificações usam os candidatos já disponíveis, com fator vertical em cache e sem novas consultas físicas ou loops de atualização. O impacto em FPS ainda aguarda observação pelo F5.

## Time Distortion

A 48ª carta usa lentidão experimental por arena. Próxima etapa é o aceite pelo F5. [Parâmetros e validação](ROGUELIKE_CARDS_UI.md#time-distortion--efeito-experimental)

## Black Hole e Freeze

Cartas experimentais com controle integrado ao E11. Próxima tarefa é o aceite pelo F5. [Parâmetros e validação](ROGUELIKE_CARDS_UI.md#black-hole-e-freeze--efeitos-experimentais)

## Cartas roguelike · efeitos automáticos

As 48 cartas resolvem automaticamente após o Ashen Burn e a retomada da simulação. Ofertas consecutivas mantêm a pausa e registram as escolhas em ordem. As 13 ativas usam seleção automática, parâmetros em Resource e VFX geométricos provisórios. Próxima tarefa: aceite pelo F5. [Catálogo, Inspector e roteiro do Hero Lab](ROGUELIKE_CARDS_UI.md)

## Enemy Hit Flash

Os inimigos comuns do E11 recebem uma mistura de 75% de branco por 0,10 s após dano efetivo, com intervalo mínimo de 0,12 s entre flashes. Quando a pose de impacto começa com um flash, ela permanece por mais 0,20 s na cor original. O material é compartilhado e removido antes do Ashen Fade. A próxima tarefa é a conferência manual pelo F5.

## Torre animada

A arena usa `tower-idle.png` na escala nativa, com quatro quadros em loop a 8 FPS e colisão de 80 × 30 px alinhada à base. A máscara de oclusão acompanha o quadro atual. Passaram a inicialização da cena principal, os testes de arena e reposicionamento e a conferência visual com o contorno da colisão. A próxima conferência é no F5, durante uma partida.

## World Events · revisão de 14/12/2026

A cena principal aberta por **F5** usa o World Event Director para os quatro eventos naturais. O catálogo tem 47 cartas em seis categorias, com os pesos relativos anteriores. O Hero Lab oferece os eventos em uma aba própria e usa o mesmo executor de objetivos, HUD e recompensas.

Abra [WorldEventDirector](../scenes/world_event_director.tscn) no Inspector para editar as chances por profundidade (30%, 40%, 50%, 60%, 60%), a janela da Profundidade I (120 a 180 s), a janela das demais (60 a 120 s), o aquecimento de 120 s, o bloqueio final de 60 s, o intervalo de 30 s e os parâmetros dos encontros. A tentativa usa o relógio ativo e exige que uma horda já tenha sido emitida. Uma ocorrência iniciada consome a vaga da profundidade mesmo se falhar. Um único tipo pode ocorrer duas vezes por run.

Passaram a importação, o smoke da cena principal, os testes focais de World Events e o teste da cena principal com os quatro botões do Hero Lab, ocorrência natural, HUD e crédito único na Soul Bar. A inspeção visual em 1280 × 720 conferiu o Tesouro Esquecido no laboratório e o Altar Amaldiçoado na run. A suíte de cartas também foi executada e registrou uma divergência no cenário de cura de Sacred Devotion, fora do escopo da revisão.

Para conferir, abra **F5 → Hero Lab → Unidades**, adicione heróis e acione cada encontro na aba **Eventos mundiais**. Use **Cancelar evento mundial** entre testes e retome a simulação para avançar o objetivo. Para conferir a ocorrência natural, reserve um contrato no Santuário, inicie a batalha e observe a janela ativa de 120 a 180 s da primeira profundidade. A chance é de 30% nessa tentativa. A próxima tarefa é a conferência manual e o aceite do desenvolvedor.

## Ataques, skills e VFX 2.0

Os 14 básicos e as 14 skills usam o mesmo runtime na partida e no Hero Lab. O [guia da entrega](HERO_ACTION_RESOURCES.md) reúne os Resources, o inventário dos 30 PNGs, os valores provisórios e o fluxo de teste manual. Nature’s Grasp seleciona o centro por concentração de inimigos e cria quatro círculos de dano sincronizados aos espinhos, inclusive contra chefes. Area Shield usa a proteção coletiva como única aplicação.

A importação no Godot 4.7.2, a inicialização com `GODOT_SMOKE_OK`, o carregamento dos 28 Resources e dos 30 atlas e a abertura do Hero Lab em pausa passaram. A revisão seguinte ajusta a animação dos básicos, as posições e escalas de VFX, as cadências de Whirlwind e Fury Attack e as áreas de Arrow Rain, Fire Nova e Nature’s Grasp. A revisão passou na importação, na inicialização com `GODOT_SMOKE_OK`, no carregamento de Resources, na triangulação da área desenhada e na abertura do Hero Lab em pausa. Na revisão seguinte, Arrow Rain passou a usar um retângulo, Nature’s Grasp ganhou quatro áreas locais, Fury Attack passou a 1,6 s e os efeitos de chão passaram a acompanhar a ordenação por Y da torre. O Hero Lab voltou a mostrar barras nos inimigos feridos. Importação, GODOT_SMOKE_OK, geometria, relógio dos círculos e abertura do laboratório em pausa passaram. O atalho F6 reúne contornos, marcas de impacto e trajetórias. A revisão ampliou a cobertura de Whirlwind, aproximou o Bard, acelerou Fury Attack e ajustou a oclusão da nuvem pela torre. A importação, GODOT_SMOKE_OK, a abertura do Hero Lab em pausa e a alternância por F6 passaram. A revisão de alinhamento elevou as áreas solicitadas e reduziu Poison Flask de 70 para 50 u, preservando a posição da fumaça. Passaram a importação, a inicialização, o carregamento dos Resources e a checagem geométrica no laboratório em pausa. A revisão seguinte elevou Holy Bolt em 22 u, alinhou as faixas do Lancer aos 55 u visíveis nos quadros de acerto e baixou a aterrissagem de Poison Flask em 26 u. A importação, a inicialização e a checagem geométrica no laboratório em pausa passaram. A próxima tarefa é a conferência visual e funcional com F5.


## Resolver de atributos · P02

P02.1 (baseline) e P02.2 (resolver isolado) aprovadas. A P02.3 integra o caminho legado de resolução à Run e ao Hero Lab. O teste funcional dos 56 efeitos compara as saídas do combate com a fixture congelada. A P02 aguarda o playtest e o aceite do desenvolvedor antes da P03.

## Fundação P01 · Plano Operacional 1.0

- P00 aprovada. Auditoria do checkout e divergências de design registradas.
- P01.1 aprovada. Catálogo de espécies e contextos explícitos.
- P01.2 aprovada. Baixa lógica e deltas por espécie em memória.
- P01.3 aprovada no escopo experimental. Recibo e migração v4 somente para fixtures. O perfil normal continua v3.
- P01.4 implementada, testada tecnicamente e inspecionada em 1280 × 720. Aguarda aceite do desenvolvedor. [Localização, playtest isolado e benchmark](P01_FOUNDATION.md).
- P01 e P02 aguardam a aprovação da fundação integrada. A P02 terá a resolução de atributos como escopo.

## Enemy System 2.0 · E11

O runtime leve de comuns atende **Batalhar**, Survival, Skill Test, Sandbox, combate e stress do Hero Lab. Os experimentos de hordas, status negativos de comuns e variantes de caminhada foram removidos. Recursos usados pelo Minimal Enemy Benchmark, buffs aliados, efeitos e regras do chefe permanecem. Nature's Grasp conserva os pulsos próprios do chefe para manter o comportamento da E10. [Hero Lab](HERO_LAB.md) · [Especificação](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/enemy-system-2.md)

A validação headless confirmou importação, `GODOT_SMOKE_OK` e `GODOT_ENEMY_AI_OK`. A checagem focada cobriu spawn, pausa e passo único, colisão e retomada, morte e fade, cristal único, respawn, combate do chefe, cura, invocação, Survival, maestria em partida e integridade do save após sair do Lab. A E11 foi aprovada pelo desenvolvedor em 12/12/2026. A abertura direta de `enemy.tscn` voltou a funcionar após a correção da referência ao script removido. [Plano Operacional 1.0](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/operational-development-plan.md) · [Validação da cena legada](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/relatorios/p01-2-evento-baixa-logica-deltas.md)

## Enemy System 2.0 · E10

As 56 maestrias individuais foram auditadas. Sete entradas foram atualizadas para o combate leve e as outras 49 mantêm seus efeitos. O mesmo resolver aplica as melhorias em **Batalhar**, no Survival e no cenário **E06 — Combate com leves**. A árvore mantém IDs, topologia, custos e aquisições. [Catálogo de efeitos](HERO_MASTERIES_SPEC.md#4-catálogo-completo-e-testes-focais) · [Teste no Hero Lab](HERO_LAB.md#combate-com-inimigos-comuns)

A checagem headless passou na importação, na inicialização e no fluxo focado da E10. Cobriu carregamento de save anterior, compra repetida, isolamento do Lab, alcance e dano do Mage, cone do Guardian, raio e pulsos do Druid, duração e pulsos do Alchemist e resolução dos bônus em uma partida real. O responsável aprovou a E10 em playtest.

## Enemy System 2.0 · E09

**Batalhar** usa os comuns leves para playtest nas partidas reais, com colisão física e E08.1 ligadas. O Survival do Hero Lab compartilha as ondas da partida e contabiliza cristais localmente. Os cenários de diagnóstico mantêm suas opções. [Hero Lab](HERO_LAB.md) · [Enemy System 2.0](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/enemy-system-2.md)

As duas hordas mantêm uma tentativa de spawn a cada 2,10 s e 1,45 s, respectivamente, fora da câmera. Os 30 spritesheets compartilham o perfil da etapa. A primeira horda usa 2 HP, 40 px/s e intervalo de ataque de 1,0 s, conforme o baseline aprovado dos leves. A segunda usa os valores do recurso de nível 2 existente, 3 HP, 50 px/s e 1,2 s. ATK 1 e alcance de ataque de 32 px valem para ambas. A horda de nível 2 entra aos 20 pontos ponderados e o boss entra aos 50, com o runtime próprio. Baixas de comuns e boss usam a mesma sequência de IDs e o mesmo registro de cristais. [Cristais](CRYSTAL_COLLECTION.md)

| Maestria sinalizada na E09 | ID | Custo | Efeito anterior à E10 |
| --- | --- | ---: | --- |
| Lingering Magic | `hero.mage.lingering_magic` | 18 | Duração da lentidão de Arcane Bolt |
| Reinforced Shield | `hero.guardian.reinforced_shield` | 40 | Empurrão de Shield Bash |
| Advanced Corrosion | `hero.alchemist.advanced_corrosion` | 85 | Vulnerabilidade de Corrosive Flask |

IDs, custos e aquisições foram preservados. O bônus de dano por pulso de **Ancient Roots** e **Concentrated Acid** continua aplicável às áreas da E07. [Migração das maestrias](#enemy-system-20--e10)

A checagem headless passou pela importação, pelo `GODOT_SMOKE_OK` e pelo fluxo Santuário → Batalhar. Verificou as duas cadências, spawn fora da câmera, nível no spawn, boss com ID próprio, vitória, precedência da derrota, reconciliação e crédito único de cristais e Survival isolado. O responsável aprovou a E09 após o playtest.

## Enemy System 2.0 · E08.1

Locomoção BLOCKED opcional quando a colisão mútua está ligada. Três tentativas seguidas contra outros comuns com menos de 15% do deslocamento solicitado suspendem o movimento por cerca de 200 ms, com tentativas escalonadas. Alvo, alcance, ataques e dano continuam ativos. Os cenários E05 e E06 exibem bloqueados e tentativas por segundo de simulação. [Hero Lab](HERO_LAB.md#combate-com-inimigos-comuns) · [Enemy System 2.0](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/enemy-system-2.md)

Importação, `GODOT_SMOKE_OK` e checagem headless passaram. A verificação cobriu A/B, entrada em BLOCKED, dano e pausa durante a espera, renovação da espera, retomada após morte do bloqueador, mudança de direção, troca de alvo e ataque em alcance. O responsável aprovou a configuração com 60 FPS durante quase todo o teste manual.

## Enemy System 2.0 · E08

Colisão mútua convencional opcional nos inimigos leves dos cenários E05 e E06. A máscara alterna nos vivos e nos novos spawns. O círculo compartilhado mantém 7 px. Com colisão ativa, spawn e respawn consultam o espaço físico e pulam pontos ocupados.

A checagem headless confirmou a alternância A/B, bloqueio por comuns, heróis e torre, retomada após uma morte, perseguição, ataques, respawn e cristais. O responsável confirmou o funcionamento das colisões e observou queda de FPS no cerco à torre, motivando a E08.1. [Hero Lab](HERO_LAB.md#combate-com-inimigos-comuns) · [Enemy System 2.0](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/enemy-system-2.md)

## Enemy System 2.0 · E07

Corrosive Flask e Nature’s Grasp usam uma lista de áreas persistentes com ATK capturado no cast e seleção de até oito alvos no impacto e em cada pulso. A poça dura 5 s, os espinhos duram 2 s e ambos pulsam a cada 1 s. O [Hero Lab](HERO_LAB.md#combate-com-inimigos-comuns) mostra áreas ativas no cenário E06.

Importação, `GODOT_SMOKE_OK` e validação headless passaram. A checagem verificou impactos, 5 e 2 pulsos, limite e desempate, entrada e saída, sobreposição, passo longo, morte do alvo e do conjurador, pausa, respawn, expiração, reset e isolamento do save. O responsável aprovou as etapas E01 a E07 após os testes manuais. [Áreas persistentes](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/damage-area-system.md) · [Hero Skills 1.2](https://codex-game-studio.vercel.app/ashen-souls/hero-skills.html)

## Enemy System 2.0 · E06

A [arena do Hero Lab](HERO_LAB.md#combate-com-inimigos-comuns) usa o runtime compartilhado da arena com inimigos leves. O contrato `CombatTarget` liga seleção, básicos, habilidades e projéteis à API de hit da E02. Os alvos aliados usam a vida e a geometria da torre, dos heróis e das invocações reais. O registro da E05 fornece morte, fade, cristais temporários e respawn.

As rotinas legadas de status e áreas continuam disponíveis para o sistema antigo. A E06 integrou Arcane Bolt e Shield Bash com as regras de dano direto 1.2 e o impacto inicial de Nature’s Grasp e Corrosive Flask. O responsável aprovou a E06 após o teste manual. [Enemy System 2.0](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/enemy-system-2.md) · [Hero Skills 1.2](https://codex-game-studio.vercel.app/ashen-souls/hero-skills.html) · [Basic Attacks](https://codex-game-studio.vercel.app/ashen-souls/hero-basic-attacks.html)

A validação headless passou na importação, no `GODOT_SMOKE_OK` e na checagem da E06. A checagem cobriu seleção, reposicionamento, básicos melee e em área, projéteis, torre, suporte, invocação, morte, cristais, pausa, respawn e reinício. O cenário E05 continuou acessível e o save permaneceu intacto. Visual e FPS aguardam playtest.

## Enemy System 2.0 · E05

O golpe fatal retira o inimigo da simulação e inicia o frame Dead e o Ashen Fade de 0,30 s. O drop usa o nível do spawn e o coletor de cristais existente. O [Hero Lab](HERO_LAB.md#e05--inimigos-leves) oferece pulsos em área, respawn, opções de fade e drop, e taxas agregadas. Os cristais do cenário são temporários.

Importação, `GODOT_SMOKE_OK` e checagem headless da E05 passaram. A checagem cobriu morte em ataque, frame Dead, fade em 18 passos, drop único por nível, coleta na porta após 1 s, pausa, pulsos, reposição de 100 inimigos, limpeza e isolamento do save. O responsável aprovou E01–E05 com 60 FPS nos cenários manuais avaliados. [Especificação](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/enemy-system-2.md) · [Cristais](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/crystal-system.html)

## Enemy System 2.0 · E04

Ataque único de 1 HP no início da ação, com alcance pela geometria da E03, cooldown de 1,0 s e pose Attack de 0,15 s. O [Hero Lab](HERO_LAB.md#e05--inimigos-leves) oferece HP inicial, invulnerabilidade e taxa agregada de hits.

Importação, `GODOT_SMOKE_OK` e checagem headless da E04 passaram. A checagem abriu o cenário com 100 inimigos e verificou em um atacante dano único, cooldown na troca de alvo, alcance, prioridade de Attack sobre Hit, pausa, morte e limpeza. O responsável aprovou a E04 com 1.000 inimigos a 60 FPS e relatou quedas pontuais sob sobreposição extrema. [Especificação](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/enemy-system-2.md) · [Animações](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/enemy-animations.md)

## Enemy System 2.0 · E03

Perseguição com torre como objetivo padrão e registro compartilhado de aliados. Busca escalonada a 5 Hz, retenção dentro dos 120 px de detecção e parada a 32 px do contorno. O [Hero Lab](HERO_LAB.md#e05--inimigos-leves) permite criar, mover e remover alvos de diagnóstico e mantém os controles de dano.

Importação, `GODOT_SMOKE_OK` e checagem headless da E03 passaram. A checagem abriu o cenário com 100 inimigos e verificou seleção mais próxima, escalonamento, retenção e troca de alvo, contorno da torre, parada, Hit em repouso, pausa, passo único e limpeza. O responsável aprovou a E03 e confirmou 60 FPS durante a perseguição. [Especificação](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/enemy-system-2.md)

## Enemy System 2.0 · E02

Perfil compartilhado derivado do Skeleton de nível 1. HP 2, ATK 1, MOVE SPD 40 px/s, intervalo 1,0 s, alcance de ataque 32 px e alcance de detecção 120 px. O [Hero Lab](HERO_LAB.md#e05--inimigos-leves) permite aplicar dano diagnóstico à referência ou a todo o grupo. O Hit dura 0,10 s de simulação e o dano fatal remove a entidade.

A validação headless passou na importação, no `GODOT_SMOKE_OK` e na checagem da E02 com 100 inimigos. A checagem cobriu hits consecutivos, duração com pausa e passo único, golpe fatal durante uma notificação de física, dano em grupo e limpeza ao reiniciar. O responsável aprovou a E02 e confirmou 60 FPS no teste manual de hits simultâneos. [Especificação](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/enemy-system-2.md) · [Animações](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/enemy-animations.md)

## Enemy System 2.0 · E01

Fundação dos comuns implementada no [Hero Lab](HERO_LAB.md#e05--inimigos-leves). O runtime usa corpo físico, círculo compartilhado e um Sprite2D com caminhada Original. Os 30 spritesheets na raiz de `assets/runtime/enemies/` atendem à grade de 160 × 160 px. Os três PNGs em subpastas são texturas legadas de quadro único.

A validação headless passou pela importação, inicialização com `GODOT_SMOKE_OK` e abertura da E01 com 100 inimigos. A checagem cobriu as 30 texturas, movimento, orientação, pausa, passo único, remoção e retorno à arena do Lab. O responsável confirmou 1.000 inimigos a 60 FPS no teste manual da E01. [Especificação](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/enemy-system-2.md)

## Horde Simulation & Performance 1.0 · P01

Contador de FPS integrado e experimentos reproduzíveis no Hero Lab. Baseline e auditoria em [Horde Performance P01](HORDE_PERFORMANCE_P01.md). O responsável encerrou o diagnóstico prolongado e autorizou a [P02](HORDE_PERFORMANCE_P02.md).

## Horde Simulation & Performance 1.0 · P03

Experimento de movimento bloqueado no Hero Lab. Comparação rápida e aceite manual em [Horde Performance P03](HORDE_PERFORMANCE_P03.md).

## Filtragem Linear global · 11/12/2026

O filtro aprovado é Linear para mundo e interface. A alternância experimental saiu de Settings, e a antiga preferência de filtro perdeu efeito. Os atlas de heróis e de ícones de maestria preservam os recortes. [Resultados](TEXTURE_FILTERING.md)

## Experimento de assets 2× encerrado · 11/12/2026

O jogo voltou aos recursos 1× na partida e no Hero Lab. A comparação em Full HD e QHD mostrou pixels visíveis equivalentes e cerca de 33 MiB a mais em texturas com 2×. A limpeza manual dos arquivos está pendente. [Resultados](ASSET_SCALE_PROFILES.md)

## Settings · Display · 11/12/2026

O Santuário abre Settings pelo menu Opções. A pausa oferece acesso direto. Display aplica modos e tamanhos via Godot, reverte após 15 segundos sem confirmação e persiste apenas a configuração confirmada. O teste gráfico deve rodar em janela independente, pois o painel Game do editor controla o tamanho quando o jogo está incorporado.

A automação gráfica confirmou os três modos em um monitor de 1920 × 1080, alternou entre 1280 × 720 e 1600 × 900 em janela, reverteu com o jogo pausado e recuperou os padrões após testar preferências corruptas e incompatíveis. A matriz gráfica verificou 14 tamanhos de cliente, HUD, seleção, reposicionamento, spawn, ausência de bordas pretas e Hero Lab. O B04 reproduziu derrota na seed 704 e vitórias nas seeds 21 e 88.

Na amostra gráfica de 120 frames a 1280 × 720 na Radeon RX 580, a run teve média de 43,04 ms e P95 de 57,03 ms com 197 a 200 inimigos. O Hero Lab teve média de 53,49 ms e P95 de 62,29 ms com 200 inimigos. A amostra ficou acima do orçamento de 16,67 ms por frame da meta de 60 FPS. Reprodução com `godot --path . --script res://tests/display_settings.gd -- --measure-load` a partir de um perfil de teste sem preferências de vídeo.

Próxima tarefa de validação: mover a janela entre dois monitores físicos de resoluções e escalas diferentes e repetir Apply, Revert e maximização, incluindo um monitor ultrawide. [Especificação de Display & Rendering](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/display-rendering.md)

## Resolução da arena e do Hero Lab · 11/12/2026

A arena mantém o enquadramento de 1280 × 720 em 16:9, com expansão por aspecto, janela inicial de 1920 × 1080 e movimento subpixel. A matriz gráfica passou nas sete resoluções requeridas, incluindo HUD, arraste, seleção no Lab, Survival, maximização e fullscreen. Os novos spawns de horda nascem fora da câmera e a aproximação em ultrawide mantém a velocidade nominal. A próxima conferência é observar a aproximação lateral e a HUD em um monitor físico ultrawide. [Auditoria, decisões e medições](ADAPTIVE_VIEWPORT.md)

## Enemy Movement Animation System 1.0 · 11/12/2026

Caminhada procedural compartilhada por Goblin, Skeleton e Zombie na arena e no Hero Lab. A validação inclui o ciclo gráfico B04, inspeção em três resoluções e comparação com 100, 300 e 500 inimigos. [Parâmetros, resultados e reprodução](ENEMY_ANIMATIONS.md)

## Hero Animation System 1.1 · 10/12/2026

Animações para as 14 classes, Hit e proteção no mesmo combate da run e do Lab. Quadros de atlas substituem os retratos legados. A suíte de 19 etapas, a comparação de 0% e 25% no Lab e o playtest gráfico B04 passaram. [Parâmetros, carga e resultados](HERO_ANIMATIONS.md)

Próxima tarefa após o aceite. Medir o impacto de Hit nos marcos de progressão com outras formações.

## Crystal Drop System 1.1 · 10/12/2026

Um sorteio por baixa escolhe a única cor usando a tabela oficial 1.1 e o nível registrado no spawn. Cem baixas distribuídas pelos dez níveis renderam cem cristais e 151 pontos, mesmo com notificações de morte repetidas. A coleta e o brilho na porta foram conferidos em três resoluções. O playtest gráfico B04 terminou com uma derrota e duas vitórias. [Tabela e evidências](CRYSTAL_COLLECTION.md)

Próxima tarefa após aceite. Medir o tempo até os marcos de 20 e 50 pontos e o ganho de maestria em outras formações com a regra 1.1.

## Recuperação de movimento em combate · 10/12/2026

As 14 classes compartilham o bloqueio de locomoção e a recuperação configurável de 0,50 s. O Hero Lab mostra o estado de recuperação. O drop manual, as recargas e o avanço das barras seguem seus relógios existentes.

`tools/validate.py --test-input` passou nas 18 etapas. A matriz incluiu básicos e especiais nas 42 variantes. O teste de movimento verificou posição e orientação, Twin Strike, ações consecutivas, perda de alvo, drop durante a recuperação, pausa e velocidades de 0,25× e 4×. O playtest gráfico executou as 14 demonstrações no Lab e o ciclo B04. A seed 704 terminou em derrota com 32 cristais. As seeds 21 e 88 venceram com 50 e 47 cristais coletados.

## Death Effects 1.0 · 10/12/2026

Dissolução de heróis e fade de inimigos comuns integrados à arena. A suíte de 17 etapas passou, incluindo limpeza na troca de cena e 100, 300 e 500 baixas simultâneas. A sessão gráfica reproduziu a derrota na seed 704 e as vitórias nas seeds 21 e 88 com os mesmos totais de cristais da revisão anterior. [Parâmetros, amostra de carga e pendências](DEATH_EFFECTS.md)

## Crystal Drop & Collection System 1.0 · 10/12/2026

Implementados drop por nível no spawn, voo automático até a porta, crédito ponderado e absorção das pendências em vitória ou derrota. A suíte de 16 etapas passou com `GODOT_SMOKE_OK`. A amostra estatística cobriu um milhão de sorteios e o teste de carga creditou 1.000 cristais de 500 baixas simultâneas. A inspeção gráfica confirmou o trajeto em 1280 × 720, 1024 × 768 e 1600 × 675. O playtest gráfico B04 reproduziu a derrota na seed 704 e as vitórias nas seeds 21 e 88.

[Parâmetros e testes da revisão vigente](CRYSTAL_COLLECTION.md)

## Avisos de GDScript · 10/12/2026

Inicialização explícita do alvo candidato em `hero.gd`, nomes distintos para os erros de cópia e gravação em `progress_save.gd` e seleção tipada do layout da oferta em `b01_offer.gd`. O playtest gráfico B04 e a prévia B01 passaram. O log do B04 ficou livre dos três avisos relatados.

## Guardian e correção do Cleric · 10/12/2026

Guardian substitui o nome e o ID da classe Tier 2 nos catálogos, pacotes, sprite de runtime e Hero Lab. A abertura de saves antigos preserva cada reserva e grava o ID canônico na próxima gravação. O preset do Cleric agora começa com o próprio Cleric ferido para demonstrar Divine Blessing. [Relatório](guardian-cleric-qa/RESULTADOS.md)

## Hero Skills 1.1 e Basic Attacks 1.0 · 10/12/2026

HS11-01–HS11-12. As 14 classes usam básico e especial independentes, com barras de combate, controles de CDR por classe e métricas separadas no Lab. A avaliação local usa F5 no Godot. [Catálogo](HERO_SKILLS.md) · [Validação](hero-combat-qa/RESULTADOS.md)

Próxima tarefa após aceite. Comparar a progressão das runs e a contribuição dos básicos e skills nas composições da revisão 1.1.

## Hero Skills 1.0 e Hero Lab 1.0 · 10/12/2026

HS01–HS10 integradas à cena principal. As 14 habilidades estão no catálogo de dados e usam o mesmo combate na run e no laboratório. O Lab disponibiliza Skill Test, Combat Sandbox, Survival Test, controles de simulação, overlays e exportação JSON. A entrada fica disponível em builds de desenvolvimento.

Validação das 42 combinações de classe e raridade, regressão do fluxo da loja, capturas das 14 habilidades, cobertura do viewport adaptativo e amostras de carga de 10, 25, 50 e 100 inimigos. [Parâmetros](HERO_SKILLS.md) · [Guia de uso](HERO_LAB.md) · [Relatório e evidências](hero-lab-qa/RESULTADOS.md)

Correção de alvo removido no Hero Lab. A IA verifica se o inimigo ainda existe antes de avaliar seu alcance. A regressão cobre morte em combate, remoção em grupo, retorno à patrulha e aquisição de outro alvo pelo Necromancer e pelo esqueleto.

Próxima tarefa após o aceite. Realizar playtest humano de leitura e comparar sinergias, sobrevivência e contribuição por tier usando os relatórios de Survival.

## HUD de combate · 10/12/2026

O painel da run tem 228 × 76 px lógicos e usa as molduras e a fonte do Arsenal de Ferro. Exibe nível, cristais coletados, cristais que faltam e progresso entre os marcos de 20 e 50. No nível 3, indica nível máximo com a barra cheia.

A barra de vida acompanha a torre acima do sprite. O preenchimento fica verde acima de dois terços da vida, amarelo até dois terços e vermelho a partir de um terço para baixo. A barra usa a vida atual e a máxima do componente existente.

`python tools/validate.py --test-input` passou nas 15 etapas. O playtest gráfico completou a derrota da seed 704 e as vitórias das seeds 26 e 88 com entrada injetada. As capturas em 1280 × 720, 1024 × 768, 1600 × 900 e 1920 × 810 confirmaram o enquadramento, as três cores, o preenchimento proporcional e o nível máximo. Uma alteração temporária da vida no teste confirmou a atualização do preenchimento ao recuperar HP.

Próxima conferência de interface no playtest manual. Avaliar a leitura de relance durante o reposicionamento com mouse.

## IA dos heróis · 10/12/2026

Heróis detectam inimigos a partir da posição atual, encadeiam combates e patrulham em trechos curtos entre alvos. O drop válido prevalece sobre a perseguição e reinicia a seleção no novo local. O limite de afastamento é compartilhado e configurado a partir da torre.

`python tools/validate.py --test-input` passou nas 15 etapas, incluindo smoke, viewport adaptativo, IA inimiga, alcance e cadência de heróis corpo a corpo e à distância e reposicionamento. Um caso com 512 inimigos fora de alcance verificou a patrulha e a aquisição imediata do 513º inimigo ao aparecer próximo.

Playtest gráfico em 1280 × 720 com entrada injetada. A seed 704 terminou em derrota com 22 cristais. A seed 26 venceu com Mage e Barbarian, 56 cristais e 27 HP na torre. A seed 88 venceu com cinco heróis, 55 cristais e 34 HP na torre.

Próxima tarefa de balanceamento após aceite. Avaliar o raio de detecção e a cadência da patrulha em outras formações, com reposicionamentos manuais em regiões afastadas.

## IA dos inimigos · 10/12/2026

Detecção por tipo, foco no herói mais próximo, perseguição com desvio da torre, ataques por alcance e cooldown e retorno à torre após perder o alvo. O F3 exibe os raios e alvos. `tools/validate.py --test-input` passou nas 15 etapas, incluindo o smoke da cena principal, a matriz de viewport e os casos de aquisição, foco, perseguição, morte e reavaliação. A inspeção gráfica em 1280 × 720 confirmou a linha para o herói em foco além do círculo.

O playtest gráfico da sessão principal registrou derrota na seed 704 com 28 cristais, vitória com dois heróis na seed 26 com 57 cristais e vitória com cinco heróis na seed 88 com 55 cristais. A primeira etapa do teste de progressão passou a usar a seed 704, pois a seed histórica 4039292340 rendeu 17 cristais com a nova IA.

Pendente para o próximo playtest de balanceamento, avaliar os raios provisórios com outras formações e reposicionamentos.

## Viewport adaptativo 1.0

Implementação e regressão automatizada executadas em Godot 4.7.2. A matriz de onze tamanhos compara 48 inimigos por execução e verifica as bordas do quadro com o renderizador Compatibility. O smoke da cena principal e as 14 etapas de `tools/validate.py --test-input` passaram. O registro inclui a evidência da execução incorporada e as diferenças em relação ao legado. [Matriz e aceite](ADAPTIVE_VIEWPORT.md)

## Ajustes finais · revisão 4

| Entrega | Estado | Evidência e dependências |
| --- | --- | --- |
| A01 · Economia e pools | Aceita | Reposição no resultado, matriz de 126 verificações, sorteio provisório restrito e save legado preservado |
| A02 · Mastery Tree | Concluída | 33 nós, zoom na rodinha, arraste do fundo, detalhes no hover e compra direta |
| A03 · Integração e encerramento | Concluída | Regressão e playtest no Godot com derrota inicial e vitórias com progressão. Entrega no editor |

A01 preserva 5/5 inicial, preços 3/5/7 e renovação de estoque ao voltar do resultado. Moedas são repostas imediatamente no resultado, uma vez por run. `tools/validate.py --test-input` passou nas 13 etapas. A amostra de 20 mil sorteios por tipo incluiu as 16/27/29 variantes autorizadas. Na janela, a seed 4039292340 perdeu em 75,82 s com 27 cristais. A seed 26 venceu em 113,63 s com Mage e Barbarian, 57 cristais e 30 HP na torre.

## Protótipo 0.2 · estado em 09/12/2026

O [plano operacional v0.2](https://codex-game-studio.vercel.app/ashen-souls/development-plan-v0.2.md) define entregas e checkpoints. A [especificação v0.2](https://codex-game-studio.vercel.app/ashen-souls/prototype-v0.2.html) rege V02-01 a V02-12. Arsenal de Ferro e as decisões D01–D06 foram aprovados para o protótipo.

| Entrega | Estado | Trabalho e dependência |
| --- | --- | --- |
| B01-A · Auditoria | Concluída | Git em `main` sem commits ou remoto. Sessão real encadeia menu, abertura gratuita, arena e resultados. Saldo em memória. Viewport 1280 × 720 e export Windows x64 configurado. Inventário de 14 heróis verificado. Suíte base passou |
| B01-B · Assets | Concluída | Quatro kits Kenney e duas fontes selecionados, licenças conferidas e 22 derivados PNG aprovados pelo validador do Studio. [Inventário de terceiros](THIRD_PARTY_ASSETS.md) |
| B01-C · Design System | Concluída | Temas, painéis 9-slice, estados de botão, tooltip, indicadores e cursores. [Componentes e escala](UI_DESIGN.md) |
| B01-D · Comparação | Direção aceita | Cena isolada e capturas. Usuário escolheu Arsenal de Ferro. Cobertura preliminar de V02-01 na prévia |
| B01-E · Consolidação e aplicação | Concluída | Tema Ferro reutilizado no menu de entrada e na loja jogável. Validação gráfica de menu até arena |
| B02-A · Loja e economia | Concluída | Compra, reserva, preparação, crédito de maestria e reposição conforme D01–D02 |
| B02-B · Heróis e pacotes | Concluída | Catálogo de 14 classes, [perfis](HERO_PROFILES.md) e pesos provisórios ativos no F5 conforme D03–D04 |
| B03 · Mastery Tree e progressão | Concluída | Dez nós, nove compras elegíveis, Rare/Epic desbloqueáveis, efeitos de próxima run e save local versionado. D05–D06 implementados |
| B04 · Integração no Godot | Concluída na A03 | Tema integrado, regressão e ciclo reproduzível verificados no Godot |

### Evidência da primeira entrega

- `python tools/validate.py --test-input`, com o Python do Studio, passou em importação, inicialização, geometria, combate, heróis, reposicionamento, progressão, sessão/pacotes e movimentação.
- `--headless --script res://tests/b01_preview.gd` passou com `GODOT_B01_PREVIEW_OK`. A suíte verifica quatro ofertas, layout no viewport, preços e bloqueios ilustrativos, estados de botão, hover, clique, foco, valores estáveis, preparação e retorno entre temas.
- Inspeção nativa mostrou seta em área passiva, mão, hover e tooltip sobre Common, feedback de seleção sem débito, troca de tema e tela cheia em 1920 × 1080. A escala inteira mantém margens em 1×. O teste gráfico redimensionou a janela para 1500 × 850 e confirmou os controles das duas alternativas dentro do viewport lógico. O mouse físico fica para o aceite do usuário. A mão fechada é recurso para arraste futuro.

### Evidência de B01-E

- `python tools/validate.py --test-input` passou nas nove verificações. O teste de sessão cobre foco e visibilidade do novo menu, retorno com cristais creditados e fluxos de vitória e derrota controlados. A prévia isolada também passou com `GODOT_B01_PREVIEW_OK`.
- Em 1280 × 720, a inspeção da renderização confirmou o layout, o título, o saldo e a composição com os sprites existentes. O playtest gráfico com entrada injetada verificou hover, clique, retorno da preparação com foco restaurado, abertura dos três pacotes e entrada na arena.
- Próxima entrega disponível após aceite e autorização: B02-A, com decisões D01 e D02 antes de consolidar a política de economia.

### Evidência de B02-A

| Critério | Validação nesta entrega |
| --- | --- |
| V02-01 | Loja Ferro inspecionada em 1280 × 720 e redimensionada para 1500 × 850. Automação gráfica verificou hover, foco e navegação. A revisão final de escala e mouse físico fica para B04 |
| V02-02 e V02-03 | Suíte verifica saldo inicial 5, duas ofertas Common, preços 3/5/7, bloqueios Rare/Epic, débito 5 → 2, recusa de segunda compra, de compra duplicada e de índices inválidos. Mastery Tree conserva saldo e reserva |
| V02-04 | Uma compra abre um pacote uma vez. Retorno da preparação preserva seed, herói revelado e reserva. Antes do combate, a arena permanece inativa. A confirmação consome a reserva |
| V02-07 | Vitória e derrota controladas verificam o crédito e sua idempotência. O gasto de maestria fica para B03 |
| V02-09 | Retorno após vitória ou derrota repõe moedas e ofertas segundo D01. Navegação e resultado ainda aberto preservam o saldo |

`python tools/validate.py --test-input` passou nas nove verificações, incluindo o smoke da cena inicial passando pela compra. A prévia B01 também passou. No playtest gráfico com mouse injetado e avanço acelerado da simulação, a seed **2075664299** perdeu aos **78,97 s** com um herói provisório e **29** cristais de maestria. Voltar à loja renovou moedas e ofertas. As capturas registram o saldo inicial e o estado após a compra.

O próximo checkpoint é o aceite de B02-A e a autorização de B02-B. D03 e D04 ainda definem pools, raridade individual, conversões e perfis das 11 classes novas. O B02-A usa o acervo de UI já licenciado e o baú provisório para o Common fechado na preparação.

### Evidência de B02-B

- V02-05. A suíte instanciou 14 classes com HP, ATK, movimento, intervalo, alcance, sprites e anchors verificados. O teste de fluxo com Firemage conferiu espelhamento, orientação em repouso e trajetória vertical, e morte imediata com evento único.
- V02-06. Seed reproduzível, resultado dentro do catálogo, duplicatas independentes e zero peso respeitado. As 20 mil amostras por pacote produziram T1/T2/T3 de **17.109/2.703/188** em Common, **6.117/11.937/1.946** em Rare e **2.035/8.022/9.943** em Epic.
- V02-04 e V02-11. O teste da cena principal executou compra Common, reserva, abertura e retorno à preparação, combate e retorno à loja. A seed 158 revelou Firemage Tier 2. O teste confirmou 7 HP e um ataque mágico de dano 4 contra alvo a 146 px. A derrota foi induzida para verificar o retorno. As dez verificações de `python tools/validate.py --test-input` passaram, incluindo `GODOT_SMOKE_OK`, vitória e derrota controladas, cenário de reposicionamento e progressão de hordas.
- No playtest gráfico da sessão principal com cliques automatizados e simulação acelerada, uma run Common com a seed **4039292340** terminou em derrota aos **75,85 s simulados** e creditou **27** cristais de maestria. O retorno repôs moedas e ofertas.
- Próximo checkpoint: autorização de B03 e decisões D05–D06 sobre melhorias e persistência. O usuário aprovou para o protótipo a sobreposição de atributos de Firemage, Cleric e Bard.

### Evidência de B03

- V02-07 · Um cenário com 19 cristais brutos manteve a horda no nível 1 e concedeu 20 de maestria com Maestria I. A recompensa não duplicou.
- V02-08 e V02-09 · O teste verificou custo, pré-requisitos, saldo insuficiente, compra duplicada, nó Sorte indisponível e preservação das ofertas compradas. A capacidade subiu de 5 a 7 com preenchimento imediato das duas novas moedas. O ciclo liberou e abriu Rare e Epic, aumentou a vida da torre para 35 e a do Knight para 6 e aplicou recarga de 4,5 s.
- V02-10 · Carregamento verificou melhorias, saldos e reservas inclusive após fechar antes do combate, durante o combate ou no resultado. O teste preservou um arquivo incompatível e carregou um backup válido. Em dois processos separados, a seed **4039292340** rendeu 27 cristais após derrota aos **75,82 s simulados**. A compra da Oferta adicional deixou 22 cristais e cinco ofertas visíveis na loja, confirmados ao reabrir.
- `python tools/validate.py --test-input` passou nas onze verificações. A árvore foi renderizada em 1280 × 720 e a aquisição foi exercitada com clique injetado. O mouse físico e a revisão visual global ficam para B04.

### Validação B04 no Godot

| Critério | Evidência |
| --- | --- |
| V02-01 | Preparação, HUD e resultados compartilham Arsenal de Ferro com loja e árvore. Teste gráfico em 1280 × 720, janela 1500 × 850, F11 em tela cheia e retorno à janela. Clique injetado e foco seguem compra, abertura e início de combate. Mouse físico fica para o teste do usuário |
| V02-02–04 | Loja inicial, débito, bloqueios, navegação sem renovar e abertura única verificados nas suítes de sessão e do ciclo completo |
| V02-05–06 | As 14 classes, atributos, sprites, pesos e seed passam em catálogo, combate e testes de pools |
| V02-07–10 | Crédito idempotente, nó sem efeito indisponível, upgrades, reposição e save versionado passam. Ciclo completo financia os desbloqueios com os cristais das duas runs |
| V02-11 | Combatentes, alvo, projéteis, arraste, cooldown, níveis aos 20/50, boss único e resets passam em regressão |
| V02-12 | Derrota e vitória reproduzíveis sem forçar dano ou resultado. Validação executada no Godot. Exportação fora desta etapa por decisão do usuário |

A suíte `python tools/validate.py --test-input` passou nas 12 verificações. A [automação do B04](../tests/b04_playtest.gd) executa a cadeia na cena principal com um perfil em memória, sem abrir o save do jogador. Para reproduzir, passe `--fixed-fps 60 --script res://tests/b04_playtest.gd` ao executável Godot do Studio a partir da raiz do projeto.

| Run | Seed | Formação e condições | Resultado |
| --- | --- | --- | --- |
| Primeira | `4039292340` | Assassin T1, um Common, torre com 30 HP | Derrota aos 75,82 s simulados, nível 2, 27 cristais |
| Segunda | `40` | Mage T1 e Bard T2, dois Common após Reserva I e II e Fortificação I | Vitória aos 123,47 s simulados, nível 3, 57 cristais, torre com 28 HP |

As runs foram automáticas. O primeiro resultado financiou as três melhorias da segunda. Após a vitória, o teste comprou Oferta adicional, Rare e Epic e reservou um Epic. Em uma amostra exploratória de 14 seeds com um Common e sem reposicionamento, todas as runs terminaram no nível 2 em **67,45–83,10 s**, com **23–35 cristais**. O primeiro inimigo entrou na câmera entre **3,12 e 5,47 s** e a primeira baixa veio entre **10,12 e 17,30 s**. A amostra orienta a revisão da primeira run e não sustenta um ajuste unilateral de dificuldade.

Próximo checkpoint: playtest físico no editor e feedback sobre economia, tempo até a primeira baixa e efeito do reposicionamento. D07 permanece aberto à avaliação. A entrega fica no projeto Godot.

**Controle de playtest.** A HUD do combate no Godot oferece 1×, 2× e 3×. A frequência física acompanha a aceleração para preservar a duração lógica de cada tick. Ao encerrar ou sair da arena, o motor recupera os valores anteriores. `tests/run_speed.gd` valida o avanço do relógio, a prioridade do botão sobre o arraste e a restauração das configurações. Se usar também o seletor de velocidade do editor, os multiplicadores se combinam. [Documentação do Game bar do Godot](https://docs.godotengine.org/en/4.7/tutorials/editor/game_embedding.html)

## Histórico do protótipo 0.1

O [plano histórico](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/development-plan.md) segue como referência da v0.1. Os critérios P01–P11 vêm da [especificação da v0.1](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/prototype.html).

| Etapa | Dependência | Entrega e aceite | Status |
| --- | --- | --- | --- |
| 01 · Fundação | Studio operacional | Gerar projeto independente, conferir vínculo e configurações, preparar assets e documentação, rodar validação inicial e fazer inspeção visual da demonstração | Concluída em 07/12/2026 |
| 02 · Sprites estáticos | 01 e originais do usuário | Inventariar o catálogo, preparar derivados, conferir dimensões, transparência, orientação e escala. Knight, Mage, Archer, inimigos e torre visíveis ou lacunas registradas. Proporção aprovada visualmente e smoke passando | Concluída em 07/12/2026 |
| 03 · Arena e torre | 02 | Câmera fixa, arena sem obstáculos, torre central e zonas de spawn válidas. Inspeção visual e smoke. Base para P03 | Concluída em 07/12/2026 |
| 04 · Inimigos e torre em combate | 03 | Spawn fora da câmera, avanço contra a torre, targeting, ataque, projétil, dano e remoção imediata sem duplicidade. P04 e partes de P03, P05 e P09 | Concluída em 07/12/2026 |
| 05 · Heróis | 04 | Três classes e raridades por dados, com perseguição, ataque, retorno ao anchor e morte. P02, P03 e P05 | Concluída em 07/12/2026 |
| 06 · Reposicionamento e orientação | 05 | Drag instantâneo, anchor atualizado, cooldown global e feedback. P06 e regressão de P05 | Concluída em 07/12/2026 com entrada sintética. Mouse físico pendente |
| 07 · Cristais, hordas e boss | 06 | Recompensa única, transições aos 20/50, boss único, fim dos spawns regulares, estados terminais e empate. P07–P09 | Concluída em 07/12/2026 |
| 08 · Pacotes e fluxo de run | 07 | Menu, sorteios reproduzíveis, preparação, combate, resultados e saldo da sessão, com reinício limpo. P01, P02, P10 e regressão P07–P09 | Concluída em 07/12/2026 |
| 09 · HUD e balanceamento | 08 | HUD e feedback legíveis, ajustes documentados após playtests com seeds. Conferir P06/P10, duração, mortes, agência e gargalos | Concluída em 07/12/2026 |
| 10 · Aceite e build | 09 | P01–P11 aprovados, playtest com vitória e derrota reproduzíveis, exportação Windows x64, smoke da build e relatório | Pendente |

## Validação da fundação

- `validate.py --test-input` passou com código 0 na importação, na cena principal e no teste de movimentação. O validador exigiu `GODOT_SMOKE_OK` e `GODOT_MOVEMENT_OK`.
- A demonstração abriu em janela gráfica e exibiu o sprite central com pixels nítidos. A checagem completa de redimensionamento e teclado físico segue no [README](../README.md).
- P01–P11 aguardam implementação. O preset Windows x64 está presente e o executável será validado na etapa 10.

## Validação da Etapa 02

- O pipeline do Studio validou os doze originais e os doze derivados. A [relação de sprites](SPRITES.md) registra dimensões, silhuetas, orientação e lacunas.
- `tools/validate.py --test-input` passou na importação, no smoke da prévia (`GODOT_SMOKE_OK`) e nos testes de orientação e movimentação (`GODOT_MOVEMENT_OK`).
- A inspeção gráfica cobriu a escala 2× na janela de 1280 × 720 e a escala 1× com margens na janela de 1000 × 650. O playtest confirmou os dois botões de orientação. Os atalhos foram verificados por entrada sintética.

## Validação da Etapa 03

- `tools/validate.py --test-input` passou na importação, no smoke da arena, na geometria dos spawns e nos testes de entrada das cenas anteriores.
- A checagem de geometria verificou a câmera fixa de 640 × 360, a torre central com a textura dentro da tela, cinco pontos de heróis sem sobreposição, quatro zonas externas com a margem exigida e a rejeição de sprites maiores que o mundo. O teste de F2 usou entrada sintética.
- Na janela de 1280 × 720, a torre apareceu inteira e o mapa mostrou as quatro zonas externas e os cinco pontos de heróis. Na janela de 1000 × 650, a arena abriu com margens e escala inteira de 1×.
- P03 tem sua base espacial validada. O spawn e a aproximação de inimigos entram na Etapa 04. A colocação dos heróis em jogo entra na Etapa 05.

## Validação da Etapa 04

- `tools/validate.py --test-input` passou na importação, no smoke, na geometria da arena, no combate e nos testes de entrada anteriores.
- P04 validado. O teste cobriu o alcance de 160 px, a escolha por distância com desempate por ID, o intervalo de 2 s e a ausência de disparos sem alvo. A flecha só aplica dano no impacto, uma única vez, e desaparece se o alvo morrer durante o voo.
- P03, P05 e P09 têm cobertura parcial. O teste confirmou spawn fora da câmera, avanço e espelhamento, ataques inimigos a cada 1,5 s, remoção imediata na morte e interrupção de spawns, movimento e flechas na derrota. A colocação e a IA dos heróis entram na Etapa 05. O empate entre torre e boss entra na Etapa 07.
- A simulação com a seed 704 terminou em derrota após **22,48 s** de física no teste headless. O playtest gráfico acelerado renderizou inimigos em avanço, flecha em voo, dano à torre e a tela de derrota. A duração é uma referência da configuração provisória sem heróis.

## Validação da Etapa 05

- `tools/validate.py --test-input` passou na importação, na cena inicial, na geometria, no combate da torre, nos heróis e nos testes de entrada das cenas de demonstração.
- P02, P03 e P05 validados. A suíte forçou as nove combinações de classe e raridade, verificou o spawn em anchors distintos, a seleção de alvos no raio, a perseguição, o retorno em torno da torre, o ataque corpo a corpo e à distância, os cooldowns e a morte sem duplicidade. O teste também confirmou a prioridade de um herói ao alcance do inimigo, o cancelamento do projétil da unidade morta e a retomada do avanço inimigo.
- No playtest gráfico com a seed 704, a formação apareceu inteira. Foram registrados a perseguição e o ataque do Knight, projéteis de Mage e Archer e o retorno ao anchor. Cinco inimigos morreram em 13,45 s simulados. A morte de herói foi exercitada no teste headless.

## Validação da Etapa 06

- `tools/validate.py --test-input` confirmou transferência instantânea, atualização do anchor, bloqueio global aos 4,99 s e desbloqueio aos 5 s. Validou também rejeição fora da câmera, sobre a torre e sobre aliados ou inimigos, cancelamento na morte e continuidade do dano durante o drag.
- O playtest gráfico exibiu a prévia válida e bloqueada e atualizou o anchor do Knight para (145, 220) ao soltar. A entrada foi injetada no Godot. A janela ficou encoberta por outro aplicativo em tela cheia durante a tentativa de verificação pelo mouse físico.

## Validação da Etapa 07

- `tools/validate.py --test-input` confirmou um cristal por morte, níveis 1/2/3 em 19/20/49/50, atributos do nível 2 apenas para novos inimigos, chefe único fora da câmera e fim dos spawns regulares. A suíte também confirmou o cristal do chefe antes da vitória, congelamento no resultado e derrota se a torre morrer no mesmo tick.
- No playtest gráfico acelerado com a seed 704, um reposicionamento inicial do Knight para (145, 220) foi seguido por uma vitória obtida pelo combate automático em **92,53 s simulados**, com **56 cristais**. Um cenário gráfico controlado mostrou a aparência provisória do chefe e o resultado de vitória.

## Validação da Etapa 08

- `tools/validate.py --test-input` passou. A suíte conferiu três pacotes por run, reprodução por seed em diferentes ordens de abertura, ausência de spawn durante a preparação, atribuição do time revelado, estatísticas, crédito único em vitória e derrota, cancelamento e reinício limpo. Os testes das etapas anteriores continuaram passando.
- A inspeção gráfica comparou 1,0× e 0,8×. A câmera de 0,8× mostra 800 × 450 px de mundo no mesmo viewport. O arraste continuou alinhado ao cursor e a geometria verificou quatro zonas com margem externa para o sprite inteiro.
- No playtest gráfico com a seed 704, um reposicionamento para (145, 220) foi seguido por derrota em 61,18 s simulados no nível 2, com 29 cristais mantidos ao voltar ao menu. A seed 88 venceu em 99,07 s simulados, com 56 cristais e 10 HP na torre, sem reposicionamentos. O mesmo resultado ocorreu em headless e na janela de 1280 × 720.

## Revisão antes da Etapa 09

- A câmera voltou ao zoom de 1× e o viewport passou a 960 × 540. A comparação pixel a pixel no Godot confirmou 17.470/17.470 pixels opacos da torre e 1.226/1.226 do herói após o arraste. A torre continuou idêntica ao original com a janela redimensionada para 1280 × 720.
- A interface começa com **Iniciar jogo** e gera a seed internamente. O playtest abriu os três pacotes, iniciou o combate e verificou o arraste no novo enquadramento. `tools/validate.py --test-input` passou, incluindo spawn fora da câmera e repetição por seed nos testes.

## Validação da Etapa 09

O HUD mostra HP da torre, nível, cristais, próxima meta e HP do chefe. A lista do time mostra classe, raridade, HP e baixas. O feedback de arraste identifica o herói e sinaliza destino bloqueado, disponibilidade e tempo de recarga.

As simulações usaram a arena nativa de 1280 × 720, três seeds e duas estratégias por seed. A intervenção testada foi mover o primeiro herói para (145, 220) aos 2 s. A cadência passou de 1,8/1,2 s para 2,1/1,45 s nos níveis 1/2.

| Seed | Reposicionamento | Antes | Depois | Cristais / baixas depois |
| --- | --- | --- | --- | --- |
| 88 | Nenhum | Vitória, 103,60 s | Vitória, 120,17 s | 58 / 2 |
| 88 | Um | Derrota, 105,52 s | Vitória, 114,93 s | 57 / 1 |
| 704 | Nenhum | Derrota, 74,87 s | Derrota, 89,20 s | 39 / 1 |
| 704 | Um | Derrota, 71,42 s | Derrota, 79,18 s | 33 / 1 |
| 141 | Nenhum | Derrota, 75,57 s | Derrota, 84,02 s | 36 / 2 |
| 141 | Um | Derrota, 74,78 s | Derrota, 84,87 s | 37 / 2 |

Com o ajuste, o centro do primeiro inimigo entrou na câmera entre 3,67 e 5,47 s. A primeira baixa inimiga ocorreu entre 11,50 e 16,20 s. A chegada ao alcance dos heróis ainda é o principal intervalo de espera inicial. O reposicionamento ajudou um cenário e reduziu o rendimento em outro. Os resultados descrevem as seis estratégias testadas.

`tools/validate.py --test-input` passou, incluindo reposicionamento, resultados e crédito de saldo. O playtest gráfico acelerado, com eventos de mouse injetados no Godot, mostrou a recarga, a vida da torre, as baixas e o nível 3. A seed 88 com um reposicionamento terminou em vitória aos 115,20 s simulados nessa execução.

## Cenários de aceite

| ID | Verificação |
| --- | --- |
| P01 | Abrir todos os pacotes da run. Cada um entrega um herói válido. Durante a preparação, nenhum inimigo surge. |
| P02 | Forçar Common, Rare e Epic e verificar HP/ATK 4/1, 6/2 e 8/3. Cobrir as três classes. |
| P03 | Heróis aparecem sem sobreposição perto da torre. Inimigos aparecem fora da câmera e avançam para ela. |
| P04 | Torre ataca o inimigo vivo mais próximo dentro do raio e respeita o intervalo. Na ausência de alvo, não dispara. |
| P05 | Heróis perseguem, atacam, retornam ao anchor e morrem corretamente. Inimigos atacam e causam dano. |
| P06 | Drop válido move imediatamente e redefine anchor. Qualquer novo reposicionamento antes de 5 s é bloqueado. Drop inválido preserva o cooldown. |
| P07 | Cada inimigo morto rende um cristal uma vez. Conferir L1 aos 19, L2 aos 20 e 49, e L3 aos 50. |
| P08 | Surge um único boss, cessam os spawns regulares e o nível máximo é 3. Morte do boss com torre viva dá vitória. |
| P09 | Torre com HP zero dá derrota e trava novos eventos. Derrota prevalece se boss e torre morrerem no mesmo tick. |
| P10 | Resultados corretos, saldo creditado uma vez mesmo na derrota e reinício sem estado residual. |
| P11 | Executar vitória e derrota com seed controlada no Windows. Registrar duração, gargalos e ajustes. |


### Evidência A02

- 33 nós em um mapa de 1560 × 1030. A revisão de navegação removeu o painel lateral e as barras de rolagem. O teste verifica arraste nos dois eixos sem compra, zoom ancorado no cursor, custo e estado no tooltip e compra com um clique quando há saldo. A inspeção gráfica confirmou a área do mapa e o tooltip sobre o nó.
- A cadeia chega a 20 moedas e 4/4/2 ofertas sem repor uma oferta comprada. Bônus de sorte testados nos três pacotes, inclusive distribuição aproximada, limite e matriz.
- Efeitos da torre, cinco modificadores globais, cooldown 3,8 s, raridades, crédito bruto de maestria e recarga do progresso validados. As 13 etapas de `tools/validate.py --test-input` passaram. Visual conferido na janela do Godot.
- Save ativo v1 e backup automático removidos por autorização na A02. Novos perfis usam o schema v2.

### Fechamento A03

A preparação exibe HP e ATK efetivos da próxima run, com os mesmos cálculos usados ao montar os heróis. O ciclo gráfico abriu pacotes, mostrou os cartões, executou as partidas e validou janela redimensionada e F11. A automação injetou cliques e avançou a simulação em passos de 1/60 s.

| Cenário | Seed | Resultado | Cristais | HP da torre |
| --- | --- | --- | --- | --- |
| Um Common, perfil inicial | 4039292340 | Derrota em 75,82 s | 27 | 0 |
| Dois Common após Reserva I e Fortificação, pagos com a primeira run | 26 | Vitória em 111,53 s | 57 | 30 |
| Quatro Common e um Rare, 33 nós adquiridos em perfil de teste | 88 | Vitória em 106,43 s | 55 | 34 |

O teste também confirmou a reserva de Epic após a segunda run, cinco cartões visíveis e cinco heróis na arena com a formação máxima. A revisão manteve os valores aprovados para a v0.2. A amostra comprova o ciclo e o ganho de poder nesses cenários. As probabilidades e os custos continuam parâmetros de protótipo.

Validação final por `python tools/validate.py --test-input`, incluindo maestria, save, matriz de pacotes e velocidades da run. A v0.2 é entregue para **F5** no editor, conforme autorização de encerramento sem exportação.

## Revisão da A03 · Mastery Tree 1.0

| Marco | Entrega e evidência |
| --- | --- |
| M0 | Auditoria da especificação do Desktop, das decisões A02/A03 e do fluxo real no Godot 4.7.2 Compatibility. A suíte original passou nas 13 verificações. O catálogo tinha 33 IDs e o estoque inicial mostrava dois cartões bloqueados além dos Common. |
| M1 | Uma raiz, quatro escolhas imediatas, posições fixas, aquisição única e integridade geométrica do catálogo. As compras restauradas preservam direitos anteriores à nova topologia. Falha de gravação desfaz a transação. |
| M2 | Regiões do atlas por ID, shader de cinza, hover imediato, contornos e linhas por aquisição. A verificação gráfica com mouse injetado cobriu clique, arraste, zoom e seis capturas em 1280 × 720. O tooltip ganhou fundo opaco após inspeção em zoom máximo. |
| M3 | Loja 2→10, Rare na Oferta I, Epic na IV, capacidade 5→20 e preços 3/5/7. Cobertura de estoque, reservas, crédito único, transferência de pesos, saturação e elegibilidade. |
| M4 | Regressão no Godot, amostras de 20 mil sorteios por pacote e 12 mil antes/depois do bônus por pacote. Quatro perfis novos completaram dez runs cada. A próxima tarefa é o playtest humano de ritmo, escolha livre e leitura com mouse físico. |

A primeira run rendeu 27 cristais e a segunda rendeu 57 nas quatro sequências. Com uma compra de melhoria por visita, todos os perfis entraram na terceira run com duas melhorias. Os custos permitem acelerar esse ritmo gastando mais cedo. A sequência econômica chegou a três heróis na quinta run. Os resultados completos incluem a política de compra e reposicionamento. [Registro das runs](mastery-qa/RUNS.md)

### Arquivos da revisão

| Área | Criados ou modificados |
| --- | --- |
| Catálogo e modelos | `data/mastery/tree.tres`, `scripts/session/mastery_catalog.gd`, `mastery_upgrade.gd` e `mastery_progress.gd` |
| Loja, sorteio e persistência | `scripts/session/shop_stock.gd`, `pack_definition.gd`, `pack_pool.gd` e `game_session.gd` |
| Interface | `scenes/ui/mastery_tree.tscn`, `scripts/ui/mastery_tree_view.gd`, `iron_shop.gd`, novo shader `scripts/ui/mastery_gray.gdshader` e `scripts/session/session_screen.gd` |
| Arte | 33 novos recursos `data/mastery/icons/<id>.tres` sobre o atlas fornecido. O [manifesto](mastery-qa/icon_manifest.csv) identifica cada arquivo por ID e região. |
| Testes | `tests/mastery.gd`, `session.gd`, `b02_b.gd`, `b04_playtest.gd` e o novo `tests/mastery_runs.gd` |
| Documentação | `docs/MASTERY.md`, `CONTEXT.md`, `GAME_DESIGN.md`, `DECISIONS.md`, `TASKS.md` e a nova pasta `docs/mastery-qa/` com folha de recortes, manifesto, guia de arte, capturas e runs. O arquivo `.gdignore` exclui a evidência da importação do jogo. |

### Reproduzir

Abra `project.godot` e use **F5**. Um perfil novo começa com dois Common e a raiz cinza. Complete uma run, compre Reservas I e passe o mouse pelos quatro filhos. Arraste o mapa e use a roda sobre um nó. Perfis anteriores mantêm suas aquisições.

Pela raiz do repositório, a suíte utiliza o Python do Studio e perfis temporários. O teste de 40 runs é separado para facilitar a comparação de caminhos.

```powershell
$studioTools = Get-Content ../../studio/config/tools.local.json | ConvertFrom-Json
& $studioTools.python tools/validate.py --test-input
& $studioTools.godot --headless --fixed-fps 60 --path . --script res://tests/mastery_runs.gd
```

Para conferir as seis capturas em uma janela, execute o teste de maestria com dados de teste em `user://` e um diretório de destino existente.

```powershell
& $studioTools.godot --fixed-fps 60 --path . --script res://tests/mastery.gd -- --capture-dir docs/mastery-qa
```

## Hero Masteries 2.0

Hero Masteries 2.0 integra 56 efeitos em três tiers, ligados à âncora de T1 e a dois requisitos agregados. Foram exercitados os 56 casos focais, 42 variantes e três sequências de dez runs. Próxima tarefa desta revisão é validar escolha livre, composições adicionais de suporte e completude do catálogo em playtest humano. [Evidências e arquivos](hero-masteries-qa/RESULTADOS.md)


## Sanctuary, UI & Recruitment 1.0 · U01–U04

| Bloco | Entrega |
| --- | --- |
| U01 | Santuário integrado, ofertas e reservas em slots, tema Arsenal de Ferro e navegação na árvore de 89 nós. |
| U02 | Recrutamento sobre a arena, abertura serializada e retomada pelo save. |
| U03 | Ashen Codex, fichas, atalho de maestria, descobertas e recorde de nível nos resultados. |
| U04 | Regressão, matriz de viewport e capturas da execução. [Evidências e reprodução](sanctuary-qa/RESULTADOS.md) |

Próxima tarefa desta entrega — aceite artístico e playtest humano no perfil do jogador.


### Correção de navegação da Mastery Tree

O painel desenha as conexões em uma camada fixa e aplica o mesmo deslocamento e zoom dos nós. O arraste fica limitado à área das melhorias reveladas e sempre conserva ao menos uma delas inteira no painel. A regressão de maestria verifica a imagem renderizada das conexões com deslocamentos curtos e com a origem fora da área visível, além de arrastes longos, diagonais e zoom máximo.


### Ajustes de arena · drop, vida inimiga e patrulha

Drop atrás da torre liberado com verificação da base física. Barras finas e vermelhas indicam inimigos feridos. A patrulha sorteia intervalos por herói e volta à faixa média quando alcança o raio externo.

A regressão cobre o gesto de arraste, o bloqueio da base, o cooldown, a dessincronização, o retorno da patrulha e a leitura dos pixels da barra inimiga antes do dano, após dano e após cura ou morte. Próxima conferência no perfil do jogador é a leitura da barra em hordas densas.

### Escala visual da torre

A torre voltou à escala 1:1 (162 × 186 px), com sombra, barra de vida e marcadores de disparo e coleta nas posições anteriores. A redução de 25% foi revertida após avaliação visual.

### Avisos de GDScript

Corrigidos os cinco avisos apontados no depurador. A validação dedicada carrega os quatro scripts tratando sombreamento de propriedades herdadas e tipos incompatíveis no operador ternário como erros.

### Documentação final de combate — 14/12/2026

Catálogos de básicos e skills, guia de animações e referência de uso dos VFX atualizados no checkout local do Studio. A referência local é gerada por `tools/update_hero_docs.py` a partir dos 28 Resources de ação.

Verificação estrutural concluída para os 28 recursos, os 14 cartões e diagramas de cada catálogo e a integridade do diff. Nenhum teste de gameplay foi executado. Próxima tarefa, manter a referência sincronizada ao alterar os Resources.

### Avisos do Godot — 14/12/2026

Renomeadas variáveis locais e parâmetros em três scripts de apresentação para eliminar os quatro avisos de sombreamento e declaração ambígua. Importação e inicialização headless passaram com `GODOT_SMOKE_OK`, sem avisos no log. Próxima tarefa, nenhuma pendência desta correção.
