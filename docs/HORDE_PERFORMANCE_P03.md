# P03 · Movimento bloqueado

Registro histórico. Os comandos, controles e perfis experimentais descritos abaixo correspondem ao runtime anterior. [Cenários atuais](HERO_LAB.md#performance)


A P03 identifica três condições de locomoção nos inimigos comuns. Em movimento, ela avalia o deslocamento das chamadas existentes. Depois de três tentativas com pouco deslocamento, o inimigo espera por uma nova tentativa, com primeira espera distribuída pelo ID e intervalo de 150 ms nas seguintes. Cada tentativa usa apenas o delta do tick atual. A lógica de ataque em alcance continua saindo antes da locomoção.

O limiar é o menor entre 0,1 unidade e 25% do passo solicitado. Mudança de alvo, saída de alcance, imobilização e deslocamento externo reiniciam a espera quando aplicável. Os parâmetros são compartilhados pela cena do inimigo. O experimento fica desativado por padrão na arena e no Hero Lab. O chefe continua no fluxo anterior.

## Validação manual

No Godot, abra **Hero Lab → Performance → Cerco à torre**. Escolha **200** ou **500**, use **8 segundos** e deixe **P02** desmarcada. Compare a mesma seed com **P03 — Blocked Movement Optimization** ligada e desligada. O relatório usa a coleta existente do Lab. Para validar a recuperação, use **Combate completo** com P03 ligada e observe se os inimigos atrás de uma baixa ocupam o espaço e voltam a atacar em alcance. Confira também reposicionamento de heróis, knockback e retomada após imobilização. O aceite visual, esses casos de combate e a aprovação da mudança nas partidas seguem pendentes.

## Medições rápidas

Godot 4.7.2 Compatibility, RX 580, 1920 × 1080, seed 704 e P02 desligada. Quatro execuções, cada uma com 20 s de aquecimento e 8 s de medição. Chamadas contam invocações de `move_and_collide`, incluindo o deslizamento. Tentativas com pouco deslocamento usam o limiar da P03 nos dois modos. As contagens são normalizadas pelo tempo simulado para comparar casos em que a simulação fica atrás do relógio real. Física e processamento usam a mediana das amostras nativas. O tempo exclusivo de scripts ficou indisponível sem uma sessão adicional de Profiler.

| Vivos | P03 | FPS médio | P95/P99 (ms) | Física/processamento (ms) | Chamadas/s simulado | Pouco deslocamento/s simulado | Bloqueados | Atacando a torre |
| ---: | --- | ---: | --- | --- | ---: | ---: | --- | --- |
| 200 | Desligada | 10,73 | 120,3 / 135,0 | 17,51 / 32,24 | 20.927 | 9.147 | — | 25–26 |
| 200 | Ligada | 19,48 | 59,9 / 65,8 | 10,45 / 32,91 | 2.830 | 1.310 | 173–176 | 24 |
| 500 | Desligada | 3,72 | 331,7 / 348,0 | 45,31 / 33,82 | 56.758 | 24.642 | — | 27 |
| 500 | Ligada | 7,19 | 171,6 / 180,5 | 24,13 / 33,46 | 7.641 | 3.486 | 458–470 | 24–26 |

A redução foi de cerca de 86% nas chamadas de movimento por segundo simulado nas duas lotações. A amostra de 500 avançou 4,00 s de simulação sem P03 e 7,47 s com P03. Os pares de colisão continuaram presentes e os atacantes variaram ligeiramente. A formação e a reação à abertura de espaço precisam de playtest. A amostra curta serve para avaliar o ganho isolado, e o desempenho a 500 ainda está abaixo de 60 FPS.

Próxima etapa recomendada. Validar a fila e a retomada no editor antes de considerar a adoção da P03. A decisão sobre P04 depende de evidência de custo espacial no cenário restante.
