# Referência de ataques e skills

Valores base dos Resources de combate. Consulte os arquivos para parâmetros completos e modificadores.

## Knight

**Sword Strike** — Alvo único · 100% ATK · limite 1.
O básico toca os frames 3 e 4 a 10 FPS. O golpe sai no frame 4.
Animação do herói 10 FPS · Frames de aplicação 4.

**Sonic Boom** — Cone 110° · 140% ATK · limite 3.
Sonic Boom atinge um cone frontal de 110° e 52 u de alcance base. A onda visual usa escala 1,15.
Recarga base 5 s · Alcance configurado 52 u.

## Archer

**Arrow Shot** — Projétil · 100% ATK · limite 1.
A flecha individual segue o alvo, com o sprite 3 u acima da trajetória.

**Arrow Rain** — Retângulo 140 × 52 u · inicial 0% ATK · pulso 50% ATK · limite 5.
Arrow Rain aplica quatro pulsos de 50% do ATK a cada 0,5 s. O retângulo de 140 × 52 u segue os eixos do mundo e fica centrado 8 u abaixo do alvo. A animação dura cerca de 2,42 s. F6 exibe o contorno.
Recarga base 5 s · Duração 2,417 s · Valor secundário 50% ATK.

## Mage

**Magic Orb** — Projétil · 100% ATK · limite 1.
Magic Orb tem deslocamento visual de −4 u em Y; a trajetória lógica permanece igual.

**Arcane Bolt** — Projétil · 170% ATK · limite 1.
Arcane Bolt explode no centro do alvo.
Recarga base 6 s.

## Assassin

**Dagger Strike** — Alvo único · 50% ATK · limite 1.
Dagger Strike acerta nos frames 2 e 4 a 16 FPS, com 50% do ATK por golpe.
Animação do herói 16 FPS · Frames de aplicação 2, 4.

**Shadow Combo** — Círculo · raio 45 u · inicial 0% ATK · pulso 66,67% ATK · limite 3.
Shadow Combo oculta o Assassin durante a execução e mantém a orientação padrão do efeito. Aplica três pulsos de cerca de 66,7% do ATK a cada 0,3 s.
Recarga base 4 s · Deslocamento da área Vector2(0, -21) · Duração 0,9167 s · Valor secundário 66,67% ATK · Execução 0,9167 s.

## Guardian

**Heavy Swing** — Cone 80° · 70% ATK · limite 3.
Heavy Swing usa 12 FPS.
Alcance configurado 40 u · Animação do herói 12 FPS · Frames de aplicação 1.

**Shield Bash** — Círculo · raio 48 u · 120% ATK · limite 3.
Shield Bash reduz em 50% o dano recebido pelo próprio Guardian por 5 s. O escudo visual usa escala 1,4.
Recarga base 6 s · Alcance configurado 48 u · Duração 5 s.

## Barbarian

**Axe Sweep** — Círculo · raio 40 u · 65% ATK · limite 3.
Axe Sweep usa 16 FPS.
Deslocamento da área Vector2(0, -20) · Animação do herói 16 FPS · Frames de aplicação 2.

**Whirlwind** — Círculo · raio 90 u · inicial 16,67% ATK · pulso 16,67% ATK · limite todos.
Whirlwind usa raio base de 90 u, sem limite de alvos, com seis aplicações em 3 s. O contorno sobe 18 u.
Recarga base 6 s · Deslocamento da área Vector2(0, -18) · Duração 3 s · Valor secundário 16,67% ATK · Execução 3 s · Animação do herói 12 FPS · Frames de aplicação 1.

## Cleric

**Holy Bolt** — Área no alvo · raio 24 u · 100% ATK · limite 3.
Holy Bolt usa área de impacto deslocada −22 u em Y.
Alcance configurado 64 u · Deslocamento da área Vector2(0, -22).

**Divine Blessing** — Cura · raio 120 u · limite todos.
Divine Blessing cura 15% do HP máximo e concede +15% de ATK por 3 s aos aliados na área, incluindo o Cleric.
Recarga base 5 s · Deslocamento da área Vector2(0, -22) · Duração 3 s.

## Firemage

**Ember Shot** — Projétil · raio 32 u · 85% ATK · limite 2.
Ember Shot causa 85% de ATK no alvo principal e 35% em até dois secundários na explosão.
Deslocamento da área Vector2(0, -24) · Valor secundário 35% ATK.

