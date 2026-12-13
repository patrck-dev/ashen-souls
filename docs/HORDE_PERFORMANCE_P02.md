# Desempenho da horda · P02

Registro histórico. Os comandos, controles e perfis experimentais descritos abaixo correspondem ao runtime anterior. [Cenários atuais](HERO_LAB.md#performance)


Autorizada após o playtest em que o contador chegou a cerca de 5 FPS com 500 inimigos no Hero Lab. A [P01](HORDE_PERFORMANCE_P01.md) registrou a comparação de máscaras, sprites e avanço com 200 inimigos.

## Decisão de playtest

A P02 fica como controle experimental do Hero Lab. A partida real preserva a colisão mútua. Sem essa colisão, 500 inimigos passaram a alcançar a torre no mesmo cerco em que antes só 27 atacavam simultaneamente. A horda perdeu separação visual e se concentrou em um anel. A mudança aumentou o FPS, mas a distribuição e a pressão de ataque precisam de aceite antes de virar padrão.

## Matriz de colisão no experimento

| Corpo | Layer | Máscara |
| --- | ---: | --- |
| Torre | 1 | Nenhuma |
| Inimigo comum | 2 | Torre, heróis, chefe |
| Herói | 3 | Torre, inimigos comuns, chefe |
| Chefe | 4 | Torre, inimigos comuns, heróis, chefe |

A separação do chefe em uma layer própria mantém o bloqueio existente em ambos os sentidos. A arena configura a máscara antes da aproximação fora de câmera. A entrada restaura a layer e a máscara do tipo. Ataques, targeting, áreas e projéteis continuam usando a geometria e regras de combate existentes.

## Reprodução

No Godot, abra **Opções → Hero Lab**. Use as setas do painel lateral para revelar **Performance**. Escolha **Cerco à torre**, **500** e **60 segundos**. Rode uma vez com **P02 · sem colisão entre comuns** desmarcada e outra com ela marcada. O jogo exporta os monitores nativos após o aquecimento e a medição. **Encerrar e exportar** preserva a amostra parcial.

Para comparar as duas máscaras com seed 704, use o executor do Hero Lab no próprio Godot pela linha de comando. A opção temporária `sem-inimigo-inimigo` ativa a P02 só naquele caso.

```powershell
$studio = Resolve-Path (Get-Content .studio-path)
$godot = (Get-Content "$studio/config/tools.local.json" | ConvertFrom-Json).godot
& $godot --path . --script res://tests/horde_performance.gd -- 'cerco,500,45' 'cerco,500,45,sem-inimigo-inimigo'
```

## Validação funcional

A suíte `tools/validate.py --test-input` passou nas 23 etapas, incluindo a inicialização real com `GODOT_SMOKE_OK`, o ciclo B04, projéteis, habilidades, coleta de cristais e reposicionamento. O teste de IA também verifica com consultas reais de movimento a passagem entre comuns e os bloqueios com chefe, herói e torre. A matriz adaptativa testa a restauração das máscaras dos comuns e do chefe na entrada da arena.

## Resultado gráfico pareado

Godot 4.7.2 em 1920 × 1080, Compatibility, VSync ativo, seed 704, 20 s de aquecimento e 45 s de medição. Mesma torre invulnerável e 500 inimigos vivos o tempo todo. Tempos de processo e física vêm dos monitores nativos e não foram somados.

| Máscara | FPS médio | P95 / P99 / pico (ms) | Física mediana (ms) | Pares 2D medianos | Draw calls medianas | Inimigos em alcance | Segundos simulados |
| --- | ---: | --- | ---: | ---: | ---: | ---: | ---: |
| P01 · colisão mútua | 3,87 | 305,0 / 348,0 / 354,0 | 43,56 | 1.087 | 411 | 27 | 23,33 |
| P02 · sem colisão mútua | 12,78 | 106,9 / 145,3 / 178,3 | 17,97 | 0 | 426 | 500 | 44,95 |

A mediana de processamento ficou em 33,51 e 33,92 ms, respectivamente. O total de nós permaneceu em 2.814, com 5.635 e 5.153 objetos medianos, cerca de 62,74 e 63,58 MiB de memória estática e 33,22 MiB de memória de vídeo nos dois casos. Na P01, a simulação ficou atrás do relógio real durante o cerco. Os valores de draw calls não explicam a melhora da P02.

A captura com colisão mostrou uma horda densa e reconhecível como massa de centenas. A captura da P02 mostrou sprites fortemente sobrepostos junto à torre. O desempenho melhorou cerca de 3,3×, ainda abaixo da meta de 60 FPS.

## Cargas adicionais

| Cenário com a máscara experimental | Vivos amostrados | Duração | FPS médio | P95/P99 (ms) |
| --- | ---: | ---: | ---: | --- |
| Cerco | 1.000 | 25 s | 5,15 | 235,0 / 272,6 |
| Espalhados, estacionários | 500 | 25 s | 12,03 | 115,6 / 129,6 |
| Combate inicial com cinco heróis | 488–499 | 30 s | 10,53 | 171,4 / 221,6 |

O combate começou com 500 inimigos. A primeira amostra observou 499 e os heróis foram eliminados antes de se manterem em combate sustentado. A média desse caso inclui o cerco após as baixas. Com 1.000 vivos e zero pares entre comuns, a mediana de física ainda chegou a 35,51 ms e as draw calls a 756.

## Próxima intervenção recomendada

Testar a eliminação de consultas cinemáticas em tentativas de avanço sem deslocamento com a colisão padrão ativa. Usar a mesma seed e lotação e verificar o retorno ao movimento quando surgir espaço, o número de atacantes e a silhueta da horda. O controle da P01 indica ganho mantendo a fila, sem exigir a sobreposição da P02.

A versão final da opção no Lab foi conferida com 500 vivos por 10 s e registrou 12,18 FPS e P95/P99 de 118,4/151,4 ms. O teste headless também confirmou a exportação parcial durante o aquecimento e o retorno à máscara padrão ao reiniciar. [Relatório P01](HORDE_PERFORMANCE_P01.md)

## Arquivos da entrega

- Criados na P01 — `scenes/ui/fps_overlay.tscn`, `scripts/ui/fps_overlay.gd`, `scripts/combat/lab_performance.gd`, `tests/horde_performance.gd` e `docs/HORDE_PERFORMANCE_P01.md`, com os metadados de UID dos scripts gerados pelo Godot.
- Integração e validação da P01 — `project.godot`, `scenes/arena.tscn`, `scripts/arena_inspection.gd`, `scripts/combat/hero_lab.gd`, `tests/adaptive_viewport.gd` e `tests/enemy_ai.gd`.
- Experimento P02 — `scenes/enemy.tscn`, `scenes/hero.tscn`, `scripts/combat/enemy.gd`, `scripts/combat/arena_combat.gd` e `docs/HORDE_PERFORMANCE_P02.md`, além dos controles e testes compartilhados com a P01.
- Continuidade — `README.md`, `docs/CONTEXT.md`, `docs/DECISIONS.md`, `docs/GAME_DESIGN.md`, `docs/HERO_LAB.md` e `docs/TASKS.md`.
