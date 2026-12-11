# Roadmap do protótipo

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

**Controle de playtest.** A HUD do combate no Godot oferece velocidade 1×, 2× e 4×. A frequência física acompanha o multiplicador para preservar a duração lógica de cada tick. O seletor volta a 1× no fim ou ao sair da arena. `tests/run_speed.gd` valida o avanço do relógio, a prioridade do botão sobre o arraste e a restauração das configurações. Se usar também o seletor de velocidade do editor, os multiplicadores se combinam. [Documentação do Game bar do Godot](https://docs.godotengine.org/en/4.7/tutorials/editor/game_embedding.html)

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
