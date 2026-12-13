# Ashen Souls — Mastery Tree 2.0 · Hero Masteries

**Revisão 1.0 — 10/12/2026.** Especificação autorizada para orientar a implementação da especialização de heróis. Catálogo, custos, topologia e fórmulas adicionais abaixo são baseline de implementação/playtest, não balanceamento final nem comprovação de código entregue.

Os efeitos de Mage, Guardian, Druid e Alchemist abaixo incluem os ajustes da E10 para o Enemy System 2.0. [Especificação atualizada](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/hero-masteries.md)

## 1. Escopo e fontes

- [Master GDD](index.html), [Hero Basic Attacks 1.0](hero-basic-attacks.html), [Hero Skills 1.1](hero-skills.html), [Crystal Drop & Collection 1.1](crystal-system.html), [Protótipo v0.2](prototype-v0.2.md), [Plano operacional v0.2](development-plan-v0.2.md).
- Adicionar exatamente 56 nós compráveis (4 por cada uma das 14 classes) à Mastery Tree existente; integrar todos os efeitos ao runtime e ao Hero Lab. Não recriar o sistema do zero. Preservar IDs, custos, efeitos, loja, probabilidade, economia, saves e UX existentes, salvo ajustes necessários de layout/dependência desta região.
- O catálogo antigo documenta 33 nós; o planejamento 1.0 sugeriu 35. Auditar o catálogo local efetivo. Total esperado = quantidade real anterior +56, sem duplicações (89 se 33; 91 se 35). Não criar nós de raridade adicionais nem rever outras categorias neste update. O plano não autoriza reset de saves, reequilíbrio de drops, novos tiers, habilidades, spritesheets ou conclusão de outras fases.
- Hero Skill CDR: manter arquitetura de 5 níveis de 5 p.p., teto 25% por classe, conforme Hero Skills 1.1. Apenas o nó Relentless Assassin deste catálogo concede CDR (primeiro nível); não adicionar os outros 69 nós nesta entrega. Se já houver CDR adquirido, contabilizar uma vez, respeitar teto e registrar conflito antes de cobrar por efeito nulo.

## 2. Economia e preços

PM = valor ponderado dos cristais, não quantidade física nem moedas. Cada inimigo derrotado gera um único cristal, valor 1/2/3/5 conforme cor. A expectativa de PM por kill em L1–L10 é 1,108 / 1,20 / 1,30 / 1,36 / 1,42 / 1,50 / 1,56 / 1,66 / 1,76 / 1,84. Não inferir PM por run a partir de uma quantidade fixa de kills: o nível no spawn, composição da run e reconciliação terminal afetam o resultado. Não alterar os limiares de dificuldade nem fórmula de recompensa neste update.

| Tier | Nós | Custos por ordem (faixas efetivas) | Total |
| --- | ---: | --- | ---: |
| T1 | 16 | I 8–10 / II 10–14 / III 18–20 / IV 25–28 (III do Archer 16) | 265 |
| T2 | 20 | I 15–20 / II 22–32 / III 32–44 / IV 40–60 | 670 |
| T3 | 20 | I 25–28 / II 35–38 / III 50–55 / IV 65–85 | 943 |
| Total | 56 | Valores inteiros, configuráveis | 1878 |

Custos refletem profundidade, impacto, frequência de uso e escala coletiva: velocidade de projétil e mobilidade são mais situacionais; área, cap de alvos e buffs coletivos podem multiplicar contribuição. Nenhum custo escala dinamicamente com o saldo, número de runs, raridade ou duplicatas. Custo pago uma única vez. Não cobrar por uma melhoria sem efeito funcional.

