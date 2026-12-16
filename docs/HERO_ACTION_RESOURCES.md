# Ataques, habilidades e VFX dos heróis

## Configuração no Inspector

Em `res://data/heroes/actions/<classe>/`, abra `basic.tres` para o ataque básico ou `skill.tres` para a habilidade especial. O grupo **Combate** controla dano, alcance de ativação, geometria e pulsos. As dimensões e os deslocamentos das áreas usam unidades de mundo. As posições da sequência de Nature’s Grasp são relativas ao raio efetivo da área.

No grupo **Animação**, expanda **Effects** e selecione um efeito. **Frame Size** e **Frame Count** definem o recorte do atlas. Use **FPS**, **Offset**, **Scale**, **Rotation Degrees** e **Z Index** para ajustar a apresentação. Os offsets partem da origem escolhida no próprio efeito. Altere os valores do grupo **Combate** para mover ou redimensionar a área de dano.

## Abrir no Hero Lab

Pressione **F5** e abra **Hero Lab** no Santuário. Em **Unidades**, escolha uma classe e use **Demonstrar habilidade** para montar o cenário da classe. Para isolar a ação, vá a **Depuração** e desligue **Ataques básicos** ou **Habilidades especiais**. Para executar uma vez, desligue ambos, selecione o herói e use **Forçar básico** em Depuração ou **Forçar skill** no painel de seleção. Ataques ofensivos exigem um alvo ao alcance de ativação.

Pressione **F6** para alternar os contornos reais das áreas, os alcances de ativação, as marcas de impacto individual e as trajetórias dos projéteis dos heróis. O atalho funciona no Hero Lab e nas partidas em modo de depuração. Os controles individuais permanecem no menu **Depuração**. O contorno de uma área persistente permanece visível durante sua duração. A pausa, o avanço de um quadro e o seletor de velocidade controlam o mesmo relógio usado para animações e hits.

Áreas circulares usam o raio efetivo como semieixo X e a proporção vertical definida em [Ground Area Settings](../data/ground_area_settings.tres). Em Nature’s Grasp, essa proporção também governa a distribuição dos quatro focos, compartilhada entre o dano e os espinhos. Os pontos de impacto e os deslocamentos de cada ação continuam sendo declarados nos Resources.

## Parâmetros provisórios

| Ação | Configuração inicial |
| --- | --- |
| Assassin básico | Dois golpes de 50% do ATK, nos frames 2 e 4. |
| Cleric básico | Alcance de referência 64 u antes dos bônus da classe, raio 24 u e até três alvos. |
| Druid básico | Alcance 64 u e raio 32 u. |
| Necromancer básico | Dano de 100% do ATK em um único alvo na área de 20 u centrada no inimigo. |
| Arrow Rain | Retângulo de 140 × 52 u alinhado à chuva, até cinco alvos por pulso e 50% do ATK a cada 0,5 s por quatro pulsos. Duração visual de aproximadamente 2,42 s a 24 FPS. |
| Shadow Combo | Raio 45 u e até três alvos por pulso. Três pulsos de aproximadamente 66,7% do ATK a cada 0,3 s. Sequência de aproximadamente 0,92 s a 24 FPS. |
| Whirlwind | Círculo de 90 u de raio base, atingindo todos os inimigos dentro dele. 100% do ATK distribuído em seis aplicações a cada 0,5 s, incluindo o golpe inicial. A execução dura 3 s. |
| Fire Nova | Área centrada nos pés do alvo, raio de 70 u e até cinco alvos por aplicação. 40% do ATK no início e em dois pulsos com intervalo de 0,5 s. Duas animações de 0,75 s. |
| Shield Bash | Raio de referência 48 u, até três alvos e 120% do ATK. Redução de 50% do dano por 5 s. |
| Fury Attack | Faixa inicial de 100 × 55 u e até seis alvos. 125% do ATK distribuído em seis aplicações a cada 0,2 s, incluindo o golpe inicial. A execução dura 1,1 s e o VFX roda a 34 FPS. |
| Nature’s Grasp | Quatro círculos de aproximadamente 26 u de raio, sincronizados aos focos visuais em 0, 0,5, 1 e 1,5 s. Cada círculo dura 0,75 s e aplica um impacto e dois pulsos de 50% do ATK a cada 0,25 s. |
| Area Shield | Escudo de 20% da vida máxima por 4 s para todos os aliados no raio inicial de 80 u, incluindo o Paladin. |

Os frascos de Alchemist usam a velocidade da classe e arcos visuais de 30 e 40 u no básico e na skill, respectivamente. Os efeitos iniciam em 24 FPS. Posições e escalas de VFX são ajustes de apresentação para avaliação manual.

## Ajustes após a revisão visual

