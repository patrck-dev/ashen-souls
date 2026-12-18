# Contexto de continuidade

O Sanctuary usa a loja superior de oito ofertas por página e a formação Idle no salão. A compra revela e persiste o herói na hora. O reroll gratuito preserva contratos comprados e a Arena recebe a mesma formação exibida no Lobby. [Decisão do redesign](DECISIONS.md#17122026--lobby-de-recrutamento-do-sanctuary)

O F5 abre a Splash Screen oficial e segue para o Sanctuary, com loading quando a preparação do Lobby ainda está em andamento. As cinco abas ficam preparadas durante a navegação. Batalhar encerra o Lobby e o retorno da Arena monta as abas com a progressão atualizada. A alteração aguarda aceite manual pelo F5. [Decisão do ciclo de vida](DECISIONS.md#17122026--ciclo-de-vida-do-lobby-e-da-arena)

As áreas circulares de combate no chão têm projeção elíptica compartilhada pela partida e pelo Hero Lab. O Inspector de `res://data/ground_area_settings.tres` controla `ground_area_y_ratio`, com padrão 0,5. A próxima tarefa é o aceite manual pelo F5 com os contornos do F6. [Roteiro do laboratório](HERO_LAB.md#áreas-elípticas)

**Atualizado em 11/12/2026.** Ashen Souls combina defesa de torre, auto battler, abertura de pacotes e reposicionamento tático em pixel art. O Santuário reúne a loja e a navegação de progressão antes da arena. A confirmação da equipe e o combate compartilham a mesma instância da arena. As 14 classes executam um ataque básico e uma habilidade especial periódica, ambos automáticos, tanto nas runs quanto no Hero Lab. [Catálogo técnico](HERO_SKILLS.md) · [Guia do Hero Lab](HERO_LAB.md)

O Lightweight Enemy System atende todos os inimigos comuns da partida e do Hero Lab. Colisão mútua, Congestion-Aware Movement e caminhada Original são o padrão em **Batalhar** e no Survival. [Consolidação E11](TASKS.md#enemy-system-20--e11)

Guardian é a classe Tier 2 de Heavy Swing e Shield Bash. A demonstração do Cleric usa a cura no próprio herói. [Validação da revisão](guardian-cleric-qa/RESULTADOS.md)

## Fontes de verdade

A especificação [Sanctuary, UI & Recruitment 1.0](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/sanctuary-ui-recruitment.md) rege interface, navegação e recrutamento. As demais regras do protótipo vêm da Prototype Specification. Ordem, dependências e entregas vêm do plano. O Master GDD dá contexto de produto e o manual orienta o uso do Studio. Consulte os quatro documentos em [Game Design](GAME_DESIGN.md), o [roadmap e os critérios P01–P11](TASKS.md) e as [decisões do projeto](DECISIONS.md).

## Cartas roguelike

O F5 abre a versão com resolução automática de todas as cartas. A aba **Roguelike Cards** do Hero Lab testa as 13 ativas com o mesmo executor da partida, valores efetivos e toggle dos VFX geométricos. [Parâmetros e validação](ROGUELIKE_CARDS_UI.md)

## Desempenho da horda

A P01 adiciona o contador **F3** à arena e presets de desempenho ao Hero Lab. O painel de IA usa **F4**. O [relatório P01](HORDE_PERFORMANCE_P01.md) acompanha a baseline, a auditoria e a próxima intervenção condicionada ao aceite.

## Estado e arquitetura

A Etapa 01 instanciou o Starter Kit em `C:/GameDev/projects/ashen-souls`. O repositório local usa `main` e o arquivo `.studio-path` aponta para `../../studio`. Use o `config/tools.local.json` do Studio para localizar os executáveis. A configuração vigente usa Godot 4.7.2 Compatibility, referência 1280 × 720, escala fracionária com extensão por aspecto, filtro Linear global e preset Windows x64. O jogo abre em Borderless Fullscreen na resolução do monitor até o jogador confirmar outra preferência em Settings. Em 09/12, o Git local estava sem commits e sem remoto configurado.

A cena inicial oficial é `scenes/sanctuary.tscn`. A cena histórica `scenes/session.tscn` mantém o fluxo anterior. `ShopStock` controla moedas, capacidade, ofertas e reservas. `GameSession` fixa resultados do sorteio por slot de reserva, salva cada revelação e credita a maestria uma vez no encerramento normal. O painel de recrutamento abre pacotes em sequência sobre a arena congelada. Batalhar usa essa mesma arena e instancia uma unidade por pacote. `HeroCollection` registra pares de classe e raridade, total de recrutamentos e novidades. O save v3 preserva o caminho do arquivo v2 e guarda a primeira cópia migrada em `.pre-v3`. A política de interrupção de combate restaura a reserva já paga e revelada para recomeçar a tentativa. Consulte as [evidências e instruções](sanctuary-qa/RESULTADOS.md).

`scenes/arena.tscn` mantém a câmera na base da torre, com terreno que se estende pelo viewport. `scripts/arena.gd` calcula os limites de câmera e spawn em coordenadas de mundo. A área de reposicionamento 1280 × 720 é fixa. A expansão do enquadramento prolonga a rota de aproximação dos novos spawns à velocidade normal. **F2** abre os dados de inspeção. A prévia segue em `scenes/sprite_preview.tscn` e a demonstração do Starter Kit em `scenes/main.tscn`. `tools/validate.py` inclui a [matriz de viewport adaptativo](ADAPTIVE_VIEWPORT.md).

O combate roda em `scripts/combat/arena_combat.gd`. O controlador atualiza a simulação na física e instancia inimigos e heróis a partir de recursos em `data/`. Cada herói detecta inimigos a partir da posição atual e mantém o foco enquanto o alvo estiver válido. Sem alvo, patrulha em trechos curtos com intervalos sorteados por herói e retorna à faixa intermediária ao alcançar o raio de patrulha. Perseguição e drop manual usam o limite compartilhado da arena. Torre e unidades compartilham o componente de vida e os disparos usam o componente compartilhado de projétil. Os sinais `enemy_defeated` e `hero_defeated` entregam o ID da unidade removida, e `run_finished` entrega as estatísticas finais à sessão. O laboratório instancia a mesma arena, com relógio e métricas próprios e sem persistência de progresso.

Os comuns leves compartilham detecção de 120 px a 5 Hz, mantêm o alvo enquanto ele estiver válido e usam o quadro Dead no Ashen Fade. `CombatBoss` responde pelo chefe provisório. A cena legada `enemy.tscn` usa esse mesmo script. **F4** desenha os raios e as linhas para os alvos na arena.

`scripts/combat/hero_drag.gd` captura o mouse e mostra a prévia. O controlador de combate valida o destino e aplica o cooldown global de 5 s. `RunProgress` registra baixas, cristais absorvidos e pontos ponderados. `CrystalCollection` sorteia um cristal por baixa pelo nível registrado no spawn e move o cristal até a porta da torre. [Regras e parâmetros](CRYSTAL_COLLECTION.md). O chefe provisório usa o Skeleton tingido.

Os 14 heróis usam quadros de atlas em `Sprite2D`, com Idle, Run, básico, skill, Hit e Faint. O deslocamento horizontal governa a orientação, preservada em repouso e movimento puramente vertical. A morte invalida a unidade e registra a baixa no mesmo quadro. A camada visual dissolve o Faint dos heróis e aplica fade no último quadro dos inimigos comuns. [Hero Animation System 1.1](HERO_ANIMATIONS.md) · [Death Effects 1.0](DEATH_EFFECTS.md)

O [catálogo de maestria](../data/mastery/tree.tres) define os 89 nós da Mastery Tree 2.0. Um perfil novo vê Reservas I e duas ofertas Common. O catálogo valida o grafo e a geometria. `MasteryProgress` determina a revelação e calcula efeitos a partir das melhorias adquiridas. `ShopStock` deriva capacidade e desbloqueios preservando reservas do ciclo. `ProgressSave` grava o save local versionado. Consulte o [guia de maestria](MASTERY.md) para comportamento de saída e recuperação.

## Ajustes finais

A01–A03 estão concluídas. `data/packs/{common,rare,epic}.tres` define a matriz por classe e raridade. `PackPool` sorteia tier, classe elegível e raridade autorizada separadamente. O save mantém a identidade de pacotes legados já abertos. Rare e Epic são tipos de pacote. Raridade individual aplica +0/+1/+2 de HP e ATK no protótipo. O recrutamento mostra os atributos com os bônus da próxima run.

## Testar no editor

A torre usa sete quadros de `tower_idle.png` a 8 quadros/s. Ao chegar a zero de vida, troca para `tower_destroyed.png` e o combate para. A derrota e suas estatísticas aparecem após 1 s em tempo real. O playtest renderizado do Santuário confirmou as ruínas e a apresentação do resultado. Na suíte completa, a próxima tarefa de validação é corrigir o enquadramento de um rótulo do Hero Lab na matriz de viewport adaptativo.

Pressione **F5**, reserve um pacote e use **Ir para a arena**. Abra os pacotes, use **Batalhar** e confira a reposição de moedas e a Coleção no retorno. Na árvore, arraste o fundo, use a rodinha para ajustar o zoom e passe o mouse sobre um nó para ver os detalhes. Clique em um nó disponível para comprá-lo. Consulte o [registro de fechamento](TASKS.md#fechamento-a03) e o [guia de maestria](MASTERY.md).

O histórico da v0.1 chega à Etapa 09. A Etapa 10 continua registrada como pendente de aceite e build. A seed 88 venceu e a 704 perdeu nas simulações da configuração histórica. Consulte o [registro de balanceamento](TASKS.md#validação-da-etapa-09).

Durante o combate, **Esc** abre a pausa. **Resume** ou **Esc** retoma a run. **Sair** encerra a tentativa, renova moedas e ofertas e volta à loja sem creditar cristais. Próxima conferência manual no F5: pausar, retomar e sair em 1600 × 900.

## Hero Masteries 2.0

A Mastery Tree 2.0 soma 89 nós. Após Dano dos heróis, as 14 classes recebem trilhas de quatro compras. A arena normal e o Hero Lab resolvem os mesmos parâmetros efetivos. [Resultados e reprodução](hero-masteries-qa/RESULTADOS.md)
