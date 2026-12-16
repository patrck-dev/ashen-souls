# Filtragem por contexto

**16/12/2026 · Ajuste de interface.** O canvas usa Nearest por padrão. A raiz da arena e do Hero Lab usa Linear para os elementos do mundo que herdam o filtro. A interface e as cartas usam Nearest. Overrides específicos de efeitos e animações continuam respeitados. A configuração fica em `project.godot`, `scenes/arena.tscn` e `scripts/combat/hero_lab.gd`.

Verificação focal com `GODOT_SCOPED_FILTER_OK` e `GODOT_SMOKE_OK`. Os resultados históricos abaixo correspondem ao padrão global anterior.

**11/12/2026 · Padrão aprovado.** Linear é o filtro global para sprites, cenário, interface, ícones e efeitos que usam texturas 2D. O jogo mantém sua arte 1× e a composição lógica de 1280 × 720. [Display & Rendering System 1.0](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/display-rendering.md)

## Auditoria

- O filtro padrão do canvas foi definido em `project.godot`. A auditoria retirou os overrides de seis cenas de interface, dos ícones da Maestria e das camadas da arena. A busca em cenas, recursos e scripts também cobriu viewports, CanvasTexture e samplers de shader.
- Os atlas de animação e retrato dos heróis já usavam `filter_clip`. Os 33 recursos de atlas dos ícones de Maestria receberam a mesma proteção, preservando suas regiões.
- Settings conserva o fluxo de Apply, Keep Changes, Revert, timeout e Restore Defaults para modo e resolução da janela. A chave legada `display/texture_filtering` é ignorada na leitura. Ao confirmar as configurações de vídeo, o jogo retira essa chave e conserva as demais preferências.
- O experimento de seleção de filtro foi encerrado após a comparação visual. A implementação mantém as escalas, a câmera, o viewport, o stretch, o material de dissolução e a configuração de antialiasing da versão anterior.

## Validação

A matriz gráfica cobre a partida real e o Hero Lab em 1280 × 720, 1600 × 900, 1920 × 1080, 2560 × 1440, 3840 × 2160, 2560 × 1080, 3440 × 1440 e na janela personalizada de 1537 × 861. A amostra do framebuffer verifica a mistura bilinear em um sprite do mundo e em uma textura da interface. A região de teste é cercada por texels vermelhos para detectar vazamento. A cena inclui herói em ataque, inimigo rotacionado, torre, cristal e snapshot da dissolução.

As resoluções acima de Full HD foram renderizadas em janelas nativas maiores que o monitor disponível. A validação de Settings confirmou Linear no reinício com a chave legada e após Restore Defaults. Também confirmou a preservação das demais chaves ao salvar. A matriz gráfica de viewport passou com redimensionamento, maximização e fullscreen. A próxima conferência é a leitura de sprites e ícones em monitores físicos QHD, 4K e ultrawide. [Matriz de viewport](ADAPTIVE_VIEWPORT.md)

### 200 inimigos em Full HD

Godot 4.7.2 Compatibility e Radeon RX 580. Foram 120 frames medidos após 20 de aquecimento, com VSync desligado no cenário de teste e simulação em passos de 1/60 s. As duas cenas conservaram 200 inimigos durante a medição.

| Cena | FPS médio | Frame médio | P95 |
| --- | ---: | ---: | ---: |
| Partida | 118,6 | 8,44 ms | 13,09 ms |
| Hero Lab | 135,9 | 7,36 ms | 11,07 ms |

## Reprodução

A suíte `python tools/validate.py --test-input` passou nas 23 etapas. Em janela independente, execute a matriz com a medição:

```powershell
$studioTools = Get-Content ../../studio/config/tools.local.json | ConvertFrom-Json
& $studioTools.godot --path . --script res://tests/texture_filtering.gd -- --measure-load
```

Defina `ASHEN_FILTER_CAPTURES` como um diretório existente para guardar as capturas.