Knight usa somente os frames 3 e 4 do básico a 10 FPS. Guardian usa 12 FPS no básico. Assassin, Barbarian, Bard, Paladin e Lancer usam 16 FPS nos básicos. Nature’s Grasp mantém os quatro círculos de dano ativos nos tempos locais, com contornos visíveis via F6. Fire Nova soma 10 u ao raio resolvido pelo combate. A flecha subiu 3 px. Magic Orb e o projétil de Arcane Bolt subiram 4 px. Sound Wave usa alcance base de 70 u, fazendo o Bard se aproximar mais antes de emitir o cone.

Os efeitos posicionados no chão acompanham a ordenação vertical da arena. A nuvem do Alchemist fica à frente dos inimigos. Quando o pivô inferior da nuvem está atrás da base da torre, a silhueta da torre encobre a parte sobreposta. O Hero Lab mostra as barras dos inimigos feridos enquanto **Barras de HP** estiver habilitado.

## Alinhamento das áreas de impacto

| Ação | Deslocamento vertical |
| --- | ---: |
| Shadow Combo | −21 u |
| Whirlwind e Axe Sweep | −18 e −20 u |
| Holy Bolt e Divine Blessing | −22 u |
| Explosão de Ember Shot | −24 u |
| Fury Attack e Spear Thrust | −28 e −29 u, ambos com altura base de 55 u nos quadros de acerto |
| Básico do Necromancer | −24 u |
| Poison Flask | Impacto e fumaça descem 26 u em relação à mira. A área acompanha o novo impacto e conserva o raio base de 50 u. |

Essas áreas usam o ponto de impacto do personagem para verificar acertos. **Area World Offset** ajusta a geometria nos eixos do mundo e preserva a posição do VFX. **F6** mostra o contorno usado pelo combate.

## Inventário de atlas

Inspeção dos PNGs de `assets/runtime/vfx/` pelas dimensões e ocupação alfa das células. A galeria VFX 2.0 do checkout local do Studio forneceu os arquivos de referência. Para `arrow-rain.png`, a cópia correspondente está na galeria VFX anterior. Os sprites são lidos da esquerda para a direita e de cima para baixo. A contagem exclui células transparentes finais.

| Classe | Sprite PNG | Textura | Célula | Frames |
| --- | --- | ---: | ---: | ---: |
| Alchemist | acid-splash | 768 × 216 | 96 × 72 | 24 |
| Alchemist | flask-attack | 24 × 24 | 24 × 24 | 1 |
| Alchemist | flask-skill | 32 × 32 | 32 × 32 | 1 |
| Alchemist | poison-cloud | 512 × 144 | 64 × 48 | 24 |
| Archer | arrow | 408 × 15 | 51 × 15 | 8 |
| Archer | arrow-rain | 1320 × 1320 | 220 × 120 | 58 |
| Assassin | dagger-slash | 336 × 40 | 48 × 40 | 6 |
| Assassin | quickdraw-slash | 832 × 128 | 104 × 64 | 10 |
| Bard | buff-arrow | 320 × 96 | 40 × 48 | 12 |
| Bard | emp-pulse | 960 × 240 | 120 × 120 | 13 |
| Bard | shock-cone | 672 × 136 | 84 × 68 | 12 |
| Cleric | buff-arrow | 320 × 96 | 40 × 48 | 12 |
| Cleric | heal-plus | 368 × 96 | 46 × 48 | 12 |
| Cleric | holy-cast | 512 × 128 | 64 × 64 | 15 |
| Cleric | sanctuary | 1056 × 570 | 132 × 114 | 40 |
| Druid | thorn-wall | 1024 × 280 | 128 × 70 | 24 |
| Druid | vine-snare | 448 × 168 | 56 × 56 | 18 |
| Firemage | fire-nova | 768 × 192 | 96 × 64 | 18 |
| Firemage | fireball-flight | 432 × 32 | 72 × 32 | 6 |
| Firemage | fireball-impact-2 | 512 × 112 | 64 × 56 | 11 |
| Guardian | energy-shield | 704 × 128 | 88 × 64 | 16 |
| Guardian | ground-slam | 1024 × 192 | 128 × 64 | 17 |
| Knight | sonic-boom | 1024 × 192 | 128 × 96 | 15 |
| Lancer | rapier-flurry | 512 × 96 | 64 × 48 | 13 |
| Mage | arcane-bolt-flight | 544 × 32 | 68 × 32 | 8 |
| Mage | arcane-bolt-impact | 528 × 128 | 66 × 64 | 14 |
| Necromancer | magic-hit | 384 × 96 | 48 × 48 | 12 |
| Necromancer | necro-summon-circle | 768 × 240 | 96 × 80 | 17 |
| Paladin | shield-bubble | 576 × 176 | 72 × 88 | 16 |
| Paladin | thunderclap | 1024 × 224 | 128 × 112 | 10 |

Os 30 arquivos solicitados estão presentes. Barbarian usa a animação do próprio herói e sua pasta de VFX está vazia. [Galeria VFX 2.0](https://codex-game-studio.vercel.app/ashen-souls/vfx-2.0/)
