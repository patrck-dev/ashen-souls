# Crystal Drop & Collection System 1.1

Cada baixa válida derruba exatamente um cristal. Um único sorteio escolhe entre branco, azul, rosa e amarelo pelo nível do inimigo no spawn. O branco vale 1 ponto, o azul 2, o rosa 3 e o amarelo 5. A tabela oficial cobre dez níveis. A run do protótipo usa as duas hordas e a fase do chefe. [Especificação oficial 1.1](https://codex-game-studio.vercel.app/ashen-souls/crystal-system.html)

| Nível no spawn | Branco | Azul | Rosa | Amarelo |
| --- | ---: | ---: | ---: | ---: |
| 1 | 90,8% | 8% | 1% | 0,2% |
| 2 | 84,5% | 12% | 3% | 0,5% |
| 3 | 78% | 16% | 5% | 1% |
| 4 | 74,5% | 18% | 6% | 1,5% |
| 5 | 71% | 20% | 7% | 2% |
| 6 | 66,5% | 22% | 9% | 2,5% |
| 7 | 63% | 24% | 10% | 3% |
| 8 | 58% | 26% | 12% | 4% |
| 9 | 53% | 28% | 14% | 5% |
| 10 | 49% | 30% | 15% | 6% |

## Fluxo da run

`ArenaCombat` registra uma baixa por ID e delega o drop a `CrystalCollection`. O chefe segue a tabela do nível 3. Os drops têm seu próprio gerador com seed da run, separado do sorteio de inimigos. A mesma camada roda na sessão principal e no modo Survival do Hero Lab.

O cristal percorre `DROP → GROUND → COLLECTING → ABSORBED` em coordenadas de mundo. O salto parte do local da morte e tem dispersão lateral. O voo começa a 1 s do drop em tempo simulado, incluindo a duração da queda. O deslocamento acelera com interpolação quadrática até o `CrystalCollectPoint` da torre. Na chegada, o cristal é creditado e removido. A camada desenha o encolhimento e o brilho na porta. Os sprites disponíveis em `assets/runtime/crystal/` são exibidos em escala nativa de 16 × 16.

`RunProgress` armazena quantidade coletada e pontos ponderados. O HUD e os marcos de dificuldade usam os pontos, com nível 2 aos 20 e fase do chefe aos 50. Em vitória ou derrota, o combate resolve o desfecho e fixa o nível alcançado antes de absorver imediatamente os cristais pendentes. A sessão grava os pontos no saldo de maestria uma vez e repõe as moedas pelas regras existentes. A saída pelo menu de pausa segue a política de abandono da sessão. Uma nova arena começa com camada de coleta e progresso próprios.

## Parâmetros

Edite os valores e as probabilidades em [drop.tres](../data/crystals/drop.tres). As linhas de `color_chances` usam a ordem azul, rosa e amarelo em frações de 0 a 1. Cada linha deve somar no máximo 1. O sorteio percorre os intervalos acumulados dessas três cores e usa o complemento até 1 para o branco. O ponto de chegada é ajustável em [tower.tscn](../scenes/tower.tscn).

| Parâmetro | Valor inicial |
| --- | ---: |
| Queda | 0,30 s |
| Altura do salto | 14 px |
| Dispersão horizontal | 10 px por lado |
| Início da coleta desde a criação | 1,00 s |
| Velocidade de referência para calcular a duração do voo | 650 px/s |
| Duração mínima e máxima do voo | 0,18 s e 0,65 s |
| Rastros simultâneos | 24 |
| Brilho na porta | 0,12 s, com um brilho por cor |

## Validação

`python tools/validate.py --test-input` inclui [crystals.gd](../tests/crystals.gd). O teste confere a tabela e simula 100 mil sorteios por nível. Na arena, verifica as quatro cores, o salto, o instante de coleta, a aceleração, a chegada à porta e o uso do nível no spawn. O lote de 100 baixas distribui os inimigos pelos dez níveis da tabela e repete a notificação de morte antes de conferir os 100 drops e o crédito. Os testes de progressão e sessão também exercitam vitória, empate no mesmo tick, reconciliação de drops pendentes em derrota, crédito ponderado e troca de arena.

Os 18 estágios passaram, incluindo `GODOT_SMOKE_OK`. O lote de validação gerou 65 brancos, 25 azuis, 7 rosas e 3 amarelos, totalizando 100 cristais e 151 pontos. A inspeção gráfica cobriu 1280 × 720, 1024 × 768 e 1600 × 675. No ciclo gráfico B04, a seed 704 terminou em derrota com 30 cristais. As seeds 21 e 88 venceram com 47 e 46 cristais, respectivamente.
