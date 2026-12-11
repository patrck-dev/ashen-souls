# Inventário de sprites

A revisão [Hero Animation System 1.1](HERO_ANIMATIONS.md) usa os 28 PNGs na raiz de `assets/runtime/heroes/`. Os caminhos individuais de herói nas tabelas abaixo fazem parte do inventário histórico.

Etapa 02, 07/12/2026. Os caminhos da tabela são relativos a `assets/source/` e `assets/runtime/`. Os doze derivados são cópias PNG verificadas por SHA-256, com dimensões e transparência originais. O `.gdignore` mantém os originais fora da importação do Godot.

| Original | Derivado de jogo | Tela (px) | Silhueta (px) | Orientação |
| --- | --- | --- | --- | --- |
| `heroes/knight/knight.png` | `heroes/knight/sprite.png` | 64 × 64 | 42 × 56 | Direita |
| `heroes/mage/mage.png` | `heroes/mage/sprite.png` | 64 × 64 | 42 × 59 | Direita |
| `heroes/archer/archer.png` | `heroes/archer/sprite.png` | 64 × 64 | 44 × 55 | Direita |
| `enemies/goblin.png` | `enemies/goblin/sprite.png` | 46 × 52 | 36 × 45 | Direita |
| `enemies/skeleton.png` | `enemies/skeleton/sprite.png` | 60 × 60 | 49 × 56 | Direita |
| `enemies/zombie.png` | `enemies/zombie/sprite.png` | 48 × 58 | 35 × 52 | Direita |
| `tower/tower_0.png` | `tower/sprite.png` | 162 × 186 | 117 × 184 | Frontal |
| `tower/tower_1.png` | `tower/tower_1.png` | 162 × 186 | 122 × 183 | Frontal |
| `crystal/crystal_white.png` | `crystal/white.png` | 16 × 16 | 8 × 11 | — |
| `crystal/crystal_blue.png` | `crystal/blue.png` | 16 × 16 | 8 × 11 | — |
| `crystal/crystal_pink.png` | `crystal/pink.png` | 16 × 16 | 8 × 11 | — |
| `crystal/crystal_yellow.png` | `crystal/yellow.png` | 16 × 16 | 8 × 11 | — |

A silhueta mede o retângulo que contém os pixels com alfa maior que zero. O validador do Studio conferiu a integridade, dimensões e transparência dos doze originais e derivados. Onze arquivos têm apenas alfa 0 ou 255. A variante da torre tem quatro pixels com alfa parcial, preservados no derivado.

## Enquadramento

A [cena de prévia](../scenes/sprite_preview.tscn) abre com F6 quando selecionada no editor. Cada `Sprite2D` usa a textura em escala nativa. O deslocamento vertical do sprite alinha os pés ou a base à linha de referência e compensa a margem transparente. Os controles da prévia espelham apenas os personagens.

O viewport de 640 × 360 foi aprovado para a próxima etapa. A altura visível dos heróis fica entre 55 e 59 px (15–16% da tela), a dos inimigos comuns entre 45 e 56 px (13–16%) e a da torre base em 184 px (51%). Um viewport interno de 1280 × 720 reduziria essas proporções à metade com as mesmas texturas. Na revisão em janela de 1280 × 720 (2×) e 1000 × 650 (1× com margens), as silhuetas ficaram legíveis, os sprites couberam sem recortes e o filtro nearest manteve as bordas nítidas. Reavaliar a área ocupada pela torre central com a arena montada.

## Auditoria v0.2 · 09/12/2026

Localizados os 14 IDs em `assets/runtime/heroes/<id>/sprite.png`. Todos têm 64 × 64 px, alfa binário e SHA-256 distinto entre os derivados. A orientação abaixo é uma leitura da pose no catálogo para preparação de dados. Os 11 sprites novos aguardam configuração de combate em B02-B.

| ID | Silhueta | Pose observada | PNG separado em `assets/source/heroes/` |
| --- | --- | --- | --- |
| alchemist | 37 × 57 | Três quartos para a direita | — |
| archer | 44 × 55 | Direita | `archer/archer.png` |
| assassin | 39 × 56 | Três quartos para a direita | — |
| barbarian | 55 × 60 | Quase frontal | — |
| bard | 36 × 58 | Três quartos para a direita | — |
| cleric | 45 × 57 | Três quartos para a direita | — |
| druid | 40 × 61 | Quase frontal | — |
| firemage | 41 × 55 | Três quartos para a direita | — |
| knight | 42 × 56 | Direita | `knight/knight.png` |
| lancer | 43 × 63 | Três quartos para a direita | — |
| mage | 42 × 59 | Direita | `mage/mage.png` |
| necromancer | 39 × 55 | Três quartos para a direita | — |
| paladin | 44 × 54 | Três quartos para a direita | — |
| guardian | 50 × 52 | Quase frontal, escudo à direita | — |

Origem do acervo de personagens, inimigos, torres e cristais: arquivos locais fornecidos pelo usuário. Autoria e termos de distribuição desse acervo ainda carecem de registro no projeto. As três cópias de Knight, Archer e Mage correspondem aos originais separados. As outras 11 entradas foram encontradas somente em runtime e os arquivos foram preservados no local encontrado.

## Lacunas atuais

- **Boss:** falta a textura dedicada. A prévia e a fase de chefe reutilizam provisoriamente o Skeleton com tonalidade vermelha. Substituir quando houver um original.
- As pastas `environment/` e `effects/` seguem sem imagens originais. Para os kits de UI selecionados, consulte [Assets de terceiros](THIRD_PARTY_ASSETS.md).
