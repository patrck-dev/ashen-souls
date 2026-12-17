# Cartas roguelike no Godot

Os raios exibidos para cartas com área correspondem ao semieixo horizontal. O semieixo vertical usa o mesmo raio efetivo multiplicado por `ground_area_y_ratio`, incluindo o bônus de Astral Prism. A seleção de concentrações, os pulsos, o Freeze e a borda de atração do Black Hole usam essa projeção. Divine Healing, Battle Fury, Guardian's Blessing e Arcane Renewal continuam selecionando os heróis vivos sem limite de alcance. [Configuração e teste com F6](HERO_LAB.md#áreas-elípticas)

## Testar pelo F5

Abra **Santuário → Hero Lab → Roguelike Cards**. Escolha uma das 13 ativas, confira os parâmetros efetivos e clique em **Ativar efeito escolhido**. O botão aceita novas ativações. Se o laboratório estiver pausado, avance **1 frame** ou retome a simulação para disparar a fila. Alterne **Efeitos visuais das cartas** para conferir o gameplay e use **F6** para sobrepor a geometria real. Monte cenários na aba **Unidades** com comuns, chefes e aliados. Para repetir os testes com respawn, inicie **Arena → Batalha com cartas**.

Em **Hero Lab → Cartas**, visualize qualquer uma das 48 cartas, teste a oferta de uma carta ou simule uma oferta com a carta selecionada e as duas seguintes. Em partida, acumule cinzas até completar a Soul Bar. Selecione a carta diretamente ou use setas e Enter.

Na oferta, cada carta responde ao cursor assim que vira. As setas ou Tab iniciam a navegação por teclado. A entrada usa 0,22 s e o flip usa 0,25 s por carta, com a revelação escalonada. O **Ashen Burn** dura 0,70 s. Cada escolha entra na fila após a animação. A simulação continua pausada nas ofertas consecutivas. No primeiro quadro ativo, a fila aplica as escolhas em ordem. Passivas e recrutamentos pendentes já contam para a oferta seguinte, com reserva das posições de recrutamento. O término da run limpa a fila.

## Parâmetros no Inspector

- Abra [active_effects.tres](../data/cards/active_effects.tres) para editar as regras. Nas sete ofensivas, expanda **Sprite** para mudar recorte, FPS, escala, offset, pivot, profundidade, frame do evento, loop e transições. As sete folhas oficiais estão em [assets/runtime/vfx/cards](../assets/runtime/vfx/cards).
- Abra [necro_skeleton.tres](../data/summons/necro_skeleton.tres) e [basic.tres](../data/heroes/actions/skeleton_summon/basic.tres) para editar a unidade compartilhada. [Raise the Dead](../data/heroes/actions/necromancer/skill.tres) mantém o próprio portal, duração, proporções de herança e limite por invocador. Skeleton Army usa a ficha de Necromancer indicada em **Summon Reference**.
- Abra [soul_card_style.tres](../data/ui/soul_card_style.tres) para ajustar layout das cartas, fontes, animação, som e Ashen Burn.

## Catálogo de efeitos automáticos

| Carta | Alvo e efeito base | Apresentação |
| --- | --- | --- |
| Meteor Shower | Oito impactos dentro de 250 px da torre; primeiro na maior concentração atingível, demais aleatórios; lançamentos a cada 0,75 s. Dano 5 e raio 100 px por impacto. | Dano no frame 6 |
| Thunderstrike | Sete impactos dentro de 250 px da torre em 7 s; primeiro na maior concentração atingível, demais aleatórios; lançamentos a cada 1 s. Dano 12 e raio 40 px por impacto. | Dano no frame 2 |
| Fire Tornado | Começa no inimigo mais próximo da torre ou aos pés dela. Move a 30 px/s e busca alvo em até 220 px a cada 0,5 s. Causa 3 de dano em raio de 60 px a cada 0,4 s durante 5 s, com 12 pulsos completos. | Loop acompanha a área de dano |
| Freeze | Comuns presentes em 264,5 px da torre ficam 5 s sem movimento ou ataques e recebem 20% a mais de dano. Cancela os projéteis em voo dos atingidos. | Gelo 32 px abaixo da âncora da torre, tint azul-claro e elipse do alcance efetivo |
| Black Hole | Maior concentração com centro em anel de 180–320 px da torre, raio de 160 px e atração a até 56 px/s. Em 6 s, aplica 12 pulsos de 0,75. | Elipse no chão e sprite 58 px acima, com crescimento, loop e contração |
| Skeleton Army | Seis esqueletos em um anel elíptico ao redor da torre. | Dois portais atrás, quatro à frente. Invocação no frame 8 |
| Time Distortion | Comuns a 5 px/s e chefes a 15% da locomoção por 6 s a partir do frame de ativação. Ataques ficam bloqueados. | Relógio acima da torre na entrada, matiz roxa, vinheta e fade de saída |
| Divine Healing | Heróis vivos na ativação recuperam 10% do HP máximo a cada 1 s, por 10 s. Nova aplicação renova o efeito no herói. | Anel verde por pulso |
| Sacred Ground | Cura completa instantânea em 100 px, centrada no maior grupo de feridos. Empates priorizam o maior déficit proporcional total. Com todos saudáveis, usa o maior grupo de vivos. | Círculo dourado e branco |
| Battle Fury | Heróis vivos recebem +30% de ATK e +20% de frequência básica por 10 s. | Anel laranja que acompanha cada herói |
| Guardian's Blessing | Heróis vivos recebem +40 p.p. de redução por 8 s, sujeito ao limite acumulado do combate. | Contorno azul-claro que acompanha cada herói |
| Tower Restoration | Cura instantânea de 30% do HP máximo da torre viva. | Anel verde na torre |
| Arcane Renewal | Completa a carga das especiais dos heróis vivos, que continuam sujeitas às suas condições normais. | Anéis violetas |

