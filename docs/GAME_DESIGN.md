# Game design

A interface oficial aprovada segue a Ashen Cinematic UI. A documentação de implementação, validação e manutenção está no [registro consolidado](ASHEN_CINEMATIC_UI.md).

## Áreas de chão

O raio de uma área circular de chão é seu semieixo horizontal. O semieixo vertical usa 50% desse valor por padrão. Com raio de 100, a área mede 200 × 100 unidades. A seleção automática de concentrações considera os mesmos limites da aplicação. Os modificadores de alcance escalam os dois eixos. O parâmetro global fica no Inspector de [Ground Area Settings](../data/ground_area_settings.tres).

A projeção cobre alcance da torre e dos heróis, dano instantâneo e periódico, suporte localizado, cartas com área e áreas de chão dos chefes. Formas direcionais, retângulos, detecção geral da IA, colisões, projéteis e efeitos globais conservam suas geometrias. A arte com elementos verticais mantém suas proporções e recebe um contorno de chão separado.

As metas de horda e a sequência de diagnóstico seguem o [Horde Simulation & Performance Plan 1.0](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/horde-performance-plan.md). A [P01](HORDE_PERFORMANCE_P01.md) mede 100 a 1.000 inimigos. A meta de 500 a 60 FPS pertence ao plano de desempenho.

## Santuário, interface e recrutamento

O Santuário mantém ofertas e reservas ao lado de Maestrias e Coleção. **Ir para a arena** carrega a torre e o cenário e abre o recrutamento. **Batalhar** ativa a simulação na arena já carregada após a última apresentação. A Coleção registra as 42 variantes catalogadas e o histórico de recrutamento por classe e raridade. Os resultados exibem desfecho, nível, maestria, recorde e novas descobertas. A [especificação desta entrega](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/sanctuary-ui-recruitment.md) rege esses fluxos.

## Cartas roguelike

A Soul Bar pausa a simulação para cada oferta de três cartas. A seleção consome a carta com Ashen Burn e registra uma ativação. O combate retoma ao término da fila e aplica as escolhas em ordem. Os efeitos ativos selecionam alvos automaticamente. [Catálogo vigente e regras dos efeitos](ROGUELIKE_CARDS_UI.md)

## Locomoção no combate

Uma partida começa em 1×, com o ritmo de simulação do antigo 2×. Os seletores de playtest 2× e 3× multiplicam esse novo ritmo. O passo lógico da física é o mesmo nas três velocidades.

O herói conserva sua orientação durante a ação e por 0,50 s de recuperação. A janela começa no último golpe ou na emissão do projétil ou efeito. Ações válidas podem ocorrer durante a recuperação. O reposicionamento manual segue as regras da arena.

Inimigos comuns balançam até ±3° ao redor da base dos pés e sobem até 2 px ao caminhar. Na velocidade nominal, dão 2,5 passos por segundo com fase individual. A cadência acompanha o deslocamento. Attack e Hit assumem a pose neutra, e Dead preserva a orientação durante o Ashen Fade. O chefe mantém sua cena e apresentação próprias. [Enemy Movement Animation System 1.0](ENEMY_ANIMATIONS.md)

## Death Effects 1.0

Heróis eliminados exibem Faint por 0,10 s antes de se desfazerem em cinzas em 1,30 s. Inimigos comuns escurecem e somem em 0,30 s. A unidade sai da simulação e os cristais caem no instante da baixa. [Parâmetros e validação](DEATH_EFFECTS.md)

## Cristais · revisão 1.1

Cada baixa gera um cristal branco, azul, rosa ou amarelo, escolhido em um único sorteio pelo nível no spawn. A torre coleta os cristais automaticamente pela porta. Os valores ponderados de 1, 2, 3 e 5 pontos avançam as fases aos 20 e 50 pontos e são creditados à maestria ao final da run. Os cristais já derrubados entram no resultado inclusive em derrota. [Parâmetros e validação](CRYSTAL_COLLECTION.md)

## Guardian e Cleric

Guardian é o nome da classe Tier 2 com Heavy Swing e Shield Bash. Cleric usa Holy Bolt como ataque básico e Divine Blessing como habilidade de cura e fortalecimento coletivos.

## Combate · revisão 1.1

Todos os heróis atacam continuamente com um básico próprio e carregam uma habilidade especial periódica. O Hero Lab permite isolar as duas ações e simular SKILL CDR. [Catálogo de combate](HERO_SKILLS.md)