Manter Reservas I por 5 PM se presente na decisão local aprovada. Meta de produto: progresso leve e perceptível até a terceira run; preservar opções de economia/torre e não obrigar compra de heróis específicos. Exemplo de sensibilidade, considerando exclusivamente os 1878 PM dos novos nós: 20 PM/run → 94 runs; 50 → 38; 80 → 24; arredondamento para cima, sem custos antigos, sem mudança de renda com poder e sem considerar gastos alternativos. Não são previsões nem metas obrigatórias. Aferir ganhos reais e ajustar preços com evidência; não mudar valores automaticamente.

## 3. Topologia e desbloqueio

- Região Heroes conectada a uma melhoria global de heróis já existente (preferir ATK global como âncora se disponível; auditar IDs e topologia). Ao adquiri-la, revelar as quatro primeiras melhorias T1.
- Cada classe tem cadeia I → II → III → IV. Sem compras de etapas fora de ordem. Nenhuma classe é obrigatória para concluir a árvore.
- Revelar os cinco nós iniciais T2 quando o jogador tiver comprado pelo menos 4 nós específicos T1 distribuídos em pelo menos 2 classes T1.
- Revelar os cinco nós iniciais T3 quando T2 estiver liberado E houver pelo menos 4 nós específicos T2 distribuídos em pelo menos 2 classes T2. Contar IDs únicos comprados, não níveis globais nem unidades possuídas. Pré-requisitos também validados na transação, não apenas UI. Desbloqueio automático, permanente e sem custo adicional. Sem novos nós compráveis de gate.
- Mínimo matemático: 36 PM em T1 (quatro melhorias I) e 69 PM em T2 (quatro melhorias I de menor preço), total 105 PM novos para revelar T3, mais custo da âncora antiga e seus requisitos; primeira compra T3 custa pelo menos 25 PM. Se especializar em duas classes, o custo pode ser diferente. Não confundir revelar com comprar.
- Gates agregados não implicam completar todos os heróis de um tier. Não alterar elegibilidade/raridade/pool de pacotes: possuir um herói e melhorar sua classe são independentes.
- Layout: preservar regiões antigas, reposicioná-las apenas se necessário; dedicar setor amplo para Heroes. Organizar três faixas/alas consecutivas T1/T2/T3; quatro/cinco/cinco trilhas por classe, com quatro nós por trilha. Usar espinha/entroncamentos de conexão por tier, não comprar entroncamentos; desenhar conexões de gate agregadas, não uma teia de ligações entre classes, nem uma aresta falsa exigindo uma classe específica. Reservar espaço para expansão. O entroncamento é geometria de linha, não ícone comprável. Expor progresso do próximo gate em tooltip contextual de melhoria adquirida da região ou elemento fixo existente, sem revelar ícones de tiers ainda ocultos. Gate só revela o próximo conjunto quando satisfeito, independente de saldo. Documentar coordenadas finais e validar layout completo, mesmo com nós ocultos.
- Posições fixas durante compra/zoom/arraste; zero cruzamentos/colisões de conexões ou sobreposição de nós, inclusive com regiões antigas; junções intencionais da mesma espinha e encontros em portas do próprio nó são permitidos. Validar segmentos e retângulos com margem de contorno, grafo acíclico, IDs únicos, referências existentes, reachability dos gates e todas as 56 melhorias.
- Preservar visual 1.0: apenas ícones (sem títulos permanentes), ocultar nós/linhas não revelados; não comprados cinza/dessaturados, hover colorido com borda cinza e tooltip imediato; comprados coloridos/borda verde, tooltip sem custo; custo em vermelho se insuficiente; conexões espessas, tooltip fora do zoom, pan e zoom ancorado no cursor, clique compra sem confundir drag. Reutilizar atlas local `assets/runtime/ui/mastery-icons/icons.png` e recortes existentes; inspecionar regiões, não assumir grade uniforme. Reutilizar ícones semanticamente apropriados, sem gerar assets duplicados.

## 4. Catálogo completo e testes focais