A seleção por concentração usa uma grade local e refina a região vencedora. As áreas persistentes reavaliam os alvos a cada pulso. Os frames de eventos da tabela usam contagem a partir de zero. Os PNGs foram importados diretamente e usam 24 FPS inicialmente.

Spell Power e Ancient Grimoire alteram dano. Blessed Recovery usa o mesmo multiplicador de cura do combate. Astral Prism e Expanded Magic ampliam as áreas sujeitas a bônus. Echo of Eternity estende efeitos com duração, e os intervalos permanecem fixos. As descrições EN/PT-BR das sete ofensivas seguem o catálogo. A seção **Roguelike Cards** mostra os parâmetros modificados.

## Implementação e aceite

[SoulChoices](../scripts/combat/soul_choices.gd) preserva 48 cartas, seis categorias, IDs e pesos. [SoulCardCasting](../scripts/combat/soul_card_casting.gd) agenda os eventos no relógio de áreas já existente. [SoulCardVisuals](../scripts/combat/soul_card_visuals.gd) reproduz os sprites e os indicadores de área. O próximo passo é o aceite no F5.

O Necromancer de nível 1 usado como referência resulta em **3,6 HP, 2,5 ATK, 75 px/s, alcance 40 px e intervalo básico de 1,5 s** por esqueleto. As invocações duram 12 s. Raise the Dead herda 40% do HP máximo e 50% do ATK efetivo do invocador, cria uma unidade por ativação e mantém o limite individual de duas. O esqueleto usa quatro frames de ataque e aplica dano no frame 2. A baixa retira a unidade do combate imediatamente e reproduz os dois frames de morte em 0,2 s. Os seis esqueletos da carta têm profundidade dinâmica pelos pés e uma identificação de invocação separada do limite do Necromancer.

A amostragem de Fire Tornado percorre a lista de alvos na cadência de 0,5 s. Portais e esqueletos acumulam custo quando várias cartas são ativadas juntas. O anel procura seis pontos livres e pode aceitar sobreposição temporária com unidades móveis em hordas densas, respeitando a torre e os limites da arena.

Validação focal em perfil descartável passou no smoke da cena principal, nos testes de cartas automáticas e relíquias, no teste de animação de Raise the Dead e nas capturas renderizadas das sete ofensivas no Hero Lab. Os PNGs foram importados. A abertura do preview B01 pelo editor ainda aponta para o antigo `assets/runtime/tower/sprite.png`, ausente nesta cópia.

- Combate e apresentação das cartas em [soul_card_casting.gd](../scripts/combat/soul_card_casting.gd), [soul_card_effect.gd](../scripts/combat/soul_card_effect.gd), [card_effect_sprite.gd](../scripts/combat/card_effect_sprite.gd), [soul_card_visuals.gd](../scripts/combat/soul_card_visuals.gd), [persistent_damage_areas.gd](../scripts/combat/persistent_damage_areas.gd) e [arena_combat.gd](../scripts/combat/arena_combat.gd).
- Unidade compartilhada em [hero_skills.gd](../scripts/combat/hero_skills.gd), [hero_animation.gd](../scripts/combat/hero_animation.gd), [hero_animation_player.gd](../scripts/combat/hero_animation_player.gd) e [death_effects.gd](../scripts/combat/death_effects.gd), com os recursos editáveis acima.
- Textos e arte em [soul_card_content.gd](../scripts/ui/soul_card_content.gd), [en.po](../locale/en.po), [pt_BR.po](../locale/pt_BR.po) e no [atlas atualizado](../assets/runtime/cards/cards-illustrations.png).
- Validação em [soul_choices.gd](../tests/soul_choices.gd), [relic_effects.gd](../tests/relic_effects.gd), [hero_skills.gd](../tests/hero_skills.gd) e [soul_card_presentation.gd](../tests/soul_card_presentation.gd).

