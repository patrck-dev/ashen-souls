# Hero Animation System 1.1

O combate da run e o Hero Lab usam o mesmo controlador. Cada classe compartilha um perfil de animação e 14 recortes em cache entre suas instâncias e raridades. O controlador troca o `AtlasTexture` do `Sprite2D`, acompanha o deslocamento efetivo e espelha o pivô quando a orientação horizontal muda. A seleção e o drop usam uma área estável de 64 × 64 px.

| Estado | Parâmetro inicial | Repetição |
| --- | --- | --- |
| Idle | 4 quadros a 4 FPS | Contínua |
| Run | 4 quadros a até 8 FPS na locomoção normal, proporcionais à distância percorrida em relação à velocidade de perseguição | Contínua enquanto houver deslocamento |
| Basic Attack | 1 quadro por 0,15 s | Uma vez |
| Skill | 4 quadros a 8 FPS | Uma vez |
| Hit | 1 quadro por 0,50 s | Uma vez por reação |
| Faint | 1 quadro por 0,10 s antes da dessaturação, dissolução e cinzas | Retido até o fim do efeito |

O perfil `HeroAnimation` de cada classe configura os pivôs, o quadro do básico, a velocidade visual e o quadro de aplicação da skill. O projétil, dano, empurrão, buff ou escudo sai quando começa o quadro indicado.

| Quadro | Tempo nominal a 8 FPS | Heróis |
| --- | --- | --- |
| 2º | 0,125 s | Alchemist |
| 3º | 0,250 s | Barbarian, Bard, Paladin, Lancer e Druid |
| 4º | 0,375 s | Archer, Knight, Guardian, Mage e Firemage |

A recarga começa na aceitação da skill. A recuperação de movimento começa na aplicação. A morte do herói cancela ações pendentes, e a invalidação do alvo cancela ações direcionadas ainda pendentes. Hit prevalece na apresentação e deixa ações já iniciadas avançarem. Cleric e Necromancer aplicam no primeiro quadro. Twin Strike mantém o intervalo próprio entre os dois golpes.

Na patrulha, o avanço dos quadros acompanha a distância realmente percorrida. Ao parar, o herói volta ao Idle. A duração de trechos e pausas segue o relógio da IA. No Lancer, Spear Thrust e Piercing Lance exibem a estocada horizontal a partir do cabo da lança, a 28 px acima dos pés e 18 px à frente do centro do herói. Sword Slash (Knight) e Shield Bash (Guardian) exibem o efeito na altura do tronco, a 30 e 27 px acima dos pés. O overlay do Hero Lab exibe a área que aplica dano no plano do chão.

## Hit e proteção

A reação começa com duas piscadas vermelhas no sprite do herói. Na duração padrão de Hit, cada piscada dura 0,075 s, com 0,075 s de cor normal entre elas. O sprite recupera sua cor original após a segunda piscada ou ao entrar em Faint.

Dano efetivo e não fatal inicia Hit. A reação bloqueia locomoção autônoma e novas ações por 0,50 s, com cooldowns e recuperação avançando em paralelo. Após o Hit, a proteção dura 1,00 s. Dano durante qualquer janela continua reduzindo HP e não reinicia os tempos. A redução após os escudos vale 0% na run. O Lab oferece a variante de 25% no mesmo pipeline. Dano fatal invalida a unidade de imediato, cancela ações pendentes e preserva somente o snapshot Faint para o efeito. A recuperação de movimento após ações continua em 0,50 s.

## Assets

O Knight voltou ao perfil original, com células de 64 px para locomoção e reação e de 128 px para ataques. Os derivados do teste de 80 px permanecem disponíveis no perfil `Animation80` de [knight.tres](../data/heroes/knight.tres).

Os 28 PNGs ficam em `assets/runtime/heroes/`. Os ataques usam células de 128 × 128 px em escala nativa. Idle, Run, Hit e Faint usam células de 64 × 64 px nos spritesheets principais de 256 × 192 px, incluindo o Bard. Os retratos recortam a primeira pose de Idle, incluindo nas cartas, no recrutamento, na Coleção e nos consumidores da loja. As 14 subpastas legadas, contendo um `sprite.png` e seu metadado de importação cada, foram retiradas depois da migração. Originais e `.gdignore` permanecem em `assets/source/`.