M = alcance melee base em unidades do mundo. Percentuais de atributos são relativos; mudanças de coeficiente são valores explícitos. Os testes abaixo comparam baseline sem a melhoria contra o estado com ela, mantendo os outros parâmetros iguais. Testar cada nó isolado com fixture/debug e também sua cadeia legal. Nomes em inglês como no catálogo de combate; adaptar somente apresentação/localização à convenção local, preservar IDs estáveis (mapear se necessário). Valores podem variar em relação à baseline na presença de outros modificadores; testar em isolamento para comprovar delta.

### T1 · Knight
Básico: **Sword Strike**. Skill: **Sword Slash**. Custo total: **68 PM**.

| Ordem / ID estável proposto | Melhoria | PM | Efeito funcional | Teste focal |
| --- | --- | ---: | --- | --- |
| 1 · `hero.knight.iron_constitution` | Iron Constitution | 8 | HP máximo +1 | HP inicial/máximo e barra; delta +1 sem outros modificadores. |
| 2 · `hero.knight.sword_mastery` | Sword Mastery | 12 | Frequência de ataque básico +10% | Contar golpes em janela longa; intervalo base/1,10 em isolamento. |
| 3 · `hero.knight.wide_slash` | Wide Slash | 20 | Raio do cone de Sword Slash ×1,15 | Alvo entre raios antigo e novo; ângulo e limite inalterados. |
| 4 · `hero.knight.cleave_mastery` | Cleave Mastery | 28 | Sword Slash: limite 3 → 4 alvos | Quatro alvos válidos, quinto excluído. |

### T1 · Archer
Básico: **Arrow Shot**. Skill: **Precise Shot**. Custo total: **62 PM**.

| Ordem / ID estável proposto | Melhoria | PM | Efeito funcional | Teste focal |
| --- | --- | ---: | --- | --- |
| 1 · `hero.archer.eagle_eye` | Eagle Eye | 10 | Alcance de ataque básico e de lançamento da skill ×1,10 | Alvo na faixa adicional; sem aumentar raio de impacto. |
| 2 · `hero.archer.swift_arrows` | Swift Arrows | 10 | Velocidade dos projéteis básico e skill ×1,20 | Medir trajetória/tempo de voo com mesma distância. |
| 3 · `hero.archer.rapid_fire` | Rapid Fire | 16 | Frequência de ataque básico +10% | Cadência real; cooldown de Precise Shot inalterado. |
| 4 · `hero.archer.deadly_precision` | Deadly Precision | 26 | Precise Shot: multiplicador 2,00 → 2,25 | Dano bruto por impacto/ATK efetivo; sem perfuração. |

### T1 · Mage
Básico: **Magic Orb**. Skill: **Arcane Bolt**. Custo total: **65 PM**.

| Ordem / ID estável proposto | Melhoria | PM | Efeito funcional | Teste focal |
| --- | --- | ---: | --- | --- |
| 1 · `hero.mage.arcane_knowledge` | Arcane Knowledge | 10 | ATK +10% | ATK efetivo e dano de básico/skill. |
| 2 · `hero.mage.mana_flow` | Mana Flow | 12 | Velocidade dos projéteis básico e skill ×1,15 | Medir deslocamento real dos dois projéteis. |
| 3 · `hero.mage.lingering_magic` | Arcane Reach | 18 | Alcance de lançamento de Arcane Bolt ×1,10 | Testar alvo entre os alcances antigo e novo e confirmar alcance básico original. |
| 4 · `hero.mage.arcane_empowerment` | Arcane Empowerment | 25 | Arcane Bolt: multiplicador 1,70 → 1,90 × ATK | Conferir dano por impacto. |

### T1 · Assassin
Básico: **Dagger Strike**. Skill: **Twin Strike**. Custo total: **70 PM**.