**Fire Nova** — Área no alvo · raio 70 u · inicial 40% ATK · pulso 40% ATK · limite 5.
Fire Nova surge nos pés do alvo. Aplica 40% do ATK no impacto e em dois pulsos a cada 0,5 s.
Recarga base 6 s · Duração 1,5 s · Valor secundário 40% ATK.

## Bard

**Sound Wave** — Cone 70° · 65% ATK · limite 2.
Sound Wave usa cone de 70° e alcance de 70 u antes dos modificadores.
Alcance configurado 70 u · Animação do herói 16 FPS · Frames de aplicação 1.

**War Anthem** — Canção · raio 120 u · limite todos.
War Anthem concede +25% de velocidade de ataque por 5 s aos aliados na área, incluindo o Bard.
Recarga base 8 s · Duração 5 s.

## Paladin

**Holy Cleave** — Cone 85° · 85% ATK · limite 2.
Holy Cleave usa o frame 2 a 16 FPS.
Alcance configurado 40 u · Animação do herói 16 FPS · Frames de aplicação 2.

**Area Shield** — Julgamento · raio 80 u · limite todos.
Area Shield concede escudo de 20% do HP máximo por 4 s aos aliados na área, incluindo o Paladin.
Recarga base 6 s · Duração 4 s.

## Lancer

**Spear Thrust** — Faixa 64 × 55 u · 100% ATK · limite 2.
Spear Thrust usa faixa de 64 × 55 u, elevada 29 u; o segundo alvo recebe 60% do dano.
Alcance configurado 64 u · Deslocamento da área Vector2(0, -29) · Valor secundário 60% ATK · Animação do herói 16 FPS · Frames de aplicação 3.

**Fury Attack** — Faixa 100 × 55 u · inicial 20,83% ATK · pulso 20,83% ATK · limite 6.
Fury Attack usa faixa de 100 × 55 u, elevada 28 u. Seis aplicações a cada 0,2 s; execução de 1,1 s, VFX a 34 FPS e animação do herói a 11 FPS.
Recarga base 5 s · Alcance configurado 100 u · Deslocamento da área Vector2(0, -28) · Duração 1,1 s · Valor secundário 20,83% ATK · Execução 1,1 s · Animação do herói 11 FPS.

## Druid

**Thorn Burst** — Área no alvo · raio 32 u · 70% ATK · limite 3.
Thorn Burst aplica dano em área no alvo.
Alcance configurado 64 u.

**Nature’s Grasp** — Focos · raio 80 u · inicial 50% ATK · pulso 50% ATK · limite 8.
Nature’s Grasp cria quatro círculos menores de raio base 25,6 u em sequência a cada 0,5 s. Cada foco aplica impacto e dois pulsos a cada 0,25 s. Não há círculo verde permanente.
Recarga base 6 s · Duração 2,25 s · Valor secundário 50% ATK · Execução 2,25 s.

## Necromancer

**Shadow Bolt** — Área no alvo · raio 20 u · 100% ATK · limite 1.
Shadow Bolt usa área de impacto elevada 24 u.
Deslocamento da área Vector2(0, -24).

**Raise the Dead** — Invocação · limite 2.
Raise the Dead invoca um esqueleto por uso, até dois ativos. Cada um dura 12 s e herda 40% do HP máximo e 50% do ATK do invocador.
Recarga base 5 s · Duração 12 s.

## Alchemist

**Volatile Flask** — Frasco · raio 38 u · 65% ATK · limite 3.
Volatile Flask arremessa um frasco em arco e aplica dano em área.

**Poison Flask** — Frasco · raio 50 u · inicial 75% ATK · pulso 35% ATK · limite 8.
Poison Flask pousa 26 u abaixo da mira. A nuvem e a área acompanham o impacto, com raio base de 50 u e centro de dano 30 u acima do ponto de aterrissagem. São cinco pulsos de 35% do ATK a cada 1 s após o impacto. A torre encobre a parte sobreposta da nuvem quando o pivô inferior da nuvem fica atrás da base da torre.
Recarga base 7 s · Deslocamento da área Vector2(0, -30) · Duração 5 s · Valor secundário 35% ATK.

F6 mostra a geometria real em depuração. Consulte [configuração e VFX](HERO_ACTION_RESOURCES.md).
