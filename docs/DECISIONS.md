# Decisões

## 17/12/2026 — Lobby de recrutamento do Sanctuary

A loja exibe até oito contratos por página sob a navegação. A formação usa os sprites Idle oficiais sem simulação de combate. As relíquias equipadas ficam no rodapé esquerdo e o acesso à Arena mantém a confirmação de preparação no rodapé direito.

Comprar desconta Coins, revela o herói e persiste a formação na mesma gravação. A Arena consome exatamente essa formação, limitada aos cinco marcadores existentes. Ao abrir um save anterior, apenas as reservas ainda sem herói são reveladas e gravadas.

A renovação gratuita tem um uso por ciclo. O save guarda a tentativa e os novos tipos de oferta, preservando slots já comprados. Um tier único conserva o tipo visível e renova a sequência dos sorteios futuros. Ofertas acima da capacidade permanecem bloqueadas. O estoque e a tentativa são restaurados conforme a renovação de ciclo já existente.

## 17/12/2026 — Ciclo de vida do Lobby e da Arena

A Splash Screen oficial cobre a entrada direta no Sanctuary. O loading existente aparece quando o carregamento assíncrono ainda está em andamento, informa o progresso dos recursos e da preparação e fica visível por pelo menos 1,5 s. O menu anterior serve de recuperação em caso de erro ao abrir o perfil ou carregar o Lobby.

O Lobby monta Sanctuary, Masteries, Heroes, Relics e Bestiary antes de liberar a navegação. A camada conserva cada aba e sua seleção. A troca usa o fade de 0,24 s na interface inteira e desativa a entrada durante a transição. Compras e equipamentos atualizam as telas afetadas no momento da alteração. Settings continua disponível a partir do Lobby e da pausa.

A preparação e seu cancelamento mantêm as instâncias do Lobby. A confirmação de Batalhar remove a camada e libera seus caches visuais. Ao sair da Arena, a sessão remove a cena e suas referências de HUD e jornada, preserva o perfil e prepara novamente o Lobby conforme o resultado da partida.

## 16/12/2026 — Ritmo padrão da partida

Adotar o ritmo do antigo 2× como novo 1×. Os modos 2× e 3× multiplicam essa base, correspondendo a 4× e 6× da base anterior. Usar o relógio de simulação e os ticks físicos em conjunto. O Hero Lab mantém seu relógio de diagnóstico.

## 16/12/2026 — Aceite da Ashen Cinematic UI

UI-R06 aprovada e ciclo UI-R01 a UI-R06 encerrado. O menu principal é a entrada pelo F5. O Theme e as cenas compartilhadas são a base de manutenção visual. [Registro consolidado](ASHEN_CINEMATIC_UI.md)

## 15/12/2026 — Projeção elíptica de combate

Usar `ground_area_y_ratio = 0.5` em um Resource compartilhado. Preservar os pontos de acerto declarados nas ações dos heróis, inclusive quando referenciam a altura do corpo, e manter a âncora de chão nas cartas e nos alcances de ativação. A forma de dano e o contorno do F6 compartilham centro, eixos e raio efetivo. Black Hole testa a borda externa pela elipse e preserva a distância física da atração até o núcleo. O filtro usa distância ponderada ao quadrado sobre as listas já existentes. O aceite do formato e de seus efeitos sobre a quantidade de alvos fica para o F5.

## 15/12/2026 — Ativação automática de cartas

A seleção e o Ashen Burn registram a carta na fila. A simulação aplica os efeitos na ordem das escolhas após a última oferta. A mira manual das cartas foi removida. As ativas usam estratégias automáticas e formas geométricas provisórias ajustáveis no Inspector. O laboratório compartilha o executor. [Catálogo e critérios de revisão](ROGUELIKE_CARDS_UI.md)

## 11/12/2026 — Enemy System 2.0 definitivo

