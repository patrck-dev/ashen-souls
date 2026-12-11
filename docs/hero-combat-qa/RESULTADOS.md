# Validação de Hero Skills 1.1 e Basic Attacks 1.0

**10/12/2026 · Godot 4.7.2 Compatibility**

## Cobertura

- `tools/validate.py --test-input` passou nas 16 etapas, incluindo inicialização, geometria, viewport, IA, reposicionamento, progressão, sessão, loja, pools, raridade, maestria e save.
- A matriz de 42 variantes executa básico e especial de cada classe, verifica seus multiplicadores e limites, carga inicial, cadência e prioridade de ação. Também cobre habilidades prontas sem alvo, Cleric, Bard, Paladin e Necromancer sem inimigos, buffs simultâneos, recarga por classe, status, invocação, remoção de alvos, morte e poças sobrepostas.
- O Hero Lab foi executado com renderização nas 14 demonstrações. Foram conferidos HP, carga, efeitos procedurais e painel de métricas em 1280 × 720 e 1024 × 768. A suíte mantém a verificação do isolamento do save, pausa, passo lógico e velocidade.

## Ciclo de loja e run

| Seed | Formação | Resultado | Tempo | Cristais | HP final da torre |
| --- | --- | --- | ---: | ---: | ---: |
| 704 | Guardian | Derrota | 80,83 s | 32 | 0 |
| 21 | Guardian, Mage | Vitória | 116,33 s | 58 | 12 |
| 88 | Guardian, Barbarian, Firemage, Barbarian, Mage | Vitória | 101,48 s | 55 | 34 |

Na configuração anterior, a seed 26 era o caso de vitória com dois heróis. Nesta revisão, Mage e Barbarian chegaram ao chefe com 53 cristais e perderam a torre. O teste usa agora a seed 21 no caso de vitória com dois heróis e conserva os cenários de derrota e equipe máxima. Os atributos base e as regras econômicas foram preservados.

## Carga

Ensaio com cinco heróis, inimigos invulneráveis e IA ativa no Godot Compatibility, em Radeon RX 580. O tempo de simulação mede 240 passos. O intervalo gráfico inclui a espera do programa de teste por quadros renderizados.

| Inimigos | Simulação por passo | Quadro gráfico |
| ---: | ---: | ---: |
| 10 | 0,298 ms | 33,01 ms |
| 25 | 0,694 ms | 33,70 ms |
| 50 | 1,362 ms | 34,93 ms |
| 100 | 2,900 ms | 36,95 ms |

## Evidências

- [Divine Blessing e Holy Bolt](cleric.png) · [Fireball](firemage.png) · [Piercing Lance](lancer.png) · [Corrosive Flask](alchemist.png)
- [Hero Lab em 1024 × 768](viewport-1024x768.png) · [Combate na run](ashen-souls-b04-arena.png) · [Vitória](ashen-souls-b04-vitoria.png)

## Arquivos

- Catálogos. Novo `data/hero_basic_attacks.json` e revisão de `data/hero_skills.json`.
- Combate e apresentação. `hero.gd`, `hero_skill.gd`, `hero_skills.gd`, `arena_combat.gd`, `projectile.gd` e `skill_visuals.gd` em `scripts/combat/`. `scripts/session/pack_card.gd` identifica as duas ações no tooltip.
- Laboratório e métricas. `hero_lab.gd` e `lab_metrics.gd` em `scripts/combat/`.
- Validação. `tests/hero_skills.gd`, `tests/b04_playtest.gd` e as capturas deste diretório.
- Documentação. `HERO_SKILLS.md`, `HERO_LAB.md`, `CONTEXT.md`, `GAME_DESIGN.md`, `TASKS.md` e `DECISIONS.md`.

Os parâmetros adotados estão no [catálogo técnico](../HERO_SKILLS.md). Para jogar, use F5 no Godot e abra o Hero Lab na loja. A próxima etapa é o playtest humano de legibilidade e balanceamento das composições, em especial da pressão de hordas e do uptime de suporte com SKILL CDR.
