# Animações dos inimigos comuns

Os 30 spritesheets de `assets/runtime/enemies/` preservam as imagens originais de 160 × 160 px. A cena [lightweight_enemy.tscn](../scenes/lightweight_enemy.tscn) usa filtro Linear e divide cada imagem em quatro células de 80 × 80. Os frames são Idle, Attack, Hit e Dead, nessa ordem. Ataques e hits usam a pose neutra por 0,15 s e 0,10 s, respectivamente. A última orientação horizontal é mantida em repouso, movimento vertical e na morte.

A caminhada Original usa o deslocamento efetivo, com pivô nos pés, fase individual, sway de até ±3° e bob de até 2 px. A cadência nominal é de 2,5 passos por segundo e o assentamento leva até 0,08 s. Posar em ataque, hit ou morte tem precedência sobre a caminhada. Em BLOCKED o sprite volta à pose neutra. [Implementação](../scripts/combat/lightweight_enemy.gd)

Na morte, o frame Dead permanece durante 0,06 s de escurecimento e 0,24 s de fade. A colisão e o alvo são invalidados no mesmo hit fatal. O chefe mantém cena e apresentação próprias. [Efeitos de morte](DEATH_EFFECTS.md)

No [Hero Lab](HERO_LAB.md#combate-com-inimigos-comuns), use **Pausar** e **1 frame** para observar as poses. O **Minimal Enemy Benchmark** preserva seus três sprites de referência e a caminhada Original isolada. A E11 encerrou os experimentos de frequência de pose, LOD e shader de caminhada. [Especificação oficial](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/enemy-animations.md)