## Black Hole e Freeze · efeitos experimentais

Os dois efeitos usam o mesmo executor no F5 e no Hero Lab. Abra **Roguelike Cards** e escolha **Buraco Negro** ou **Congelamento**. Use **Arena → Batalha com cartas** para ajustar a população e observar os indicadores existentes em escala maior. Abra **Active Effects** no Inspector pelo arquivo `data/cards/active_effects.tres` para ajustar os parâmetros e as cores.

O Black Hole reaproveita a área persistente para os pulsos. O grupo E11 mantém referências aos campos ativos e usa a distância ao quadrado no movimento existente. A elipse roxa usa o centro e o raio efetivos dessa área. Seu fade de entrada começa na ativação e o de saída começa na expiração. Em **Sprite**, ajuste o offset, a escala, a camada e os tempos de crescimento e contração. No próprio efeito, ajuste a cor, a opacidade, o contorno e os fades da elipse. Múltiplos campos pulsam independentemente. O custo da atração cresce com a quantidade de comuns e campos ativos.

Freeze percorre a lista viva do grupo na ativação e cancela os projéteis em voo dos inimigos congelados. Durante o congelamento, a pose de ataque é interrompida e a IA deixa de iniciar golpes. O relógio de cadência já existente determina quando a unidade volta a atacar. O tint azul usa material compartilhado, volta após o hit flash e desaparece na expiração ou na morte. Em **Sprite**, ajuste o offset e a escala do gelo. No efeito, ajuste raio, cor e opacidade da elipse e intensidade do tint.

Os efeitos são experimentais e aguardam aprovação. O [patch da documentação do Studio](BLACK_HOLE_FREEZE_OFFICIAL.patch) está pronto para aplicação local no repositório oficial.

## Time Distortion · efeito experimental

Use **F5 → Hero Lab → Roguelike Cards** e selecione **Distorção Temporal**. Na aba **Arena**, a **Batalha com cartas** permite repetir o teste com respawn. Em **Roguelike Cards**, compare a vinheta com a opção **Separação cromática nas bordas** ligada e desligada.

No Inspector, abra [Active Effects](../data/cards/active_effects.tres) e expanda **Time Distortion → Sprite** para editar posição, escala e **Event Frame**. O relógio roda a 18 FPS e o frame 19 (base zero) inicia a distorção após aproximadamente 1,056 s de simulação, no último quarto da animação. Em **Time Distortion Profile**, o fade de entrada dura 0,35 s e o de saída dura 0,50 s. A duração base de 6 s recebe Echo of Eternity. Uma seleção adicional durante a preparação não cria outro relógio. Se a distorção já estiver ativa, uma nova seleção renova a duração quando o novo relógio chega ao frame do evento.

A arena mantém um relógio para a carta. O E11 recebe a velocidade absoluta em seu loop de movimento existente. Freeze e Black Hole conservam prioridade. Chefes recebem um fator na locomoção e nas aproximações. Durante a Distorção Temporal, inimigos ficam impedidos de atacar. Habilidades de chefes já em andamento ficam suspensas até o efeito terminar. Projéteis lançados antes da ativação seguem até o destino. O efeito alcança inimigos recém-criados pelo mesmo cálculo de velocidade. A renderização modula as camadas existentes e desenha a vinheta no plano do chão. Heróis, invocações e HUD preservam suas cores e sua ordem de desenho. O trabalho extra de renderização é uma primitiva e a atualização da modulação de três camadas.

O atlas atualizado contém Time Distortion na célula 30, Freeze na 3 e Black Hole na 4. A célula 31 está vazia. O catálogo tem 48 cartas e mantém os pesos das categorias. O catálogo oficial do Studio registra os valores atuais e a execução experimental. O próximo passo é o aceite pelo F5.

Passaram o smoke do F5, o teste focal das cartas, os testes da IA comum e do Demon Lord e a apresentação renderizada no Hero Lab. A bateria focal cobriu velocidade, novos inimigos, renovação, pausa, prioridade dos controles e limpeza. A inspeção renderizada conferiu os dois modos da vinheta. A escala de centenas de inimigos continua disponível para avaliação no Hero Lab.

O balanço dos comuns usa a distância percorrida em relação à velocidade normal do inimigo. A locomoção reduzida da Distorção Temporal desacelera a caminhada junto com o deslocamento.