| Ordem / ID estável proposto | Melhoria | PM | Efeito funcional | Teste focal |
| --- | --- | ---: | --- | --- |
| 1 · `hero.assassin.shadow_step` | Shadow Step | 8 | MOVE SPD +12% | Medir velocidade durante deslocamento livre; recuperação preservada. |
| 2 · `hero.assassin.quick_hands` | Quick Hands | 14 | Frequência de ataque básico +10% | Cadência real, sem reduzir CD da skill. |
| 3 · `hero.assassin.sharpened_daggers` | Sharpened Daggers | 20 | Twin Strike: cada hit 1,00 → 1,15 × ATK | Dois hits separados por 0,12 s, cancelamento na morte. |
| 4 · `hero.assassin.relentless_assassin` | Relentless Assassin | 28 | Skill CDR +5 p.p.; 4 → 3,8 s sem outros CDR | Tempo de carga e casts reais; básico inalterado. |

### T2 · Guardian
Básico: **Heavy Swing**. Skill: **Shield Bash**. Custo total: **110 PM**.

| Ordem / ID estável proposto | Melhoria | PM | Efeito funcional | Teste focal |
| --- | --- | ---: | --- | --- |
| 1 · `hero.guardian.heavy_armor` | Heavy Armor | 16 | HP máximo +2 | HP inicial/máximo e barra. |
| 2 · `hero.guardian.heavy_impact` | Heavy Impact | 22 | Heavy Swing: 0,70 → 0,80 × ATK/alvo | Dano dos alvos válidos; limite 3. |
| 3 · `hero.guardian.shield_expansion` | Shield Expansion | 32 | Raio de Shield Bash: 1,2 M → 1,4 M | Alvo na faixa adicional; cone 100° e limite mantidos. |
| 4 · `hero.guardian.reinforced_shield` | Reinforced Shield | 40 | Shield Bash: multiplicador 1,20 → 1,40 × ATK por alvo | Conferir dano no cone e posição dos alvos após o hit. |

### T2 · Barbarian
Básico: **Axe Sweep**. Skill: **Whirlwind**. Custo total: **124 PM**.

| Ordem / ID estável proposto | Melhoria | PM | Efeito funcional | Teste focal |
| --- | --- | ---: | --- | --- |
| 1 · `hero.barbarian.brute_strength` | Brute Strength | 18 | ATK +10% | Dano real de básico e skill. |
| 2 · `hero.barbarian.blood_rush` | Blood Rush | 22 | MOVE SPD +10% | Velocidade real livre, sem violar recuperação. |
| 3 · `hero.barbarian.expanded_whirlwind` | Expanded Whirlwind | 36 | Raio de Whirlwind: 1,25 M → 1,5 M | Alvo no anel adicional, efeito visual coerente. |
| 4 · `hero.barbarian.furious_cleave` | Furious Cleave | 48 | Whirlwind: limite 5 → 6 alvos | Seis alvos atingidos uma vez; sétimo excluído. |

### T2 · Cleric
Básico: **Holy Bolt**. Skill: **Divine Blessing**. Custo total: **142 PM**.

| Ordem / ID estável proposto | Melhoria | PM | Efeito funcional | Teste focal |
| --- | --- | ---: | --- | --- |
| 1 · `hero.cleric.sacred_protection` | Sacred Protection | 15 | HP máximo +1 | HP inicial/máximo e barra. |
| 2 · `hero.cleric.greater_blessing` | Greater Blessing | 30 | Cura: 15% → 18% do HP máximo do receptor | Aliado ferido; cura limitada à vida faltante. |
| 3 · `hero.cleric.divine_reach` | Divine Reach | 42 | Raio de Divine Blessing: 3 M → 3,6 M | Aliados dentro do novo raio, fora do antigo; torre excluída. |
| 4 · `hero.cleric.holy_empowerment` | Holy Empowerment | 55 | Buff ATK: +15% → +18% | ATK efetivo dos receptores por 3 s, sem acúmulo. |

### T2 · Firemage
Básico: **Ember Shot**. Skill: **Fireball**. Custo total: **138 PM**.