- **Batalhar** e **Survival** usam a mesma simulação de comuns com colisão física e E08.1. O Hero Lab preserva a comparação de colisão e congestionamento nos cenários de stress e combate. [Instruções](HERO_LAB.md#performance)
- Os experimentos P02 e P03.x pertencem ao histórico. As regras e a apresentação do chefe permanecem na cena dedicada.

## 11/12/2026 — Desempenho da horda

- **F3** alterna o FPS e **F4** alterna a inspeção da IA na arena. O Hero Lab exporta medidas de contagem fixa e combate em um arquivo local. [Baseline P01](HORDE_PERFORMANCE_P01.md)
- O experimento P02 fica disponível na aba **Performance**. A colisão entre comuns permanece ativa nas partidas. A sobreposição e o aumento do número de atacantes condicionam a adoção da máscara experimental. [Comparação P02](HORDE_PERFORMANCE_P02.md)

## 11/12/2026 — Filtragem Linear global

- Linear é o padrão definitivo de todas as texturas 2D. Settings mantém os controles de janela e resolução. A chave de filtragem legada é ignorada e sai do arquivo ao confirmar uma configuração de vídeo.
- Os atlas dos heróis e dos ícones de maestria limitam a amostragem ao recorte. Os assets continuam em 1×, com as escalas, a câmera e o stretch vigentes. [Validação gráfica e desempenho](TEXTURE_FILTERING.md)

## 11/12/2026 — Encerramento do experimento de assets 2×

- A partida e o Hero Lab usam os assets originais em 1×. O seletor, a resolução de variantes e a compensação experimental foram retirados. Os arquivos permanecem no disco para remoção manual pelo responsável. [Resultados do experimento](ASSET_SCALE_PROFILES.md)

## 11/12/2026 — Settings · Display

- Settings abre pelo menu Opções do Santuário e pelo menu de pausa. Restore Defaults prepara Borderless Fullscreen na resolução do monitor atual. Apply inicia uma prévia de 15 segundos e somente Keep Changes grava a preferência em `user://ashen-souls-settings.cfg`. F11 permanece um atalho temporário fora de Settings.
- Windowed filtra os tamanhos pela área útil e pelas decorações da janela. Os modos de tela cheia usam a resolução do monitor. Fullscreen solicita o modo exclusivo da Godot, cuja API mantém o modo de vídeo vigente no desktop.

## 11/12/2026 — Resolução lógica da arena e do Hero Lab

- A raiz usa 1280 × 720, janela inicial de 1920 × 1080 e stretch `canvas_items / expand / 1.0 / fractional`. A câmera mantém zoom de 1× e centro na base da torre. O filtro nearest é aplicado no canvas com snapping de transformações desativado.
- O enquadramento 16:9 é fixo. Outros formatos expandem o terreno no eixo necessário. A HUD usa `CanvasLayer` com controles ancorados. O Godot converte a entrada para o viewport lógico e a arena aplica a inversa do canvas para chegar ao mundo.
- O spawn automático prolonga a rota de referência para fora da câmera no instante da geração. O ponto de entrada, a velocidade, o tempo de espera e a área de combate continuam sendo os de referência. Ultrawide pode aumentar a duração da aproximação. O resize conserva as rotas já iniciadas. As formações manuais e os alvos de demonstração do Hero Lab mantêm seus pontos de teste.
- **F11** usa fullscreen exclusivo em janela independente e restaura o modo anterior ao sair. [Auditoria e matriz de validação](ADAPTIVE_VIEWPORT.md)

## Escala inteira da pixel art

- Usar câmera fixa em 1×, com renderização na resolução física da janela. Em tamanhos ímpares, compensar meio pixel para alinhar a origem da câmera.
- Manter a simulação e os corredores de spawn na referência de 1280 × 720. A área visível pode ultrapassá-la em janelas maiores. [Regras e validação](ADAPTIVE_VIEWPORT.md)

## 10/12/2026 — Hero Animation System 1.1

- Animar as 14 classes com quadros de atlas compartilhados e pivôs por quadro. Usar o Idle inicial como retrato. A área de interação da arena conserva a referência de 64 × 64 px.
- Alinhar a apresentação por perfil à aplicação existente. As skills exibem o primeiro quadro na aplicação imediata por padrão. O relógio de simulação governa o Hit e a proteção. Usar 0% de redução em partidas e permitir a comparação de 0% e 25% somente no Lab.
- Capturar Faint ao invalidar o herói e iniciar o efeito após 0,10 s. A regra de apresentação estática continua aplicável aos inimigos. [Parâmetros e validação](HERO_ANIMATIONS.md)

## 10/12/2026 — Crystal Drop System 1.1

Cada baixa válida gera exatamente um cristal. A tabela aplica as chances de azul, rosa e amarelo ao nível registrado no spawn e calcula o branco pelo complemento até 100%. Coleta, crédito terminal e marcos de dificuldade seguem as regras da arena. [Configuração e testes](CRYSTAL_COLLECTION.md)

## 10/12/2026 — Recuperação de movimento em combate

- Ataques básicos e especiais interrompem a locomoção. A arena configura `combat_movement_recovery` em 0,50 s de simulação após o último golpe ou após emitir o projétil, efeito ou invocação. Se uma sequência perde o alvo, a recuperação começa quando o golpe pendente é cancelado.
- Novas ações válidas podem acontecer durante a recuperação e renovam a janela na conclusão. Patrulha, perseguição e aquisição para perseguição retomam ao liberar a locomoção. O drop manual e as recargas continuam independentes.

## 10/12/2026 — Death Effects 1.0

- Os efeitos de morte usam uma representação congelada depois da remoção da unidade da simulação.
- Heróis usam dissolução e cinzas. Inimigos comuns usam uma interpolação de cor e opacidade. A remoção imediata vale para o chefe, para remoções administrativas no Hero Lab e para o desaparecimento de invocações por expiração ou morte do invocador.
- Os efeitos seguem a pausa e a velocidade da run. A resolução do resultado e a troca de arena encerram os efeitos ativos. [Implementação e teste](DEATH_EFFECTS.md)

## 10/12/2026 — Crystal Drop & Collection System 1.0

A revisão 1.0 usava branco garantido e sorteava um possível cristal extra. A revisão 1.1 substituiu essa regra. O protótipo usa o nível 3 para o chefe. A absorção na porta credita os valores ponderados e os marcos de dificuldade continuam em 20 e 50 pontos. Em um desfecho terminal, absorver o lote pendente após fixar o resultado e o nível alcançado. A derrota prevalece se a torre e o chefe morrerem no mesmo tick.

## 10/12/2026 — Guardian e Cleric

- Guardian é a mesma classe Tier 2, com Heavy Swing e Shield Bash. O ID legado `tank` é aceito na leitura das reservas de save v2. O ID `guardian` é gravado no próximo salvamento normal, preservando raridades, slots, seed, moedas e maestria.
- O preset do Cleric demonstra a cura no próprio herói. Para testar a cura em grupo, os aliados são adicionados pelos controles do Lab. A criação de esqueletos continua vinculada a Raise the Dead do Necromancer.

## 10/12/2026 — Hero Skills 1.1 e Basic Attacks 1.0

- As 14 classes têm ataque básico e habilidade periódica. A carga inicia vazia, a especial pronta tem prioridade quando elegível e SKILL CDR por classe usa até 25%, independentemente da cadência.
- Cleric e Bard aplicam buffs diferentes e compatíveis. Paladin protege sem depender de inimigos e Necromancer só precisa de vaga. Cada herói vivo tem barras de HP e carga ligadas ao estado real. [Parâmetros](HERO_SKILLS.md)

## 10/12/2026 — Hero Skills e Hero Lab 1.0

- O alcance melee de referência é 40 unidades de mundo. Shield Bash e Piercing Lance recebem o fator de alcance efetivo da classe no comprimento. Whirlwind usa raio e alcance de engajamento fixos de 50. Os demais raios de área permanecem fixos. War Anthem usa 120 para determinar combate próximo.
- HP e dano passam a aceitar frações. Ataques principais usam a cadência efetiva. Habilidades periódicas mantêm recarga própria e têm prioridade quando elegíveis. Projéteis já lançados e poças podem concluir após a morte do herói. Twin Strike perde ações pendentes ao invalidar atacante ou alvo. Invocações desaparecem com o invocador.
- Chefes usam imunidade a root e escala de knockback zero configuradas no recurso do chefe. Nature’s Grasp renova a aplicação anterior e a imobilização. Corrosive Flask compartilha a janela de dano periódico por alvo em regiões sobrepostas e recalcula vulnerabilidade pela posição.
- O Hero Lab é acessível na loja de builds de desenvolvimento. Ele avança a mesma arena em passos fixos de 1/60 s com estado isolado. A duração do escudo, a vida de invocações e os ticks seguem o tempo simulado. Métricas temporárias ficam disponíveis em JSON local mediante exportação. [Regras e valores](HERO_SKILLS.md) · [Controles](HERO_LAB.md)

## 10/12/2026 — IA autônoma dos heróis

- A detecção usa a posição atual. Na aquisição, vale o inimigo mais próximo que o herói consegue enfrentar dentro dos limites de movimentação. O menor ID decide empates. O foco permanece válido além do raio de detecção enquanto o alvo continuar alcançável.
- A patrulha combina trechos de até 26 px com uma leve componente em direção à torre além de 180 px. Dano à torre e número de atacantes ficam fora da decisão. Um drop válido limpa o alvo e o trecho de patrulha, e a IA faz nova seleção da posição escolhida no próximo tick.
- `HeroConfig` usa inicialmente 420 px de detecção, 24 px/s de patrulha e 2 s entre trechos. `ArenaCombat` configura o limite compartilhado em 700 px a partir da torre. Alcance, velocidade de perseguição e cadência usam os atributos efetivos de cada classe.

## 10/12/2026 — Detecção e foco dos inimigos

- A torre é o alvo padrão. A partir da entrada em combate, o inimigo adquire o herói válido mais próximo no seu raio de detecção. O menor ID decide empates. Enquanto o alvo for válido, o inimigo acompanha seus deslocamentos inclusive para fora do raio. Após invalidá-lo, faz nova busca e volta à torre se nenhum herói for detectado.
- Os raios iniciais para playtest são 140 px para Goblin, 120 px para Skeleton, 100 px para Zombie e 180 px para o chefe. A configuração é por tipo e continua valendo quando a horda muda atributos de combate. O alcance e o cooldown de ataque são independentes da detecção.

## 09/12/2026 — Viewport adaptativo 1.0

- A janela redimensionável usa `canvas_items`, `expand` e `fractional`, com referência 1280 × 720 e mínimo 960 × 540. O jogo entrega todo o canvas ao cliente, mantém escala uniforme e usa nearest neighbor nos sprites.
- Combat Bounds permanecem fixos. Camera Bounds usam a transformação inversa do canvas. Spawn Bounds derivam dos quatro corredores históricos, ampliados somente na direção de chegada e dimensionados pelo sprite e pela margem.
- A aproximação tem tempo definido pela rota em 16:9. A compensação usa apenas a distância adicional e termina a zero, na direção e velocidade da rota de referência. Ao chegar, o inimigo usa colisões, atributos e IA de combate. O limite visual da câmera é de duas vezes a extensão da referência por eixo, acima do qual o zoom uniforme pode recortar parte do outro eixo.
- O aceite dessa regra inclui testar o alcance próximo da borda lógica, pois a aquisição de alvos passa a começar na entrada. Consulte a matriz e os casos de referência. [Viewport adaptativo](ADAPTIVE_VIEWPORT.md)

## 09/12/2026 — A01 · Ajustes finais de economia e pools

- Reposição de moedas ao final de vitória ou derrota, mantendo renovação de ofertas ao voltar do resultado. A árvore vigente e suas compras continuam válidas nesta etapa.
- A matriz oficial é aplicada aos novos sorteios. Pesos anteriores T1/T2/T3: Common 85/14/1, Rare 30/60/10, Epic 10/40/50. Para o playtest da A01, Common usa 85/15/0, Rare e Epic preservam os pesos compatíveis, e classe e raridade são uniformes dentro da elegibilidade. Os pesos provisórios continuam em revisão.
- O save v1 mantém saldos, melhorias e compras. Um herói já aberto antes da matriz permanece na reserva como legado. Uma reserva ainda fechada usa o novo sorteio com a seed preservada. Os saves originais do usuário foram apenas inspecionados nesta etapa.
- D-A1 pendente: recomendo teto 20 com incrementos +2/+2/+2/+2/+2/+2/+3. A sequência original chega a 28. D-A4 pendente: manter preenchimento imediato dos espaços, como aprovado no B03, ou completar o saldo na próxima run.
- D-A2 pendente: confirmar pesos provisórios e a proposta de +5 e +10 pontos percentuais cumulativos para o tier mais alto elegível, retirados dos menores tiers primeiro e limitados ao peso disponível. A matriz permanece obrigatória.
- D-A3 pendente: os valores absolutos históricos (4/1, 6/2, 8/3) substituíam atributos. A A01 usa o HP/ATK vigente para todas as raridades até aprovação dos novos modificadores. Proposta para teste: Common +0/+0, Rare +1/+1, Epic +2/+2 sobre HP/ATK da classe.
- D-A5/D-A6 aguardam A02: valores, dependências, custos e migração dos nós antigos, inclusive Maestria I. Os IDs existentes foram preservados.

## 09/12/2026 — Checkpoint visual do B01

D00 · O usuário aprovou **B · Arsenal de Ferro** e autorizou B01-E em 09/12/2026. O tema compartilhado usa molduras 9-slice, Cinzel e Alegreya. A primeira aplicação é o menu real de entrada da v0.1, com o saldo real da sessão, o botão de início e a torre com os três heróis já usados no jogo. A composição da futura loja segue a referência Ferro da prévia.

Nesse checkpoint, o viewport usava 1280 × 720 com escala inteira. Em fullscreen de 1920 × 1080, a interface era centralizada a 1× com margens. A decisão de viewport adaptativo substituiu essa política.

## 09/12/2026 — Economia e reserva no B02-A

- **D01 aprovado.** Capacidade inicial 5, maestria inicial 0. Ao voltar do resultado de vitória ou derrota, repor moedas à capacidade e restaurar ofertas. O saldo de maestria é creditado na resolução da run e permanece em memória. A política de preencher capacidade recém-ampliada fica para B03.
- **D02 aprovado.** Cada oferta aceita uma compra por ciclo e exige saldo e desbloqueio. É preciso ter ao menos uma reserva para preparar uma run. Navegar mantém a compra. Voltar da preparação mantém o pacote aberto e seu resultado para impedir ressorteio. O combate consome as reservas após todas as aberturas.
- **Sorteio provisório do B02-A.** O `PackPool` da v0.1 sorteia Knight, Mage e Archer e aplica as raridades antigas apenas como base jogável deste checkpoint. A abertura preserva a seed. D03–D04 regem a substituição pelo catálogo, atributos e pools da v0.2. D05–D07 seguem pendentes no [roadmap](TASKS.md).

## 09/12/2026 — Catálogo e configuração provisória B02-B

- **D03 · Configuração provisória autorizada.** Common 85/14/1, Rare 30/60/10 e Epic 10/40/50 para os tiers 1/2/3. Depois do sorteio de tier, todas as classes desse grupo têm a mesma chance. O pool novo usa tier sem raridade individual.
- **D04 · Perfis autorizados para o protótipo.** Após a revisão da [tabela das 14 classes](HERO_PROFILES.md), o usuário aprovou a ativação no F5 dos perfis apresentados, incluindo +10% por ponto de movimento, cadência e alcance. Cleric e Bard compartilham o mesmo perfil efetivo. Firemage mantém 1 ATK a mais. A diferenciação por habilidades pertence à evolução futura do jogo. Os valores e as chances serão reavaliados no balanceamento.

## 09/12/2026 — Mastery Tree e save local B03

- **D05 aprovado.** Usar os nós, custos e efeitos do plano. Sorte aprimorada fica indisponível enquanto seu efeito estiver indefinido. O aumento de capacidade preenche imediatamente só os espaços novos. Novas ofertas aparecem no ciclo atual e o bônus de maestria é arredondado para baixo. Os efeitos de combate começam na próxima run.
- **D06 aprovado.** Save local versionado com melhorias, saldos e reservas pendentes. Guardar também a identidade e o estado de abertura do pacote, preservando a compra ao sair da preparação ou durante uma run. A sessão volta à loja quando reaberta. O resultado concluído guarda o crédito e a reposição da loja.

Veja [as regras de uso e recuperação](MASTERY.md).

## 09/12/2026 — B04 para playtest no editor

O usuário solicitou testar diretamente no Godot e excluiu a exportação da entrega. A validação usou a cena principal, em janela e tela cheia, com viewport lógico de 1280 × 720. D07 mantém os parâmetros aprovados como base do playtest. A amostra com um Common e o ciclo reproduzível de derrota, melhorias e vitória estão no [registro B04](TASKS.md#validação-b04-no-godot).

## 07/12/2026 — Fundação pelo Starter Kit

O projeto usa Git independente em `main` e encontra o Studio pelo caminho relativo `../../studio`. Godot Compatibility, viewport de 640 × 360, janela de 1280 × 720, escala inteira, nearest neighbor e preset Windows x64 formam a configuração inicial. Avaliar a resolução interna e o tamanho visual na etapa de assets, com sprites reais.

## 07/12/2026 — Apresentação estática no protótipo

Cada herói e tipo de inimigo, incluindo o boss, usa uma textura PNG em `Sprite2D`. A referência para personagens é 64 × 64 px. A torre usa sua imagem estática fornecida. Preserve as dimensões dos arquivos originais. A entidade se move livremente e carrega a imagem. Use `flip_h` conforme a orientação da textura e a direção horizontal. Movimento exclusivamente vertical e repouso mantêm o último lado.

Alcance, alvo, cooldown, projéteis e dano determinam o ataque. A imagem fica estática. Ao morrer, a entidade entra em estado terminal, cessa IA e ataques, sai do targeting, tem suas colisões desativadas e contabiliza o evento e a eventual recompensa uma única vez. A remoção visual é imediata e a liberação do nó pode usar `queue_free()` depois de invalidar o estado.

Animações, `AnimatedSprite2D`, `SpriteFrames`, spritesheets, cadáveres, efeitos de morte e estados exclusivamente visuais ficam fora do escopo. Separe lógica e apresentação para facilitar futuras animações de movimento e ataque e um efeito de morte. A decisão se aplica ao Ashen Souls.

## 07/12/2026 — Originais e derivados

Preserve PNGs originais e arquivos editáveis em `assets/source/`, com `.gdignore`. Use `assets/runtime/` para derivados de jogo. A etapa 02 inventaria o catálogo dos 14 heróis e prepara Knight, Mage e Archer para integração, além de inimigos e torre. Lacunas devem ser registradas. Geração de arte e consumo de créditos dependem de autorização explícita.

## 07/12/2026 — Escala da prévia e torre base

Manter o viewport de 640 × 360 e a janela inicial de 1280 × 720 com os sprites importados em escala nativa. Usar `tower_0.png` como fonte da torre base e manter `tower_1.png` disponível como variante. A torre base tem 184 px de altura visível. Conferir sua ocupação na arena da Etapa 03. O Skeleton tingido identifica a lacuna de arte do boss apenas na prévia.

## 07/12/2026 — Enquadramento e preparação da arena

A câmera fixa mantém o viewport de 640 × 360 dentro de um mundo de 864 × 584 px. A torre usa sua textura em escala nativa, com o centro da base em (320, 180). O deslocamento do sprite para cima preserva a margem superior e mantém o espaço de chão em torno da base.

Cinco pontos de preparação dentro da faixa de 64 a 110 px comportam os três heróis iniciais. As quatro zonas externas têm até 48 px de profundidade e reservam pelo menos 12 px entre o sprite inimigo inteiro e a câmera. O cálculo também limita o retângulo do sprite ao mundo. F2 mostra a distribuição no mapa de inspeção.

## 07/12/2026 — Combate inicial da torre

Usar os valores de teste do nível 1. A torre tem 30 HP, alcance de 160 px medido a partir da âncora, dano 1 e intervalo de 2 s. Cada inimigo tem 2 HP, velocidade de 40 px/s, alcance de 32 px medido até a base da torre, dano 1 e intervalo de 1,5 s. O controlador sorteia um Goblin, Skeleton ou Zombie a cada 1,8 s com a seed inicial 704. A posição é sorteada entre as quatro zonas e passa pela checagem de sobreposição.

A flecha viaja a 300 px/s, acompanha o mesmo alvo e aplica dano ao atingi-lo. No HP zero, a entidade perde colisão e visibilidade no mesmo quadro e emite um evento de morte. A destruição da torre cancela flechas e paralisa os inimigos sobreviventes na arena. A mensagem de derrota e a indicação de HP são provisórias para o playtest.

## 07/12/2026 — Formação provisória e IA dos heróis

O F5 coloca Knight Common, Mage Rare e Archer Epic em três dos cinco pontos válidos, sorteados sem repetição. O sorteio das posições usa a mesma seed em um gerador independente do spawn inimigo. Cada classe define alcance, velocidade e cadência. A raridade define HP/ATK em 4/1, 6/2 ou 8/3 e a cor da marca de chão.

O herói prioriza a menor distância até si entre os inimigos vivos dentro de 200 px do seu anchor. Alvos empatados usam o menor ID. Ao perder o alvo, o herói volta à posição de partida por um trajeto que contorna a base da torre quando necessário. O inimigo prioriza um herói vivo dentro do seu alcance e volta a avançar contra a torre ao ficar sem alvo. A morte de um herói cancela seus projéteis em voo.

## 07/12/2026 — Reposicionamento e limites do drop

O drag mantém o ponto de pega do sprite. O destino válido exige o sprite inteiro dentro da área visível e fora da torre e das unidades vivas. O combate continua durante a prévia e a recarga de 5 s começa apenas no drop válido. O herói muda de posição e anchor no mesmo evento e reavalia alvos no próximo tick.

## 07/12/2026 — Cristais, hordas e resultado

O protótipo original coletava um cristal branco imediatamente por inimigo. A coleta automática na porta foi introduzida na revisão 1.0 e segue na [revisão vigente](CRYSTAL_COLLECTION.md). Aos 20, novos inimigos usam os atributos e a cadência do nível 2. Aos 50, o controlador deixa de gerar inimigos regulares e coloca um único chefe fora da câmera usando o Skeleton tingido e os atributos de chefe. A morte do chefe aguarda o fechamento do tick. A morte da torre encerra imediatamente em derrota, inclusive se o chefe já tiver morrido nesse tick.

## 07/12/2026 — Pacotes e câmera da sessão

A sessão oferece três pacotes gratuitos por padrão. A seed define o conteúdo de cada slot, com sorteio uniforme de classe e pesos 70/25/5 para Common/Rare/Epic. A preparação revela os pacotes individualmente e habilita o botão de combate após o último. Cada run cria outra arena e credita seus cristais uma vez, em vitória ou derrota. O saldo dura enquanto o jogo estiver aberto.

A câmera fixa usa zoom de 0,8× no viewport de 640 × 360. A área visível passa de 640 × 360 para 800 × 450 px de mundo. Os limites externos passam para 1024 × 674 px, preservando 112 px além da câmera em cada lado. As texturas e as distâncias de combate mantêm suas dimensões de mundo.

## 07/12/2026 — Pixels em escala inteira e início direto

A revisão substitui o zoom de 0,8× pelo zoom de 1× com viewport e janela inicial de 960 × 540. A posição visual dos sprites é alinhada à grade de pixels. O redimensionamento mantém escala inteira e usa margens nos tamanhos intermediários. Os limites de 1184 × 764 px preservam 112 px além da câmera em cada lado.

O menu oferece **Iniciar jogo**. Cada run gera seu valor de sorteio internamente. A opção de fornecer uma seed fixa permanece disponível para a automação de testes. Os resultados exibem as estatísticas e os cristais da sessão.

O viewport nativo e a janela inicial passam a 1280 × 720 para preencher a área do jogo em escala de 1×. O mundo mede 1504 × 944 px e mantém 112 px de margem para spawn em todos os lados.

## 07/12/2026 — Cadência das hordas no enquadramento final

Usar 2,1 s por inimigo no nível 1 e 1,45 s no nível 2. A cadência dá mais tempo de reação em combate e permite que o efeito do reposicionamento apareça no playtest com a seed 88. Ataques, limiares de cristais, cooldown global e escala da câmera mantêm os valores definidos.

## 09/12/2026 — A02 · Parámetros aprovados para playtest

Aprovação do teto 20, incrementos +2/+2/+2/+2/+2/+2/+3, preenchimento imediato e matriz inalterada. Pesos Common 85/15/0, Rare 30/60/10, Epic 10/40/50, com transferência de 5 e 10 p.p. cumulativos para o maior tier elegível e raridade uniforme dentro da matriz. Modificadores +0/+1/+2 de HP e ATK por raridade. Custos e efeitos da torre são os valores provisórios do [guia A02](MASTERY.md). Save antigo ativo e seu backup automático removidos por autorização, com início limpo no schema v2.

## 09/12/2026 — Revisão Mastery Tree 1.0

- Preservados os 33 IDs da A03, a ordem de Rare/Epic nas Ofertas I/IV, o estoque final 4/4/2 e o preenchimento apenas dos espaços de moeda acrescentados por cada Reserva. A proposta de dois desbloqueios separados elevaria o catálogo a 35 e alteraria os direitos dos saves.
- Vida é o quinto atributo global dos heróis. A soma de Sorte I e II continua em +15 pontos percentuais por tipo de pacote. Efeitos de combate, raridades, matriz e crédito por baixa mantêm os parâmetros da A03.
- Reservas I custa 5. Para experimentar escolhas com orçamento comparável, Reservas II, Dano da torre e Dano dos heróis custam provisoriamente 7. Oferta I custa 5. Os custos ficam nos recursos do catálogo.
- O save v2 ganha um identificador de layout da loja. Converter um índice de compra preserva o tipo do pacote e sua posição na lista de reservas. Aquisições anteriores à nova topologia conservam os efeitos.

## Hero Masteries 2.0

Preservar as 33 melhorias anteriores. Adotar preços e IDs da especificação Hero Masteries 1.0 como baseline de playtest. O catálogo usa conexões agregadas, mover Vida da torre libera espaço para a espinha Heroes. A melhoria de alcance modifica a geometria declarada pelo ataque correspondente. Save v2 aceita os novos IDs com validação de cadeia e gates. O laboratório lê uma cópia do progresso e aceita seleção isolada de nós ao recriar o cenário.


## 10/12/2026 — Sanctuary, UI & Recruitment 1.0

- Manter a loja ao lado de Maestrias e Coleção. Reusar o tema Arsenal de Ferro, fontes Cinzel e Alegreya, molduras nine-slice, ícones e sprites do projeto. A animação de 0,80 s usa movimento discreto do sprite e troca de retrato.
- Identificar cada reserva por ciclo e posição em ordem de compra. A posição do gerador é persistida com os resultados. Pacotes acrescentados a uma reserva existente usam a sequência ainda disponível. Saves v2 sem essa posição preservam todos os resultados já gravados e iniciam uma sequência determinística para reservas acrescentadas.
- Gravar revelação, contagem e novidade na mesma operação, antes da animação. Guardar a primeira cópia lida de um save v2 como `.pre-v3`. Importar descobertas legadas somente de slots já abertos com raridade conhecida. Preservar heróis de raridade legada na reserva.
- Ao interromper a aplicação em combate, retomar a reserva e o elenco já resolvidos com a mesma seed. O relógio, as baixas e as recompensas parciais da tentativa são reiniciados. Abandono pelo menu de pausa segue a regra existente.
- Mostrar atributos da variante e atributos efetivos na ficha, além do cooldown resolvido e da origem na matriz atual. O atalho da coleção centraliza um nó revelado da trilha ou seu ancestral revelado.


## 10/12/2026 — Ajustes de reposicionamento e patrulha

- Validar o drop contra a base física de 102 × 30 px, usando o raio circular do herói. A parte alta do sprite pode ser atravessada pelo cursor durante o drop. O mesmo validador alimenta a prévia e a confirmação.
- Sortear cada intervalo de patrulha entre 65% e 145% do intervalo da classe. Usar 260 px como raio inicial de patrulha e 65% desse raio como destino de retorno. O retorno só ocorre sem alvo. O raio de patrulha respeita a configuração máxima da arena.
- Usar barra inimiga de 18 × 2 px em vermelho fixo apenas enquanto o inimigo estiver ferido. O Hero Lab continua subordinando a barra ao seu controle de HP.
