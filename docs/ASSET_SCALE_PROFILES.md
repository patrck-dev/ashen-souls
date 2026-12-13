# Perfis experimentais de assets

**11/12/2026 · Experimento encerrado.** O jogo voltou a usar os recursos originais em 1× na partida e no Hero Lab. As medições deste documento são históricas.

A inspeção no Godot confirmou as texturas originais de heróis, torre e cristais e o playtest gráfico B04 manteve os desfechos esperados.

## Arquivos para remoção manual

- `assets/runtime/heroes/2x/`
- `assets/runtime/crystal/2x/`
- `assets/runtime/tower/tower_2x.png` e seu `.import`
- `scripts/asset_scale_profile.gd`, seu `.uid` e `tests/asset_scale_profiles.gd`. Esses scripts agora contêm apenas um registro de encerramento.

## Auditoria e integração

| Asset | Original | Variante | Resultado |
| --- | --- | --- | --- |
| 14 folhas principais | 256 × 192, célula de 64 | 512 × 384, célula de 128 | 14 pares |
| 14 folhas de ataque | 256 × 256, célula de 128 | 512 × 512, célula de 256 | 14 pares |
| Cristais branco, azul, rosa e amarelo | 16 × 16 | 32 × 32 | 4 pares |
| Torre ativa, `sprite.png` | 162 × 186 | `tower_2x.png`, 324 × 372 | 1 par |
| Knight 80, folhas principal e de ataque | 320 × 240 e 320 × 320 | Sem variante | Fallback individual com aviso ao consultar |

O pipeline do Studio validou os 33 PNGs ampliados. A comparação RGBA dos PNGs com a referência reamostrada por nearest encontrou os mesmos pixels visíveis e a mesma máscara alfa nos 33 pares. Os limites alfa também coincidiram nos 196 quadros usados pelos heróis. Nas capturas lado a lado, Full HD e QHD mantiveram a mesma silhueta e leitura visual.

Durante o experimento, um seletor no Hero Lab permitia alternar as texturas. A variante 2× usava compensação de 0,5 no sprite e pivôs em coordenadas de referência. Depois da reversão, o jogo carrega diretamente os recursos originais.

Os pontos da torre, a área de interação dos heróis, as velocidades e os parâmetros de combate continuam em coordenadas de mundo. O rastro dos cristais e o shader de dissolução usam a grade de referência. As medições do experimento usaram Nearest. O projeto usa Linear desde a aprovação de Display & Rendering. [Display & Rendering](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/display-rendering.md) · [Hero Animations](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/hero-animations.md) · [Crystal System](https://codex-game-studio.vercel.app/ashen-souls/crystal-system.html)

## Medição gráfica

Godot 4.7.2 Compatibility na Radeon RX 580. Cada perfil rodou em processo próprio, com VSync desligado só na medição. Cada cenário usou as 14 classes, 200 inimigos, 30 frames de aquecimento e 120 frames medidos. O script avançou o combate em passos fixos de 1/60 s. QHD foi medido em uma janela nativa maior que o monitor Full HD.

| Cenário | Perfil | FPS médio | Média / P95 (ms) | Memória estática Godot (MiB) | Texturas no renderizador (MiB) |
| --- | --- | ---: | ---: | ---: | ---: |
| Run · Full HD | 1× | 84,13 | 11,89 / 16,69 | 57,98 | 26,55 |
| Run · Full HD | 2× | 82,19 | 12,17 / 17,42 | 58,02 | 59,84 |
| Hero Lab · Full HD | 1× | 76,88 | 13,01 / 22,31 | 62,81 | 27,57 |
| Hero Lab · Full HD | 2× | 85,70 | 11,67 / 16,89 | 62,85 | 60,86 |
| Run · QHD | 1× | 78,52 | 12,73 / 18,47 | 58,53 | 39,24 |
| Run · QHD | 2× | 86,35 | 11,58 / 15,65 | 58,57 | 72,53 |
| Hero Lab · QHD | 1× | 77,47 | 12,91 / 24,45 | 63,94 | 41,02 |
| Hero Lab · QHD | 2× | 86,43 | 11,57 / 16,11 | 63,98 | 74,31 |

A diferença consistente foi **+33,29 MiB** na métrica de texturas do renderizador. O tempo de quadro variou por cenário nesta rodada.