| Ordem / ID estável proposto | Melhoria | PM | Efeito funcional | Teste focal |
| --- | --- | ---: | --- | --- |
| 1 · `hero.firemage.flame_mastery` | Flame Mastery | 20 | ATK +10% | Dano de básico e skill. |
| 2 · `hero.firemage.burning_embers` | Burning Embers | 28 | Ember Shot: dano secundário 0,35 → 0,45 × ATK | Alvo principal continua 0,85; sem duplicar. |
| 3 · `hero.firemage.greater_explosion` | Greater Explosion | 40 | Raio de Fireball: 1,5 M → 1,8 M | Alvo secundário na faixa adicional; limite preservado. |
| 4 · `hero.firemage.infernal_blast` | Infernal Blast | 50 | Fireball: dano secundário 0,60 → 0,70 × ATK | Principal continua 1,00; sem queimadura. |

### T2 · Bard
Básico: **Sound Wave**. Skill: **War Anthem**. Custo total: **156 PM**.

| Ordem / ID estável proposto | Melhoria | PM | Efeito funcional | Teste focal |
| --- | --- | ---: | --- | --- |
| 1 · `hero.bard.resonance` | Resonance | 20 | Sound Wave: limite 2 → 3 alvos | Três atingidos uma vez; quarto excluído. |
| 2 · `hero.bard.echoing_anthem` | Echoing Anthem | 32 | Raio de War Anthem: 3 M → 3,45 M | Aliado no anel adicional recebe buff; torre excluída. |
| 3 · `hero.bard.lasting_melody` | Lasting Melody | 44 | Duração do buff: 5 → 5,5 s | Tempo real de modificação da cadência. |
| 4 · `hero.bard.song_of_war` | Song of War | 60 | Buff de frequência básica: +25% → +30% | Cadência dos aliados; sem alterar CDR nem somar buffs iguais. |

### T3 · Paladin
Básico: **Holy Cleave**. Skill: **Divine Judgment**. Custo total: **188 PM**.

| Ordem / ID estável proposto | Melhoria | PM | Efeito funcional | Teste focal |
| --- | --- | ---: | --- | --- |
| 1 · `hero.paladin.divine_armor` | Divine Armor | 25 | HP máximo +2 | HP inicial/máximo e barra. |
| 2 · `hero.paladin.sacred_blade` | Sacred Blade | 36 | Holy Cleave: 0,85 → 0,95 × ATK/alvo | Dano por alvo, limite 2. |
| 3 · `hero.paladin.radiant_judgment` | Radiant Judgment | 52 | Raio de Divine Judgment: 2 M → 2,3 M | Área real de dano e escudo; alvos dentro/fora. |
| 4 · `hero.paladin.divine_aegis` | Divine Aegis | 75 | Escudo: 20% → 25% do HP máximo do receptor | Absorção real por 4 s; reaplicação usa maior valor, sem somar. |

### T3 · Lancer
Básico: **Spear Thrust**. Skill: **Piercing Lance**. Custo total: **176 PM**.

| Ordem / ID estável proposto | Melhoria | PM | Efeito funcional | Teste focal |
| --- | --- | ---: | --- | --- |
| 1 · `hero.lancer.swift_advance` | Swift Advance | 25 | MOVE SPD +10% | Velocidade real durante deslocamento livre. |
| 2 · `hero.lancer.piercing_spear` | Piercing Spear | 36 | Spear Thrust: segundo alvo 0,60 → 0,75 × ATK | Primeiro permanece 1,00; ordem e limite preservados. |
| 3 · `hero.lancer.wide_thrust` | Wide Thrust | 50 | Largura total de Piercing Lance: 0,6 M → 0,75 M | Alvo no corredor adicional; comprimento não muda. |
| 4 · `hero.lancer.lance_mastery` | Lance Mastery | 65 | Piercing Lance: 1,25 → 1,40 × ATK/alvo | Dano de cada alvo, até seis; sem duplicação. |

### T3 · Druid
Básico: **Thorn Burst**. Skill: **Nature's Grasp**. Custo total: **183 PM**.

