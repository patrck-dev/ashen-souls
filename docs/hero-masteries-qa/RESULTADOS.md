# Hero Masteries 2.0 · Validação

## Implementação

A árvore tem 89 nós, 33 anteriores mais 56 individuais, com custo adicional total de 1878 PM. A âncora é Dano dos heróis. Cada classe tem quatro etapas de compra. Cada gate exige quatro compras do tier anterior em pelo menos duas classes, sem custo próprio. A espinha horizontal está em y = 96. Os primeiros nós começam em x = 336, com passo de 96 e uma coluna extra entre tiers. Cada classe desce de y = 192 a y = 480 com o mesmo passo. Vida da torre passou a (96, −96) para liberar a espinha. O validador aplica as mesmas conexões do desenho aos 89 nós, incluindo segmentos colineares, junções e a margem do contorno.

O catálogo usa os IDs da especificação e recortes existentes. Os atributos partem do herói e da raridade, passam pelas melhorias globais e pelas individuais e recebem buffs durante a simulação. Ataques e skills modificados usam cópias das definições, inclusive para impactos atrasados. O CDR permanente do Assassin soma com o ajuste de teste até o teto de 25%. Cleric separa porcentagem de cura e buff. Quando duas instâncias do mesmo buff têm valores diferentes, prevalece a maior enquanto estiver ativa.

## Resultados focais

Os valores abaixo são resultados observados em combate no Hero Lab, em Common, isolando um nó por vez. A métrica é a pertinente a cada nó, como HP, intervalo em segundos, distância em um passo de teste, dano, contagem de hits, multiplicador ou duração restante. Os cenários também testaram as 42 variantes básicas e com cadeia completa, duplicatas, recarga e movimentação, 10/25/50/100 inimigos, e preservação do save durante o Lab. A sessão principal comprou a cadeia legal, abriu um pacote, iniciou a arena com os parâmetros efetivos e salvou após o desfecho controlado. A execução focal das 56 maestrias usou a arena compartilhada do Lab.

| ID | Sem melhoria | Com melhoria |
| --- | ---: | ---: |
| `hero.knight.iron_constitution` | 5.0000 | 6.0000 |
| `hero.knight.sword_mastery` | 1.5000 | 1.3636 |
| `hero.knight.wide_slash` | 0.0000 | 2.8000 |
| `hero.knight.cleave_mastery` | 3.0000 | 4.0000 |
| `hero.archer.eagle_eye` | 0.0000 | 2.0000 |
| `hero.archer.swift_arrows` | 3.2000 | 3.8400 |
| `hero.archer.rapid_fire` | 1.5000 | 1.3636 |
| `hero.archer.deadly_precision` | 4.0000 | 4.5000 |
| `hero.mage.arcane_knowledge` | 3.0000 | 3.3000 |
| `hero.mage.mana_flow` | 2.4000 | 2.7600 |
| `hero.mage.lingering_magic` | 2.5333 | 3.0333 |
| `hero.mage.arcane_empowerment` | 4.5000 | 5.1000 |
| `hero.assassin.shadow_step` | 3.7500 | 4.2000 |
| `hero.assassin.quick_hands` | 1.3636 | 1.2397 |
| `hero.assassin.sharpened_daggers` | 2.0000 | 2.3000 |
| `hero.assassin.relentless_assassin` | 4.0000 | 3.8000 |
| `hero.guardian.heavy_armor` | 8.0000 | 10.0000 |
| `hero.guardian.heavy_impact` | 2.1000 | 2.4000 |
| `hero.guardian.shield_expansion` | 0.0000 | 3.0000 |
| `hero.guardian.reinforced_shield` | 24.0000 | 30.0000 |
| `hero.barbarian.brute_strength` | 2.6000 | 2.8600 |
| `hero.barbarian.blood_rush` | 3.7500 | 4.1250 |
| `hero.barbarian.expanded_whirlwind` | 0.0000 | 4.0000 |
| `hero.barbarian.furious_cleave` | 5.0000 | 6.0000 |
| `hero.cleric.sacred_protection` | 7.0000 | 8.0000 |
| `hero.cleric.greater_blessing` | 0.7500 | 0.9000 |
| `hero.cleric.divine_reach` | 0.0000 | 0.7500 |
| `hero.cleric.holy_empowerment` | 2.3000 | 2.3600 |
| `hero.firemage.flame_mastery` | 3.4000 | 3.7400 |
| `hero.firemage.burning_embers` | 1.4000 | 1.8000 |
| `hero.firemage.greater_explosion` | 0.0000 | 2.4000 |
| `hero.firemage.infernal_blast` | 2.4000 | 2.8000 |
| `hero.bard.resonance` | 2.0000 | 3.0000 |
| `hero.bard.echoing_anthem` | 1.0000 | 1.2500 |
| `hero.bard.lasting_melody` | 4.4167 | 4.9167 |
| `hero.bard.song_of_war` | 1.2500 | 1.3000 |
| `hero.paladin.divine_armor` | 10.0000 | 12.0000 |
| `hero.paladin.sacred_blade` | 3.4000 | 3.8000 |
| `hero.paladin.radiant_judgment` | 0.0000 | 6.0000 |
| `hero.paladin.divine_aegis` | 1.0000 | 1.2500 |
| `hero.lancer.swift_advance` | 4.1250 | 4.5375 |
| `hero.lancer.piercing_spear` | 3.0000 | 3.7500 |
| `hero.lancer.wide_thrust` | 0.0000 | 6.2500 |
| `hero.lancer.lance_mastery` | 6.2500 | 7.0000 |
| `hero.druid.natural_vitality` | 10.0000 | 12.0000 |
| `hero.druid.thorn_expansion` | 0.0000 | 2.8000 |
| `hero.druid.grasp_of_nature` | 0.0000 | 2.0000 |
| `hero.druid.ancient_roots` | 6.0000 | 6.8000 |
| `hero.necromancer.shadow_power` | 5.0000 | 5.7500 |
| `hero.necromancer.dark_reach` | 0.0000 | 5.0000 |
| `hero.necromancer.reinforced_bones` | 3.6000 | 4.5000 |
| `hero.necromancer.undead_mastery` | 2.5000 | 3.0000 |
| `hero.alchemist.light_equipment` | 3.3000 | 3.6300 |
| `hero.alchemist.volatile_mixture` | 0.0000 | 2.6000 |
| `hero.alchemist.concentrated_acid` | 4.4000 | 4.6000 |
| `hero.alchemist.advanced_corrosion` | 1.2000 | 1.2500 |

