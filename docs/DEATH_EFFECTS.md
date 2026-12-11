# Death Effects 1.0

A unidade sai do combate no quadro em que seu HP chega a zero. A arena preserva apenas o quadro a ser renderizado pelo efeito. Barras, seleção e marca de raridade saem com a unidade. A baixa e o drop são processados uma vez por ID. O drop já está em andamento enquanto o inimigo escurece.

## Parâmetros

| Efeito | Configuração inicial |
| --- | --- |
| Herói | 0,10 s de Faint, 0,12 s de dessaturação, 1,00 s de dissolução e 0,18 s para encerrar as cinzas |
| Cinzas | 26 partículas quadradas por herói. O valor 0 desativa as partículas e preserva a dissolução |
| Inimigo comum | 0,06 s para escurecer até 48% do brilho inicial, seguidos de 0,24 s de fade |

Os parâmetros de dissolução e fade ficam no nó `DeathEffects` da arena. O perfil da classe define a duração inicial de Faint. A camada captura transformações, flips e a textura do quadro em um `Sprite2D` temporário. O shader do herói usa as coordenadas do quadro para dissolver pixels de cima para baixo, inclusive com atlas ou espelhamento. Cada dissolução tem seu próprio material. O fade comum usa a modulação nativa. Se a unidade tiver um nó `Shadow`, a sombra acompanha a opacidade. [Componente](../scripts/combat/death_effects.gd) · [Arena](../scenes/arena.tscn)

O chefe segue a remoção imediata. A pausa congela os tweens durante a run, e o desfecho encerra os efeitos. A troca de arena libera os nós temporários e seus tweens. A expiração e a remoção de invocações pelo invocador mantêm a saída imediata com o comportamento de habilidades existente.

## Validação

`python tools/validate.py --test-input` passou nas 17 etapas, incluindo `GODOT_SMOKE_OK`. O teste de efeitos cobre o quadro congelado em sprites de tamanhos distintos, atlas, região com spritesheet e quadro de `AnimatedSprite2D`, além de flips, parâmetros independentes por herói, sombra, ausência de nós órfãos e descarte durante pausa, resultado e troca de arena. Os testes de combate verificam as condições de vitória e derrota e o comportamento de projéteis. [Teste de efeitos](../tests/death_effects.gd)

A inspeção gráfica em 1280 × 720 confirmou o cinza do herói, a erosão por cima, as partículas, o fade do inimigo e a retirada das barras da unidade derrotada. O playtest gráfico B04 passou pela loja, preparação, combate e resultados. A seed 704 perdeu com 32 cristais. As seeds 21 e 88 venceram com 52 e 47 cristais.

## Carga de mortes simultâneas

Amostra em Godot 4.7.2 Compatibility, Radeon RX 580, 1280 × 720, VSync desligado e passo simulado de 1/60 s. Cada lote usa a mesma distribuição de inimigos e a mesma seed nos quatro cenários. A coluna da baixa mede a chamada síncrona que processa o lote inteiro. O tempo e o pico de quadro são medições após a baixa inicial. O FPS é o inverso do tempo médio nessa janela curta e representa vazão do teste. Os nós temporários são medidos após a liberação das unidades derrotadas.

Na raiz do projeto, execute o Godot do Studio com `--path . --resolution 1280x720 --fixed-fps 60 --disable-vsync --script res://tests/death_effects.gd` para registrar os tempos. Acrescente `-- --death-capture <diretório-existente>` para gravar os quatro quadros de inspeção.

| Mortes | Fade | Cristais | Baixa (ms) | Quadro médio (ms) | Pico (ms) | FPS | Nós temporários |
| ---: | :---: | :---: | ---: | ---: | ---: | ---: | ---: |
| 100 | — | — | 1,10 | 0,67 | 1,15 | 1488 | 0 |
| 100 | ✓ | — | 3,80 | 1,09 | 1,88 | 922 | 100 |
| 100 | — | ✓ | 3,58 | 0,73 | 0,94 | 1374 | 114 |
| 100 | ✓ | ✓ | 5,70 | 0,96 | 1,27 | 1042 | 214 |
| 300 | — | — | 3,58 | 0,50 | 0,79 | 2012 | 0 |
| 300 | ✓ | — | 16,86 | 1,19 | 2,15 | 839 | 300 |
| 300 | — | ✓ | 15,09 | 1,30 | 1,76 | 767 | 332 |
| 300 | ✓ | ✓ | 19,06 | 1,94 | 2,76 | 515 | 632 |
| 500 | — | — | 6,95 | 0,61 | 0,76 | 1647 | 0 |
| 500 | ✓ | — | 24,89 | 1,72 | 3,17 | 581 | 500 |
| 500 | — | ✓ | 19,63 | 1,95 | 2,81 | 514 | 558 |
| 500 | ✓ | ✓ | 29,74 | 3,34 | 4,62 | 299 | 1058 |

O pico de criação do lote de 500 com fade e cristais ultrapassou os 16,7 ms de um quadro a 60 Hz. A amostra mede cenários forçados e tem variação entre execuções. Próxima tarefa após o aceite visual. Medir a frequência de lotes grandes no Survival antes de decidir por uma otimização.

As referências externas estavam inacessíveis no ambiente de validação. A especificação fornecida e as regras locais de cristais foram usadas nesta entrega. [Game design oficial](https://codex-game-studio.vercel.app/ashen-souls/#morte) · [Cristais](CRYSTAL_COLLECTION.md)
