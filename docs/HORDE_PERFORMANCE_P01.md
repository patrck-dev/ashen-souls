# Desempenho da horda · P01

Registro histórico. Os comandos, controles e perfis experimentais descritos abaixo correspondem ao runtime anterior. [Cenários atuais](HERO_LAB.md#performance)


Plano oficial consultado na revisão do arquivo `9ba77aa5dd4ec8061c82bb8637a956b959c171cd`. P01 implementada e validada localmente. O responsável dispensou a execução de 15 minutos após observar cerca de 5 FPS logo no início do cerco com 500 inimigos e autorizou a etapa seguinte. [Horde Simulation & Performance Plan 1.0](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/horde-performance-plan.md)

## Reprodução

1. Abra a sessão de desenvolvimento e entre no **Hero Lab → Performance**. Para repetir a baseline, use uma sessão recém-aberta, seed 704 e as opções visuais padrão. Mantenha a janela e os controles estáveis até o relatório. Se o jogo ficar impraticável, use **Encerrar e exportar** para guardar o trecho já medido com `completed: false`. **F3** alterna o FPS e **F4** alterna a inspeção de IA na partida.
2. **Espalhados** usa inimigos estacionários em posições distintas, com IA ativa e sem heróis ou ataque da torre. **Cerco à torre** parte das mesmas posições e deixa os inimigos avançarem. Ambos têm 20 s de aquecimento real, com quadros e monitores separados nos campos de aquecimento do JSON. **Combate completo** mede a partir do início com Knight, Archer, Cleric, Firemage e Paladin Common, ataque da torre, básicos, primeira carga de habilidade cheia e projéteis, baixas e cristais. Registre o intervalo de vivos porque o combate reduz a horda. Os três cenários usam torre invulnerável, Goblin/Skeleton/Zombie de catálogo, velocidade 1× e ondas desligadas.
3. Abra o JSON `hero-lab-performance-*.json` indicado no fim da coleta. `frames` agrega os intervalos monotônicos dos quadros reais, com média por quadros/tempo, pico exato e percentis em classes de 0,1 ms. Um percentil na classe de estouro acima de 1 s aparece como `null`. `native_samples` registra os monitores a cada 5 s e no fim. `windows` agrega janelas de 30 s. Tempos de processo e física podem se sobrepor. Draw calls e memória de vídeo não medem duração de GPU. Em headless, os dois campos de renderização ficam indisponíveis. [Monitores da Godot](https://docs.godotengine.org/en/stable/classes/class_performance.html)
4. Para atribuição por função, rode pelo editor e use **Debugger → Profiler → Start**. Compare **Self** e **Inclusive** durante aproximação e cerco. Observe `ArenaCombat.advance`, `CombatEnemy.advance`, `CombatUnit._move_on_ground`, `HeroSkills.advance_pools` e `SkillVisuals._draw` em **Profiler**, os pares em **Monitors** e o tempo em **Visual Profiler** quando o renderer o oferecer. Meça o baseline separadamente com o Profiler fechado. [Profiler da Godot](https://docs.godotengine.org/en/stable/tutorials/scripting/debug/the_profiler.html)

O executor local usa o mesmo Hero Lab e aceita uma sequência de casos sem abrir o editor ou carregar o progresso. Exemplo em PowerShell na raiz do jogo:

```powershell
$studio = Resolve-Path (Get-Content .studio-path)
$godot = (Get-Content "$studio/config/tools.local.json" | ConvertFrom-Json).godot
& $godot --path . --script res://tests/horde_performance.gd -- 'espalhados,200,60' 'cerco,200,60' 'combate,200,60'
& $godot --path . --script res://tests/horde_performance.gd -- 'cerco,200,60,sem-inimigo-inimigo' 'cerco,200,60,sem-sprites-inimigos' 'cerco,200,60,sem-avanco'
& $godot --path . --script res://tests/horde_performance.gd -- 'cerco,200,300' 'cerco,500,900'
```

As opções de isolamento afetam só os inimigos daquele teste. Na P01, o isolamento sem colisão mútua limpava exclusivamente o bit 2 da máscara. O padrão mantém a colisão mútua. `sem-inimigo-inimigo` ativa a máscara experimental da [P02](HORDE_PERFORMANCE_P02.md). `sem-sprites-inimigos` esconde os `Sprite2D` da horda e mantém sua simulação e a passagem de desenho da HUD de combate. `sem-avanco` torna os inimigos estacionários ao fim do aquecimento, mantendo a aglomeração, as máscaras e os ataques em alcance. Iniciar outro cenário descarta a arena anterior.

## Auditoria

| Sistema | Observação na implementação |
| --- | --- |
| Corpos e máscaras | Inimigos `CharacterBody2D` com círculo de raio 7 px, layer 2/mask 7. Consultam torre, inimigos e heróis. A torre é `StaticBody2D` na layer 1 com mask 0. Heróis usam layer 4/mask 3. Inimigos das ondas ficam em 0/0 durante a aproximação e recuperam as máscaras ao entrar. Os presets adicionam diretamente as unidades de combate. |
| Movimento | `advance` já retorna ao entrar no alcance. `_move_on_ground` já retorna antes da física se o vetor solicitado for zero. Fora do alcance, uma colisão pode provocar uma segunda chamada a `move_and_collide` para deslizar mesmo quando a unidade acaba sem deslocamento visível. A contagem de atacantes ajuda a separar quem alcançou a torre de quem ainda pressiona a fila. |
| Alvos e áreas | Inimigos retêm o herói válido e percorrem a lista de heróis em cada tick sem foco. No cerco sem heróis a lista é vazia. Heróis buscam inimigos quando perdem o alvo. Alcance e áreas usam distância/posição sobre listas, inclusive ordenação em algumas skills. A detecção usa geometria em GDScript, sem `Area2D` para cada inimigo. |
| Trabalho repetido | O controlador duplica as listas de unidades para permitir remoção durante a iteração, atualiza status em todos e percorre os inimigos para atualizar vulnerabilidade mesmo com zero poças de corrosão. O custo de cada trecho precisa ser medido antes de decidir uma mudança. |
| Dano à torre invulnerável | Os ataques continuam atualizando a recarga. `take_damage` retorna antes de alterar HP ou emitir `resolved`, `changed`, `nonfatal_damage` ou `depleted`. O ataque inimigo direto não cria projétil. |
| Ciclo de vida | A baixa remove o inimigo da lista ativa e desativa o corpo, com liberação enfileirada. Projéteis, cristais, efeitos e tweens têm caminhos de expiração. O Lab retém os últimos 180 eventos e as fichas de todas as unidades daquela arena até o reset. Isso pode elevar a memória num teste com ondas e baixas contínuas. |
| Renderização | `SkillVisuals` pede redraw a cada passo e percorre as listas mesmo sem sobreposições de debug ativas. Os sprites usam escala 1× e filtro Linear. Draw calls e o teste com sprites ocultos ajudam a medir o peso visual. |

## Ambiente da baseline

Godot 4.7.2 oficial, Windows 10.0.26300, Intel Core i7-8700 com 12 threads, 31,92 GiB de RAM e Radeon RX 580. OpenGL 3.3 Compatibility, janela fullscreen de 1920 × 1080, VSync ativo, sem cap adicional, física a 60 ticks/s. Runtime de desenvolvimento iniciado por CLI, sem Profiler durante as medições. Revisão Git base `1816ceb` com alterações locais do projeto já presentes, mais P01. Seed 704. Os três inimigos usam 2 HP, dano 1, alcance 32 px, velocidade 40 px/s e intervalo de 1,5 s. Raios de detecção de 140, 120 e 100 px para Goblin, Skeleton e Zombie, respectivamente.

## Medições do cerco inicial e dos isolamentos

| Edição do cenário | Vivos | Tempo real | FPS médio | P95/P99/pico (ms) | Física mediana (ms) | Pares 2D mediana | Draw calls mediana |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: |
| Padrão | 200 | 60 s | 11,28 | 137,5 / 157,7 / 183,6 | 18,01 | 406 | 216 |
| Sem colisão inimigo × inimigo | 200 | 60 s | 24,68 | 46,9 / 53,5 / 60,8 | 7,36 | 0 | 230 |
| Sem sprites inimigos | 200 | 60 s | 16,01 | 72,1 / 81,0 / 94,8 | 13,01 | 404 | 78 |

A mudança de máscara foi o isolamento com maior efeito nesta rodada. Também mudou a distribuição da horda: de 25–27 para 200 inimigos em alcance, reduzindo o número de unidades que ainda tentavam avançar. Os pares 2D não atribuem sozinhos quanto tempo foi gasto em cada consulta cinemática. Ocultar sprites reduziu draw calls com a fila essencialmente intacta.

A primeira linha coincidiu em parte com testes headless da suíte. As repetições sem esse concorrente servem de referência para caracterizar a variabilidade.

No playtest informado pelo responsável do projeto, o contador chegou a cerca de **4 FPS pouco após o início** do teste de 15 minutos. A observação fica separada das medições automatizadas. A contagem escolhida e a série temporal desse playtest ainda precisam do JSON correspondente.

| Edição complementar | Vivos | Tempo real | FPS médio | P95/P99/pico (ms) | Física mediana (ms) | Pares 2D mediana | Draw calls mediana |
| --- | ---: | ---: | ---: | --- | ---: | ---: | ---: |
| Padrão prolongado | 200 | 300 s | 14,03 | 96,7 / 120,6 / 179,1 | 15,42 | 407 | 212 |
| Sem avanço após o aquecimento | 200 | 60 s | 24,70 | 45,3 / 49,4 / 60,5 | 7,29 | 406 | 215 |

O controle sem avanço preservou 406 pares 2D, 25 atacantes e 215 draw calls medianos. A queda de tempo de física com densidade e máscaras preservadas aponta para o custo das tentativas de locomover os corpos bloqueados. O teste de máscara inclui esse efeito porque todos os inimigos passam a alcançar a torre. As duas intervenções são diagnósticas e não se aplicam às partidas.

No cerco de cinco minutos, as janelas de 30 s ficaram entre 12,7 e 15,0 FPS. Nós permaneceram em 1.314, objetos em 3.838, registros de unidade em 200 e órfãos, projéteis, efeitos, cristais e eventos em zero. A memória estática passou de 55,68 para 55,82 MiB e a memória de vídeo ficou em 33,22 MiB. Esse recorte não mostrou queda sustentada nem crescimento relevante de objetos de gameplay.

A execução prolongada de 500 no terminal foi interrompida antes do relatório integral. Em seguida, o teste foi iniciado pela aba Performance do Godot em 1280 × 720, onde o painel confirmou 500 vivos. O operador dispensou completar os 15 minutos. A interrupção do controle do editor impediu a exportação parcial dessa execução. Os números dessa observação não foram incorporados às médias automatizadas.

A próxima intervenção selecionada foi a P02. Os controles de máscara e de movimento mostram que vale reduzir o custo da pressão entre comuns. A legibilidade e o número de inimigos que passam a alcançar a torre fazem parte do aceite. [Resultado da P02](HORDE_PERFORMANCE_P02.md)

## Profiler nativo

A captura dedicada usou `-d --profiling` com 200 inimigos, máscara padrão e torre invulnerável, separada das médias de desempenho. Em seis quadros já aglomerados, `CombatUnit._move_on_ground` somou de 36,5 a 48,5 ms inclusivos por quadro capturado, com cerca de 1.400 chamadas e até oito ticks de física no mesmo quadro. `SkillVisuals._draw_unit` somou de 19,9 a 28,8 ms inclusivos. `HeroSkills.advance_pools` ficou entre 5,4 e 7,5 ms, e `CombatEnemy._detect_hero` entre 1,1 e 1,9 ms neste cenário sem heróis. Tempos inclusivos podem conter trabalho de rotinas chamadas. O Profiler adicionou overhead e estes valores servem para atribuição de custo. O tempo de GPU ficou indisponível nesta coleta.

A matriz gráfica verificou o overlay na run e no Hero Lab em 14 tamanhos de cliente, incluindo 1280 × 720, 1920 × 1080 e 2560 × 1080. O teste alternou F3, verificou a pausa e confirmou uma única instância após recriar o Lab. As capturas da matriz usam simulação acelerada e servem para conferir a interface.

## Combate com a configuração padrão

A primeira carga cheia do preset confirmou habilidades durante a janela em que os heróis ainda estavam vivos. Em 20 s, o cenário de 100 começou com 100 vivos, terminou com 56 e registrou 8 skills e 25,07 FPS de média (P95/P99 de 45,7/49,5 ms). O de 500 começou com 500 vivos, terminou com 474 e registrou 5 skills e 4,68 FPS de média (P95/P99 de 263,0/285,3 ms). Ambos tiveram projéteis ou efeitos amostrados e cristais ativos. Os sobreviventes continuaram o cerco após a queda da equipe.