## Ritmo da progressão

Três perfis novos percorreram as mesmas dez seeds. Economia e Torre compraram até uma melhoria por resultado. Heróis comprou as entradas acessíveis, priorizando as etapas mais rasas. As runs executaram o combate real, com compra de ofertas na ordem interna e sem reposicionamento. O perfil Heróis comprou T1 após a primeira run, T2 após a segunda e T3 após a quarta. A sequência de 10 runs mede a progressão parcial. A conclusão do catálogo e a experiência com escolhas livres continuam pendentes de playtest.

| Caminho | Run | Seed | Tempo em s | Baixas | Nível | PM ganhos | Equipe | Compras | Saldo |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | --- | ---: |
| Economia | 1 | 4039292340 | 74.00 | 24 | 2 | 26 | assassin | capacity_1 | 21 |
| Economia | 2 | 26 | 100.63 | 46 | 3 | 57 | mage, barbarian | capacity_2 | 71 |
| Economia | 3 | 88 | 107.83 | 50 | 3 | 58 | knight, barbarian | offer_1 | 124 |
| Economia | 4 | 704 | 120.25 | 51 | 3 | 58 | guardian, assassin | offer_2 | 174 |
| Economia | 5 | 158 | 101.75 | 51 | 3 | 55 | barbarian, mage, assassin | capacity_3 | 214 |
| Economia | 6 | 40 | 71.05 | 32 | 2 | 47 | mage, knight, guardian | offer_3 | 249 |
| Economia | 7 | 11 | 120.05 | 44 | 3 | 57 | knight, knight, knight | capacity_4 | 286 |
| Economia | 8 | 79 | 91.52 | 49 | 3 | 53 | archer, archer, archer | offer_4 | 321 |
| Economia | 9 | 3 | 118.78 | 51 | 3 | 56 | assassin, mage, guardian | — | 377 |
| Economia | 10 | 100 | 97.25 | 51 | 3 | 59 | archer, archer, cleric | — | 436 |
| Torre | 1 | 4039292340 | 74.00 | 24 | 2 | 26 | assassin | capacity_1 | 21 |
| Torre | 2 | 26 | 100.63 | 46 | 3 | 57 | mage, barbarian | tower_atk | 71 |
| Torre | 3 | 88 | 112.07 | 51 | 3 | 59 | knight, barbarian | tower_hp | 125 |
| Torre | 4 | 704 | 112.28 | 51 | 3 | 58 | guardian, assassin | tower_atk_spd | 168 |
| Torre | 5 | 158 | 95.62 | 47 | 3 | 50 | barbarian, mage | — | 218 |
| Torre | 6 | 40 | 88.78 | 41 | 3 | 58 | mage, knight | — | 276 |
| Torre | 7 | 11 | 103.50 | 48 | 3 | 61 | knight, knight | — | 337 |
| Torre | 8 | 79 | 102.10 | 49 | 3 | 53 | archer, archer | — | 390 |
| Torre | 9 | 3 | 85.03 | 39 | 2 | 43 | assassin, mage | — | 433 |
| Torre | 10 | 100 | 101.73 | 53 | 3 | 62 | archer, archer | — | 495 |
| Heróis | 1 | 4039292340 | 74.00 | 24 | 2 | 26 | assassin | capacity_1, heroes_atk, hero.knight.iron_constitution | 6 |
| Heróis | 2 | 26 | 96.75 | 47 | 3 | 58 | mage, barbarian | hero.archer.eagle_eye, hero.mage.arcane_knowledge, hero.assassin.shadow_step, hero.guardian.heavy_armor, hero.barbarian.brute_strength | 2 |
| Heróis | 3 | 88 | 104.42 | 50 | 3 | 58 | knight, barbarian | hero.cleric.sacred_protection, hero.firemage.flame_mastery, hero.bard.resonance | 5 |
| Heróis | 4 | 704 | 114.27 | 49 | 3 | 56 | guardian, assassin | hero.paladin.divine_armor, hero.lancer.swift_advance, hero.archer.swift_arrows | 1 |
| Heróis | 5 | 158 | 107.07 | 54 | 3 | 58 | barbarian, mage | hero.druid.natural_vitality, hero.necromancer.shadow_power | 6 |
| Heróis | 6 | 40 | 79.37 | 40 | 3 | 58 | mage, knight | hero.alchemist.light_equipment, hero.knight.sword_mastery, hero.mage.mana_flow, hero.assassin.quick_hands | 1 |
| Heróis | 7 | 11 | 96.42 | 48 | 3 | 61 | knight, knight | hero.guardian.heavy_impact, hero.barbarian.blood_rush, hero.archer.rapid_fire | 2 |
| Heróis | 8 | 79 | 95.88 | 50 | 3 | 55 | archer, archer | hero.cleric.greater_blessing, hero.knight.wide_slash | 7 |
| Heróis | 9 | 3 | 106.32 | 52 | 3 | 57 | assassin, mage | hero.firemage.burning_embers, hero.bard.echoing_anthem | 4 |
| Heróis | 10 | 100 | 97.15 | 52 | 3 | 60 | archer, archer | hero.paladin.sacred_blade, hero.mage.lingering_magic | 10 |

## Reprodução e arquivos

- A lógica do catálogo e da compra está em `data/mastery/tree.tres` e `scripts/session/{mastery_upgrade,mastery_catalog,mastery_progress,game_session}.gd`.
- A apresentação usa `scripts/ui/mastery_tree_view.gd`. A resolução compartilhada usa `scripts/combat/{hero_loadout,hero_skill,hero_skills,arena_combat,hero_lab}.gd`.
- Os testes e capturas partem de `tests/{hero_skills,mastery,b04_playtest,mastery_runs}.gd`.
- Execute `python tools/validate.py --test-input`. No Godot, pressione **F5**, abra **Hero Lab**, selecione a classe em **Unidades** e use a aba **Maestrias** para ativar os nós e clicar em **Aplicar e demonstrar**. A caixa da aba **Arena** usa a cópia do save. Para comparar com a base, desmarque a caixa e limpe a seleção de teste.
- Para repetir a amostra, execute o Godot do Studio com `--headless --fixed-fps 60 --path . --script res://tests/mastery_runs.gd -- --hero-masteries`.

[Árvore completa](arvore-hero-masteries.png) · [Comparação do Cleric no Lab](maestrias-cleric.png)

