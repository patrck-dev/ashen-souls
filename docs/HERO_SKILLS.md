# Hero Skills e Hero Basic Attacks

Para os valores atuais por classe, consulte [Referência de ataques e skills](HERO_COMBAT_REFERENCE.md) e os [Resources e VFX](HERO_ACTION_RESOURCES.md). As tabelas históricas abaixo registram a revisão anterior.

O catálogo em uso está em [Ataques, habilidades e VFX dos heróis](HERO_ACTION_RESOURCES.md). Os parâmetros e as tabelas abaixo registram a revisão anterior.


Cada classe tem um ataque básico e uma habilidade especial automática. A cadência efetiva regula o básico. A especial começa com carga zero e carrega em tempo de simulação, inclusive durante a patrulha. Cheia, tem prioridade na próxima ação válida. Sem condição válida, conserva a carga. Projéteis já lançados e áreas existentes continuam seu ciclo. Twin Strike mantém os dois golpes em uma única ação. Reposicionar conserva as recargas.

A locomoção para durante uma ação e por 0,50 s de simulação após sua conclusão. A recuperação começa no último golpe de Twin Strike, no lançamento de um projétil ou na aplicação imediata de cura, buff, escudo, área ou invocação. Ataques consecutivos renovam a recuperação na conclusão. O valor é configurado em `ArenaCombat.combat_movement_recovery`. Pausar congela a janela e o drop manual conserva seu tempo restante.

[Master GDD](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/index.html) · [Skills 1.1](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/hero-skills.html) · [Basic Attacks 1.0](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/hero-basic-attacks.html)

## Parâmetros

Distâncias em unidades de mundo. Alcance melee de referência **M = 40**. A tabela mostra alcances sem maestria, já incluindo o bônus de alcance da classe. Todo dano é calculado sobre o ATK efetivo.

| Herói | Básico | Especial | Recarga |
| --- | --- | --- | ---: |
| Knight | Sword Strike · 100%, um alvo a 40 | Sword Slash · 140%, cone de 110° e alcance 52, até 3 | 5 s |
| Archer | Arrow Shot · 100%, um alvo a 160 | Precise Shot · 200%, um alvo a 160 | 5 s |
| Mage | Magic Orb · 100%, um alvo a 140 | Arcane Bolt · 170%, alcance 140 | 6 s |
| Assassin | Dagger Strike · 100%, um alvo a 40 | Twin Strike · 2 × 100% a 40, separados por 0,12 s | 4 s |
| Guardian | Heavy Swing · 70%, cone de 80° e alcance 40, até 3 | Shield Bash · 120%, cone de 100° e alcance 48, até 3 | 6 s |
| Barbarian | Axe Sweep · 65%, raio 40, até 3 | Whirlwind · 100%, raio 50, até 5 | 6 s |
| Cleric | Holy Bolt · 100%, um alvo a 154 | Divine Blessing · raio 120, cura coletiva de 15% do HP máximo e +15% ATK por 3 s | 5 s |
| Firemage | Ember Shot · 85% a 154, mais 35% em até 2 secundários no raio 32 | Fireball · 100% a 154, mais 60% em até 5 secundários no raio 60 | 6 s |
| Bard | Sound Wave · 65%, cone de 70° e alcance 99, até 2 | War Anthem · raio 120, +25% ATK SPD por 5 s | 8 s |
| Paladin | Holy Cleave · 85%, cone de 85° e alcance 40, até 2 | Divine Judgment · raio 80, 150% em até 8 inimigos e escudo coletivo de 20% do HP máximo por 4 s | 6 s |
| Lancer | Spear Thrust · faixa de 64 × 16, 100% no primeiro e 60% no segundo | Piercing Lance · faixa de 100 × 24, 125% em até 6 | 5 s |
| Druid | Thorn Burst · 70%, raio 32 no alvo a até 140, até 3 | Nature’s Grasp · raio 80 no alvo a até 140, 50% inicial mais dois pulsos de 50%, até 8 por impacto ou pulso | 6 s |
| Necromancer | Shadow Bolt · 100%, um alvo a 154 | Raise the Dead · 1 esqueleto por ativação e até 2 ativos por invocador, 40% HP máximo e 50% ATK, vida de 12 s | 5 s |
| Alchemist | Volatile Flask · 65%, raio 38 no destino a até 140, até 3 | Corrosive Flask · 75% no impacto e cinco pulsos de 35%, raio 70, até 8 por impacto ou pulso | 7 s |

Os ataques básicos usam o intervalo do perfil da classe. Assassin e Druid mantêm o bônus natural de ATK SPD. Projéteis usam a velocidade efetiva do perfil, com base de 320 u/s para Archer e 240 u/s para os demais ataques com projétil. Bônus de alcance afetam alcance de lançamento, cones e comprimento das faixas. Raios de área e larguras permanecem fixos. [Maestrias individuais](HERO_MASTERIES_SPEC.md) modificam os valores efetivos.

## Suporte e interface

Cleric, Bard e Paladin ativam mesmo sozinhos e sem inimigos. Cleric cura até o HP faltante de cada aliado e fortalece até quem já está com vida cheia. Divine Blessing é uma ação de suporte sem criação de unidades. Bard e Cleric podem combinar seus buffs. Duplicatas renovam o mesmo buff sem acumular. Paladin sempre protege e causa dano quando há inimigos na área. Necromancer aguarda uma vaga e pode invocar sem inimigos. O esqueleto conserva seu básico melee e corresponde a dano de skill nas métricas consolidadas do invocador.

Cada herói tem uma barra de HP de 30 × 3 e uma barra de carga de 30 × 2 acima do sprite. O HP muda de verde para amarelo em 50% e vermelho em 25%. A carga fica em amarelo claro quando cheia. As barras usam o estado simulado em coordenadas de mundo.

SKILL CDR usa `cooldown_base × (1 − CDR)`, com limite de 25%. O mapa por classe fica na arena e é aplicado a qualquer raridade daquela classe. O Hero Lab simula os cinco níveis de 5 pontos percentuais sem escrever no save. A Mastery Tree vigente mantém seus nós atuais.

## Implementação

Os catálogos [básico](../data/hero_basic_attacks.json) e [especial](../data/hero_skills.json) são separados. Ambos usam a geometria, targeting, projéteis e resolução fracionária de `HeroSkills`, `HeroSkill` e `CombatHealth`. `CombatHero` conserva a patrulha, seleciona a próxima ação e mantém os relógios independentes. `SkillVisuals` apresenta efeitos e barras. `LabMetrics` identifica básico, dano direto de skill, efeitos periódicos e dano causado pelas invocações.

As formas não quantificadas pelos catálogos receberam medidas iniciais para playtest. Os alvos de balanceamento por tier continuam como referências para avaliação. [Hero Lab](HERO_LAB.md) · [Validação](hero-combat-qa/RESULTADOS.md)
