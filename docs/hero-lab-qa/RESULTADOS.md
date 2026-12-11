# Validação de Hero Skills 1.0 e Hero Lab 1.0

**10/12/2026 · Godot 4.7.2 Compatibility · Windows x64**

Build local de desenvolvimento `0.2.0-hero-skills.4`. O pipeline verificou os checksums dos 364 recursos do PCK e executou o smoke do binário exportado, incluindo a abertura do Hero Lab. [Arquivo ZIP](../../builds/ashen-souls/0.2.0-hero-skills.4/windows-x64/debug/ashen-souls-0.2.0-hero-skills.4-windows-x64-debug.zip)

## Casos executados

- `tools/validate.py --test-input` inclui o smoke da sessão, a matriz de viewport, os testes de arena e IA, reposicionamento, combate, progressão, raridades, pacotes, maestria, save e movimentação do Starter Kit. A suíte de habilidades verifica as 14 classes nas três raridades.
- A matriz de combate testa ativações automáticas, cadência e recargas, multiplicadores fracionários, áreas e seus limites, cura, absorção, lentidão, dois ticks de raízes, cinco segundos de poça, sobreposição defasada, resistência do chefe, hits pendentes e projéteis após morte. Também verifica o limite e o descarte das invocações.
- O teste do Lab cobre pausa, passo, 0,25× e 4×, reposicionamento, formação duplicada, seis formações de inimigos, maestria ligada e desligada, ondas de Survival e exportação JSON. Compara o estado da sessão e o conteúdo do save de teste antes e depois de sair.
- O playtest gráfico usa comandos de entrada injetados pelo teste B04 para abrir os pacotes, iniciar o combate e retornar à loja. As capturas das habilidades são do renderizador Compatibility com a arena real e o Lab em pausa.
- A revisão `.4` corrige o acesso a um alvo já liberado. O novo caso automatizado reproduziu a falha original e passou após a correção, em headless e com renderização. O Necromancer e o esqueleto voltam à patrulha e adquirem outro alvo após morte ou remoção em grupo.

## Ciclo de loja e run

| Seed | Equipe | Resultado | Tempo | Cristais | HP da torre | Pico de inimigos |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| 704 | Guardian | Derrota | 65,92 s | 22 | 0 | 10 |
| 26 | Mage, Barbarian | Vitória | 114,17 s | 56 | 21 | 8 |
| 88 | Guardian, Barbarian, Firemage, Barbarian, Mage | Vitória | 101,60 s | 55 | 34 | 5 |

## Desempenho

Cinco heróis adquiridos, com um esqueleto vivo observado, e inimigos invulneráveis com IA ativa. Os tempos são da máquina de validação com Radeon RX 580. A coluna de simulação mede o custo médio de 240 chamadas de 1/60 s. A coluna gráfica mede o intervalo de 90 quadros renderizados sob o teste automatizado, que inclui a espera do renderizador e o ritmo do teste. O FPS é o inverso desse intervalo.

| Inimigos | Simulação por passo | Quadro renderizado | FPS do teste |
| ---: | ---: | ---: | ---: |
| 10 | 0,501 ms | 33,80 ms | 29,6 |
| 25 | 0,916 ms | 34,36 ms | 29,1 |
| 50 | 1,610 ms | 35,50 ms | 28,2 |
| 100 | 3,736 ms | 38,46 ms | 26,0 |

## Evidências

- Tier 1 · [Knight](knight.png) · [Archer](archer.png) · [Mage](mage.png) · [Assassin](assassin.png)
- Tier 2 · [Guardian](guardian.png) · [Barbarian](barbarian.png) · [Cleric](cleric.png) · [Firemage](firemage.png) · [Bard](bard.png)
- Tier 3 · [Paladin](paladin.png) · [Lancer](lancer.png) · [Druid](druid.png) · [Necromancer](necromancer.png) · [Alchemist](alchemist.png)
- Enquadramento · [Lab em 1024 × 768](viewport-1024x768.png) · [Preparação](ashen-souls-b04-preparacao.png) · [Arena](ashen-souls-b04-arena.png) · [Derrota](ashen-souls-b04-derrota.png) · [Vitória](ashen-souls-b04-vitoria.png) · [Formação máxima](ashen-souls-a03-formacao-maxima.png)

Reprodução a partir da raiz do projeto, com um diretório de capturas existente.

```powershell
$studioTools = Get-Content ../../studio/config/tools.local.json | ConvertFrom-Json
& $studioTools.python tools/validate.py --test-input
& $studioTools.godot --fixed-fps 60 --path . --resolution 1280x720 --script res://tests/hero_skills.gd -- --capture-dir docs/hero-lab-qa
& $studioTools.godot --fixed-fps 60 --path . --resolution 1280x720 --script res://tests/b04_playtest.gd -- --capture-dir docs/hero-lab-qa
$env:PYTHONUTF8 = '1'
$env:PYTHONIOENCODING = 'utf-8'
& $studioTools.python ../../studio/tools/build.py (Get-Location).Path --version 0.2.0-hero-skills.4 --mode debug --output-root builds --zip --smoke
```

## Arquivos principais

| Área | Novos | Alterados |
| --- | --- | --- |
| Catálogo e combate | `data/hero_skills.json`, `hero_skill.gd`, `hero_skills.gd`, `skill_status.gd` | `arena_combat.gd`, `hero.gd`, `hero_loadout.gd`, `combat_unit.gd`, `health.gd`, `projectile.gd`, `enemy.gd`, `enemy_config.gd`, `data/enemies/boss.tres` |
| Apresentação e laboratório | `skill_visuals.gd`, `hero_lab.gd`, `lab_metrics.gd` | `game_session.gd`, `mastery_progress.gd`, `iron_shop.gd`, `pack_card.gd`, `scenes/pack_card.tscn` |
| Validação | `tests/hero_skills.gd` e capturas desta pasta | `tests/heroes.gd`, `tests/b04_playtest.gd`, `tools/validate.py` |
| Documentação | `HERO_SKILLS.md`, `HERO_LAB.md`, este relatório | `CONTEXT.md`, `GAME_DESIGN.md`, `TASKS.md`, `DECISIONS.md` |

## Aceite e balanceamento

Os efeitos são procedurais e provisórios. Densidade de partículas e leitura de múltiplos efeitos ainda merecem conferência em playtest humano, em especial com overlays técnicos e números ligados ao mesmo tempo. Os valores de contribuição por tier continuam sendo metas de avaliação. A próxima tarefa é comparar composições e tempo de sobrevivência com as métricas exportadas após o aceite desta entrega.