| Ordem / ID estável proposto | Melhoria | PM | Efeito funcional | Teste focal |
| --- | --- | ---: | --- | --- |
| 1 · `hero.druid.natural_vitality` | Natural Vitality | 25 | HP máximo +2 | HP inicial/máximo e barra. |
| 2 · `hero.druid.thorn_expansion` | Thorn Expansion | 38 | Raio de Thorn Burst ×1,15 | Área real do básico; limite 3, sem root. |
| 3 · `hero.druid.grasp_of_nature` | Grasp of Nature | 55 | Raio de Nature's Grasp: 80 → 92 px | Testar alvos no anel adicional e o limite de oito. |
| 4 · `hero.druid.ancient_roots` | Ancient Roots | 65 | Nature's Grasp: cada pulso 0,50 → 0,60 × ATK | Conferir impacto de 0,50 e dois pulsos. |

### T3 · Necromancer
Básico: **Shadow Bolt**. Skill: **Raise the Dead**. Custo total: **193 PM**.

| Ordem / ID estável proposto | Melhoria | PM | Efeito funcional | Teste focal |
| --- | --- | ---: | --- | --- |
| 1 · `hero.necromancer.shadow_power` | Shadow Power | 28 | Shadow Bolt: 1,00 → 1,15 × ATK | Dano de impacto; invocação não recebe este multiplicador. |
| 2 · `hero.necromancer.dark_reach` | Dark Reach | 35 | Alcance do ataque básico ×1,10 | Alvo na faixa adicional; spawn da skill inalterado. |
| 3 · `hero.necromancer.reinforced_bones` | Reinforced Bones | 55 | HP do esqueleto: 40% → 50% do HP máximo do invocador | Medir atributos na criação, sem dupla aplicação de maestria. |
| 4 · `hero.necromancer.undead_mastery` | Undead Mastery | 75 | ATK do esqueleto: 50% → 60% do ATK do invocador | Medir ATK e dano real da invocação; máximo 2 e vida 12 s mantidos. |

### T3 · Alchemist
Básico: **Volatile Flask**. Skill: **Corrosive Flask**. Custo total: **203 PM**.

| Ordem / ID estável proposto | Melhoria | PM | Efeito funcional | Teste focal |
| --- | --- | ---: | --- | --- |
| 1 · `hero.alchemist.light_equipment` | Light Equipment | 25 | MOVE SPD +10% | Velocidade real durante deslocamento livre. |
| 2 · `hero.alchemist.volatile_mixture` | Volatile Mixture | 38 | Raio de Volatile Flask ×1,15 | Alvo na faixa adicional; limite 3, sem poça no básico. |
| 3 · `hero.alchemist.concentrated_acid` | Concentrated Acid | 55 | Corrosive Flask: cada pulso 0,35 → 0,40 × ATK | Conferir dano por pulso e impacto de 0,75. |
| 4 · `hero.alchemist.advanced_corrosion` | Advanced Corrosion | 85 | Poça de Corrosive Flask: 5 → 6 s | Conferir o sexto pulso e a expiração da área. |

## 5. Contrato técnico do runtime