Os [ajustes finais da revisão 4](https://codex-game-studio.vercel.app/ashen-souls/prototype-v0.2.md) regem A01–A03. A01 aplica a matriz de elegibilidade a novas aberturas e repõe moedas no resultado. A02 integra a árvore ampliada, os bônus de raridade e as regras aprovadas para playtest em [Decisões](DECISIONS.md).

Ashen Souls é um jogo 2D single-player para PC. A torre fica no centro da arena e os inimigos avançam a partir de fora da câmera. Torre e heróis atacam automaticamente. O jogador abre pacotes para montar a equipe e interfere no combate reposicionando heróis.

A base jogável da v0.1 cobre uma run repetível com Knight, Mage e Archer e raridades Common, Rare e Epic. A preparação começa pelos pacotes e termina antes do spawn inimigo. O reposicionamento tem cooldown global de 5 s. Os cristais levam ao nível 2 aos 20 e à fase do boss aos 50. A vitória exige derrotar o boss com a torre viva. Torre destruída encerra a run com derrota, inclusive se ambos morrerem no mesmo tick. Menu, HUD e resultados permitem consultar a run e jogar novamente.

A v0.2 especifica loja inicial com moedas, pacotes comprados antes da run, 14 classes em três tiers e cristais de maestria para progressão entre runs. Consulte a especificação para as regras confirmadas e a tabela de decisões do plano para hipóteses de economia, sorteio, atributos e persistência. B01 entrega o [Design System Arsenal de Ferro](UI_DESIGN.md), aplicado primeiro ao menu de entrada.

B02-A conecta a compra a uma reserva, à abertura na preparação, ao combate e ao retorno à loja. O jogador começa com 5 moedas e duas ofertas Common por 3 moedas. Rare e Epic custam 5 e 7 moedas e são liberados pela Mastery Tree. O crédito de maestria acompanha o resultado. A loja repõe moedas e ofertas ao voltar do resultado em qualquer desfecho.

O B02-B entrega 14 classes e sorteio por tier na sessão principal. Os [perfis de combate e pesos provisórios](HERO_PROFILES.md) foram aprovados para o protótipo. Hero Skills 1.0 acrescenta ataques intrínsecos e habilidades periódicas automáticas. Hero Lab 1.0 permite demonstrar cada habilidade e testar formações com o mesmo combate da run. [Catálogo técnico](HERO_SKILLS.md) · [Guia do Hero Lab](HERO_LAB.md)

B03 conecta a [Mastery Tree](MASTERY.md) aos desbloqueios da loja, aos atributos da próxima run e ao save local versionado. A revisão Mastery Tree 1.0 abre quatro caminhos após Reservas I. As oito compras de Ofertas ampliam permanentemente o estoque de dois para dez pacotes.

Os heróis reproduzem seis estados visuais e reagem ao dano efetivo com 0,50 s de Hit e 1,00 s de proteção contra novas reações. Inimigos usam uma textura estática em `Sprite2D`. A orientação acompanha o deslocamento horizontal. [Hero Animation System 1.1](HERO_ANIMATIONS.md)

A câmera fixa em 1× mantém a base da torre no centro e mostra 1280 × 720 px de mundo em 16:9. Outros formatos revelam mais cenário no eixo necessário. Os heróis usam a área de reposicionamento da composição 16:9. Cada inimigo de horda nasce fora da câmera e avança à velocidade normal até a entrada lógica, onde passa a participar de colisões, seleção de alvos e ataques. [Regras e validação do viewport adaptativo](ADAPTIVE_VIEWPORT.md)

Na arena, cada inimigo avança para a torre até detectar um herói vivo em seu raio. Ele escolhe o mais próximo e o persegue mesmo que o alvo saia do raio de detecção. Ao perder esse alvo, procura outro herói dentro do raio atual e volta à torre se a busca estiver vazia. O alcance de ataque determina quando parar para atacar.

Cada herói usa a posição inicial ou o último drop como ponto de partida. Detecta o inimigo válido mais próximo a partir da posição atual e sustenta o foco enquanto puder alcançá-lo. Após a baixa, busca outro alvo dali mesmo. Sem alvo, patrulha em trechos curtos com intervalo sorteado a cada trecho. Ao atingir cerca de 260 px da torre, volta até cerca de 169 px e retoma a patrulha. Perseguição e reposicionamento usam o limite compartilhado da arena. O drop aceita posições atrás da torre e usa a base física para verificar colisão com o herói. Inimigos feridos exibem uma barra vermelha de 18 × 2 px até recuperarem toda a vida ou morrerem.

A especificação governa as regras e os testes do protótipo. O plano governa a sequência de implementação. O GDD descreve a visão completa, incluindo funcionalidades futuras sujeitas à aprovação de escopo.

- [Especificação funcional v0.2](https://codex-game-studio.vercel.app/ashen-souls/prototype-v0.2.html)
- [Plano operacional v0.2](https://codex-game-studio.vercel.app/ashen-souls/development-plan-v0.2.md)
- [Master GDD](https://codex-game-studio.vercel.app/ashen-souls/)
- [Especificação histórica v0.1](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/prototype.html)
- [Plano de desenvolvimento v0.1](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/development-plan.md)
- [Contexto operacional do Studio](https://github.com/patrck-dev/manual-gamedev-studio/blob/main/CONTEXTO.md)
