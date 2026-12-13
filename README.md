# Ashen Souls

Protótipo 0.2 de defesa de torre e combate automático em pixel art para PC. Em um perfil novo, **F5** abre a loja Arsenal de Ferro com 5 moedas e duas ofertas Common. Compre um Common por 3 moedas, escolha **Preparar run**, abra o pacote reservado e selecione **Iniciar combate**. Vitória ou derrota credita cristais de maestria e repõe moedas até a capacidade atual. As ofertas são renovadas ao voltar à loja.

Arraste um herói vivo com o botão esquerdo. Verde indica um destino válido e vermelho indica bloqueio. Um drop válido atualiza o anchor e inicia o cooldown global de 5 s. Aos 20 cristais começa o nível 2. Aos 50, surge o chefe. Derrote-o com a torre viva para vencer. **F2** alterna o mapa de inspeção durante o combate. A prévia de sprites pode ser aberta em `scenes/sprite_preview.tscn` com **F6** no editor.

## Abrir o projeto

1. No Codex Desktop, em modo **Codex**, adicione um projeto local e selecione `C:/GameDev/projects/ashen-souls` como pasta principal. Abra um chat local nele e comece por `AGENTS.md` e `docs/CONTEXT.md`. [Projetos locais no Codex](https://learn.chatgpt.com/docs/projects#use-local-projects-for-folders-and-codebases)
2. No Gerenciador de Projetos do Godot 4.7.2, escolha **Importar**, selecione `C:/GameDev/projects/ashen-souls/project.godot` e abra no editor. Pressione **F5** para executar a cena principal. [Gerenciador de Projetos do Godot](https://docs.godotengine.org/en/stable/tutorials/editor/project_manager.html#opening-and-importing-projects)

| Configuração | Valor inicial |
| --- | --- |
| Renderizador | Godot Compatibility |
| Referência / janela inicial / mínimo | 1280 × 720 / 1920 × 1080 / 960 × 540 |
| Câmera da arena | Centrada na base da torre, com expansão adaptativa |
| Renderização | `canvas_items` com `expand`, escala fracionária e zoom 1× |
| Escala e filtro | Mesma composição em 16:9, Linear global e movimento subpixel |
| Plataforma de exportação | Preset Windows x64 (`x86_64`) |

## Comparar a interface da v0.2

No editor, abra [`scenes/ui/b01_preview.tscn`](scenes/ui/b01_preview.tscn) e pressione **F6**. Use **1** para Vitrine de Bronze e **2** para Arsenal de Ferro. Passe o mouse sobre as ofertas e os indicadores, selecione um Common, experimente **Tab** com **Enter** e acione **Ver formação**. Os valores são ilustrativos. **F11** alterna tela cheia em uma janela independente.

**F5** abre a loja jogável da v0.2, com as 14 classes e o sorteio por tier. Use a **Mastery Tree** para investir os cristais ganhos em runs e desbloquear ofertas e melhorias. O progresso é salvo localmente. Consulte o [guia da Mastery Tree](docs/MASTERY.md), os [perfis de combate](docs/HERO_PROFILES.md), o [Design System](docs/UI_DESIGN.md) e o [registro de licenças](docs/THIRD_PARTY_ASSETS.md).

Para o playtest final, percorra **Comprar Common → Preparar run → Iniciar combate → Voltar à loja → Mastery Tree**. Arraste um herói vivo para uma área livre e confira o feedback de recarga. Os [cenários de encerramento](docs/TASKS.md#fechamento-a03) usam a cena principal e um perfil isolado. O [guia de resolução adaptativa](docs/ADAPTIVE_VIEWPORT.md) descreve a câmera, o spawn e a matriz de validação.

Durante o combate no Godot, os botões **1x**, **2x** e **4x** no canto superior esquerdo da HUD selecionam a velocidade. Cada run começa em 1×. Volte para 1× quando quiser avaliar o tempo de reação ou reposicionar com mais precisão.

## Validação

Na raiz do jogo, rode `python tools/validate.py --test-input`. Se `python` apontar para o alias do Windows, use o executável definido no `config/tools.local.json` do Studio. O validador cobre importação, smoke, câmera, combate, heróis, reposicionamento, progressão, pacotes e reinício da sessão. A opção `--test-input` também verifica a orientação na prévia e a movimentação na demonstração do Starter Kit.

As marcas de chão branca, azul e violeta indicam os tiers 1, 2 e 3 dos heróis. O jogo gera a seed de cada run internamente. Os testes podem fornecer uma seed fixa para repetir um cenário. O argumento de usuário `--inspect-arena` após `--` exibe o mapa de inspeção quando a arena é carregada.

**F3** alterna o contador de FPS. **F4** alterna a inspeção da IA inimiga. O círculo dourado mostra onde o inimigo pode adquirir um herói. A linha verde aponta para o herói em foco e a linha salmão aponta para a torre. Use `--inspect-enemy-ai` após `--` para abrir a arena com essa inspeção ativa.

## Assets

Coloque PNGs originais e editáveis Aseprite em `assets/source/` e preserve seu `.gdignore`. O Godot usa os derivados de `assets/runtime/`. Consulte o [inventário de sprites](docs/SPRITES.md) para ver caminhos, dimensões, orientações e lacunas.

## Documentação

[Contexto de continuidade](docs/CONTEXT.md) · [Design](docs/GAME_DESIGN.md) · [Roadmap e aceite](docs/TASKS.md) · [Decisões](docs/DECISIONS.md)