- Fonte única orientada a dados: ID estável, class_id, tier, ordem, título/descrição/ícone, cost_pm, requisitos (incluindo gate agregado), posição, efeitos tipados com alvo (atributo, básico, skill, status, summon), parâmetro e operação (add/relative multiply/set ou delta explícito). Reutilizar catálogo e pipeline existente. Tooltip e testes devem ler os mesmos dados efetivos. Validar referências a campos/consumidores e não ativar nó sem integração real. Não usar 56 condicionais espalhados pelo jogo.
- Resolver configuração efetiva por classe/raridade no início da arena, a partir de base + IDs adquiridos. Todas as duplicatas da classe e três raridades recebem o efeito, outras classes não (exceto efeitos coletivos intencionais). Recalcular a partir da base, nunca aplicar novamente sobre valor já modificado no load. Reutilizar pipeline de atributos existente; documentar ordem real de raridade, globais, individuais e buffs. Se não houver convenção, usar valores permanentes base/raridade com globais fixos existentes, depois bônus fixos da classe, depois percentuais permanentes somados por atributo e aplicados uma vez, por fim buffs temporários conforme sistema de status. Não alterar fórmulas antigas só para encaixar novo nó. +HP é delta fixo no estágio de atributo permanente; +ATK percentual incide sobre base efetiva permanente anterior a esse percentual. Preservar precisão fracionária (arredondar só apresentação se necessário). +10% frequência = frequência ×1,10, intervalo ÷1,10 em isolamento; não subtrair 10% do intervalo. Não alterar CDR com ATK SPD. CDR efetivo = base ×(1−CDR); limitar 25%.
- Multiplicadores específicos afetam somente básico/skill/campo declarado. Raios, largura, targeting, overlays e VFX derivam da mesma geometria; um aumento de raio não significa aumento de ângulo, limite de alvos ou distância de lançamento. Alcance aumenta distância válida de execução/lançamento e aquisição de alvo quando pertinente, sem criar território fixo nem alterar arbitrariamente raio de patrulha. Projéteis alteram velocidade real e tempo de voo; movimento altera velocidade de locomoção real. Não esperar impacto para liberar recuperação.
- Preservar independência de timers do básico e skill, prioridade da skill válida, carga inicial 0, recuperação de movimento 0,5 s após ação e regras de reposicionamento manual, pausa e relógio de simulação. Ataques continuam durante recuperação quando válidos; não somar 0,5 s ao CD. Sem duplo dano ou mudança de atribuição de kill/drop.
- Cleric somente cura/buff, sem invocar nem afetar torre. Bard não afeta torre ou CDR; buffs iguais não somam, Cleric e Bard distintos combinam. Paladin escudo sobre aliados inclusive si, não torre; maior valor restante/novo, sem somar. Druid mantém 2 ticks e resistência de boss. Alchemist mantém limite, duração, saída da poça, não acúmulo e exclusão do próprio dano; não alterar semântica de dano externo vigente. Necromancer único invocador: atributos do esqueleto calculados na criação a partir do invocador conforme regra vigente, não reaplicar maestria global/individual ao summon; manter limite 2, vida 12s, vínculo e ausência de recompensa por morte. Nenhuma habilidade nova, efeitos colaterais, status ou alteração de baseline quando nó desativado.
- Compra atômica lógica: validar ID, não adquirido, pré-requisitos/gate, saldo, efeito implementado; debitar PM uma vez, registrar, salvar e atualizar UI. Não comprar duplicado nem perder PM se falhar. Carregar saves antigos preservando saldo, moedas, reservas e IDs adquiridos; novos nós começam não adquiridos. Se IDs incompatíveis ou efeitos existentes equivalentes, mapear/migrar sem apagar, cobrar ou duplicar; reportar conflitos e bloquear somente operação insegura. Aplicar efeitos de combate na próxima arena normal.

## 6. Hero Lab e validação obrigatória

Reutilizar o Hero Lab em uso. Não criar implementação de combate paralela. Adicionar ou ampliar painel debug para escolher classe/raridade e perfil de maestria: nenhum, save real em leitura isolada, seleção de IDs individual ou cadeia/tier completo. Permitir testar um único nó fora da ordem exclusivamente como fixture do lab, nunca conceder na run real. Aplicar mudança por reset/spawn de cenário controlado (não alterar unidade em voo de forma ambígua). Exibir parâmetros efetivos antes/depois, nós ativos e métricas. Controles de básico/skill independentes, seed, pausa/passos, speed, overlays, dano, DPS, hits, cooldown, HP, cura efetiva, escudo absorvido, deslocamento/voo, alvos, duração de status e invocações conforme tipo. Usar o mesmo resolver, combate, targeting e status da arena. Estado temporário, sem moedas, PM, recompensas ou alterações no save; verificar save antes/depois, inclusive sair/reiniciar. Oculto por padrão em produção.