O refinamento passou no smoke da cena inicial, nos testes focais de cartas e na inspeção renderizada no Hero Lab. Os testes cobriram a pausa durante a preparação, duração a partir do frame do evento, limpeza no fim da run, retomada dos ataques, interrupção de projétil pelo Freeze e geometria compartilhada dos campos. Próximo passo previsto é o aceite manual no F5.

## Refinamento de 17/12/2026 — regiões de ativação

Em `data/cards/active_effects.tres`, os campos `activation_min_radius`, `activation_max_radius` e `first_impact_cluster` controlam o posicionamento independentemente de `radius`. `SoulCardTargeting.resolve_near_tower` usa `combat_bounds` e `world_bounds`, sem câmera, com a geometria GroundArea. A votação em grade existente é restrita aos centros legais, inclusive refinamento; fallback aleatório uniforme com tentativas limitadas e fallback geométrico seguro. Se a região for impossível, o efeito espacial não é agendado. A seleção de concentração ocorre uma vez por ativação, antes de agendar os impactos; não há busca extra por frame. Hero Lab usa o mesmo executor. Black Hole, Time Distortion e Freeze receberam os parâmetros acima. Testes focais atualizados em `tests/soul_choices.gd`; a execução Godot e o aceite F5 permanecem pendentes nesta revisão, não confundir com os resultados históricos acima.

## Ilustrações dos Soul Contracts — 17/12/2026

As três cartas de contrato usam diretamente as artes coloridas existentes em `res://assets/runtime/ui/contracts/`: Common → `common.png`, Rare → `rare.png`, Epic → `epic.png`. O mapeamento fica em `SoulCardContent.art_for`, compartilhado pela oferta real e pelo Hero Lab. Ícones pequenos das categorias, escala, filtro pixel art, recrutamento e atlas das demais cartas permanecem inalterados. Teste focal de identidade das três texturas adicionado em `tests/soul_card_presentation.gd`. Validação renderizada na Godot pendente.

## Ofertas separadas por grupo — 17/12/2026

`SoulChoices._build_offer` seleciona um grupo antes dos três slots. Recruitment contém Hero Recruitment e Soul Contracts; Enhancement contém Offensive, Support, Hero Upgrade e Tower Upgrade. Nunca mesclar grupos. Base 30%/70%, com os multiplicadores existentes de exército (HAR-04) e Pact of Rebirth (×1,20 quando equipado) aplicados às chances relativas do grupo Recruitment: p = (0,30 × fator)/(0,70 + 0,30 × fator). Os pesos internos de categorias, tiers e contexto de HP permanecem em `weights_for`; normalização por slot. Com fator neutro e ambos os grupos disponíveis, a garantia de Recruitment após duas Enhancement consecutivas produz aproximadamente 45,66% de ofertas Recruitment a longo prazo. O contador é por run, atualizado uma vez ao gerar oferta completa, inclusive fila; não muda ao reconsultar oferta aberta, nem em diagnósticos diretos. Se Recruitment estiver indisponível, Enhancement mantém a garantia pendente. Três opções distintas preferenciais, repetindo somente contratos elegíveis após esgotar os IDs distintos de Recruitment. Se não houver contrato elegível e menos de três heróis, o grupo não é viável; não misturar nem duplicar herói específico. Uma escolha resolve exatamente uma carta, inclusive contratos repetidos. `data/cards/offer_balance.tres` expõe `recruitment_base_probability` e `max_consecutive_enhancement_offers`. Teste focal `tests/soul_choices.gd -- --offer-groups` usa arena diagnóstica e MasteryProgress em memória; execução Godot e aceite F5 pendentes.

## Apresentação das cartas — tier e iluminação (17/12/2026)

Cartas de heróis individuais: somente o nome localizado da classe recebe cor de tier tanto no título quanto na descrição. T1 branco (#ffffff) para distinguir do texto creme; T2/T3 reutilizam `HeroConfig.tier_color()` (azul #8dc8ee e roxo #d4a4e3). A classe e o tier vêm do catálogo, não de uma lista duplicada. Títulos simples continuam disponíveis para menus; o título da carta usa RichTextLabel com fonte Cinzel, alinhamento e ajuste de tamanho existentes. Contratos e outras cartas conservam apresentação e textos. O brilho de seleção/hover usa painel preenchido de cantos arredondados atrás do PNG, com cor âmbar e sombra existentes, para iluminar inclusive as regiões transparentes sem mudar arte, tamanho ou efeitos de gameplay. Testes de apresentação ampliados para EN/PT-BR, três tiers, ajuste de título e geometria do brilho; execução Godot e validação visual pendentes.