A revisão segue a [especificação oficial de animação](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/hero-animations.md), o Master GDD, Hero Basic Attacks 1.0 e Hero Skills 1.1.

## Reprodução

Execute `python tools/validate.py --test-input`. Para a matriz gráfica das poses, rode o Godot do Studio com `--path . --fixed-fps 60 --disable-vsync --script res://tests/hero_animations.gd -- --capture-dir <diretório-existente>`. O teste também executa o cerco de Guardian, Knight e Paladin com as duas configurações e mede a atualização de 100 heróis e 100 inimigos. O fluxo gráfico da loja à arena pode ser reproduzido com `res://tests/b04_playtest.gd`.

## Validação de 10/12/2026

A suíte do projeto passou nas 19 etapas, com `GODOT_SMOKE_OK` e as 42 combinações de classe e raridade. A inspeção gráfica em 1600 × 900 cobriu os seis estados, a sequência completa da skill, o espelhamento e a dissolução sobre o atlas. O playtest gráfico B04 registrou derrota na seed 704 com 31 cristais e vitórias nas seeds 21 e 88 com 48 e 47 cristais. A validação do Studio aprovou importação e cena. O importador emitiu o diagnóstico conhecido `Safe save failed` no smoke isolado do Studio.

Cerco no Lab com seis Goblins, mesmas fases iniciais de ataque nas duas configurações e 28 HP iniciais por herói. Cada herói recebeu 28 de dano efetivo até a morte em ambas as opções. O DPS divide o dano causado pelo tempo vivo.

| Herói | Sobrevivência 0% / 25% | DPS 0% / 25% | Tempo em Hit 0% / 25% |
| --- | ---: | ---: | ---: |
| Guardian | 6,60 / 7,90 s | 2,05 / 1,71 | 2,50 / 2,88 s |
| Knight | 6,60 / 7,70 s | 1,94 / 1,66 | 2,50 / 2,68 s |
| Paladin | 8,10 / 9,40 s | 6,96 / 6,00 | 2,50 / 3,00 s |

O cenário gráfico de carga iniciou com 100 heróis e 100 inimigos por configuração e comparou retratos estáticos com animações no mesmo executável. Os inimigos puderam se mover e o dano inimigo ficou desativado para isolar o custo visual. A atualização síncrona usa 240 passos. O quadro inclui 60 renderizações com VSync desligado no Godot 4.7.2 Compatibility e Radeon RX 580. A memória é a variação de `MEMORY_STATIC` do Godot em relação ao início de cada cenário. Os recursos de classe já estavam carregados, então esses valores incluem alocações de combate e não estimam a VRAM dos spritesheets.

| Representação | Atualização média | Quadro gráfico médio | Memória estática adicional |
| --- | ---: | ---: | ---: |
| Estática | 10,12 ms | 7,71 ms | 4,64 MiB |
| Animada | 11,24 ms | 9,10 ms | 3,93 MiB |

Próxima tarefa após o aceite. Medir o impacto de Hit na progressão com outras formações e comparar os tempos até 20 e 50 pontos.

## Arquivos

- Perfil e controlador novos em `scripts/combat/hero_animation.gd` e `scripts/combat/hero_animation_player.gd`. A cena `scenes/hero.tscn` instala o controlador. Os 14 perfis em `data/heroes/<id>.tres` registram quadros e pivôs.
- Integração de combate em `scripts/combat/{arena_combat,hero,hero_config,hero_skills,health,hero_drag,death_effects}.gd`. A integração de laboratório e métricas fica em `scripts/combat/{hero_lab,lab_metrics}.gd`.
- Retratos adicionais em `data/heroes/{archer,knight,mage}_portrait.tres`, compartilhados pela prévia, catálogo e menu. Consumidores diretos migrados em `scenes/sprite_preview.tscn`, `scenes/ui/iron_menu.tscn` e `scripts/ui/b01_preview.gd`.
- Verificação em `tests/{hero_animations,death_effects,b02_b}.gd` e `tools/validate.py`. Documentação em `docs/{HERO_ANIMATIONS,HERO_LAB,CONTEXT,GAME_DESIGN,TASKS,DECISIONS,SPRITES,DEATH_EFFECTS}.md`.

[Controlador](../scripts/combat/hero_animation_player.gd) · [Perfil](../scripts/combat/hero_animation.gd) · [Teste](../tests/hero_animations.gd) · [Controles do Lab](HERO_LAB.md)