Testes:
- 56 casos focais do catálogo, com baseline/upgrade, fixture isolada e assert numérico do resultado de gameplay (não apenas presença de campo ou tooltip). Usar tolerância numérica e alvo resistente. Área: inimigos/aliados no anel/faixa adicional e fora da área nova; limites: pelo menos N+1 candidatos; velocidade: posição e tempo reais; cura/escudo/status/summon: resultado efetivo. Preservar regras de dano e imunidades.
- Testar todas as 42 variantes em baseline e cadeia completa da classe; duplicatas da mesma classe, classe diferente, upgrades globais combinados, buffs Cleric+Bard, escudos, sobreposição, bosses, mortes, projétil em voo, pausa e 0,25×–4×, recuperação. Comparar sem maestria versus versão anterior. Testar hordas de 10/25/50/100 conforme lab, desempenho e limpeza de cena.
- Testar compra: saldo insuficiente/repetição/reload, drag sem compra; 3 nós T1 não liberam T2; 4 de uma única classe não liberam T2; 4 em ≥2 liberam T2 mesmo saldo zero; equivalentes T2/T3; T3 exige T2 liberado; tentar comprar ID oculto deve falhar. Todos os 56 nós alcançáveis; custo total 1878; catálogo antigo íntegro; ausência de linhas cruzadas e tooltips corretos.
- Run real: perfil novo ou fixture isolada legal, adquirir melhoria com PM, iniciar arena, demonstrar mesmo efeito medido no lab, terminar e reabrir save; testar ao menos um modificador por família (atributo, geometria, cap, timer, projétil, status, summon) e todos os 56 via caminho compartilhado de resolução. Não alegar playtest real sem executá-lo.
- Pacing: registrar PM por run, duração, kills, nível, compras e saldo em runs 1–3 e amostra de 10 runs; comparar economia/torre vs heróis e composições com duplicatas e suporte. Medir tempo até primeiro nó T1/T2/T3 e completude. Não alterar custos definitivos com base apenas em estimativas; propor ajustes com evidência e aguardar aceite.

## 7. Plano de execução para Codex

1. Auditar AGENTS.md, CONTEXT/TASKS/DECISIONS, catálogo local, IDs/custos/posições, saves, pipeline de atributos, skills e Hero Lab. Registrar baseline e divergências. Preservar alterações locais do usuário.
2. Integrar catálogo e resolver tipado, gates e testes de dados; implementar consumidores reais para cada família de efeito. Fazer testes de regressão baseline antes de tornar cada nó comprável.
3. Redesenhar/expandir região Heroes e ajustar layout geral para eliminar cruzamentos; integrar compra, saves, atlas, tooltip, revelação; testar navegação.
4. Integrar Hero Lab com seletor de maestrias e métricas; rodar 56 testes, 42 variantes, combinações e validações da árvore; demonstrar run real e playtest visual quando possível. Corrigir falhas dentro do escopo.
5. Atualizar documentação local de progresso, decisões e pendências. Entregar relatório com arquivos alterados, total real de nós, custos, IDs, topologia/validação, tabela dos 56 efeitos com testes e resultados, evidências do lab/arena, migração, testes não executados, métricas de pacing e instruções de reprodução. Não declarar balanceamento final, aprovação A03 ou testes não executados. Sem commit/push do jogo sem autorização específica.

**Aceite:** todos os 56 efeitos funcionais, 3 tiers hierárquicos, compras/persistência íntegras, layout sem cruzamentos, Hero Lab e arena compartilhando runtime, nenhuma regressão crítica. Se algum efeito não puder ser implementado com segurança, não vendê-lo e relatar bloqueio exato; entrega não é completa até corrigir.
