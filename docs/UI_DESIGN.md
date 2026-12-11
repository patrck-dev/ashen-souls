# Design System · Arsenal de Ferro

Na sessão principal, loja, árvore, preparação e resultados compartilham o tema. A preparação mostra o HP efetivo da próxima run. O HUD identifica cristais brutos e tier em combate, e a tela de resultados distingue recompensa e saldo de maestria. F11 alterna tela cheia na janela independente.

**Direção aprovada em 09/12/2026 · Arsenal de Ferro.** A [loja de entrada](../scenes/ui/iron_shop.tscn) usa o [Theme Ferro](../data/ui/b01_iron.tres) e a cena de oferta da prévia. Mostra moedas/capacidade, maestria e quantidade reservada em componentes distintos. A lista diferencia oferta disponível, comprada, bloqueada e saldo insuficiente. Após comprar, o foco passa para **Preparar run**. O cursor do sistema volta ao entrar na preparação. O [menu do B01-E](../scenes/ui/iron_menu.tscn) documenta a primeira aplicação.

As duas alternativas compartilham o mesmo conteúdo de loja e preparação, usando o viewport de 1280 × 720. O layout externo tem margens de 34 px nas laterais e 23 px no topo e na base. O conjunto ocupa aproximadamente 89% do viewport por área. A prévia usa anchors e Containers, e os componentes mantêm tamanhos mínimos em pixels lógicos.

| Direção | Composição | Paleta da superfície | Leitura |
| --- | --- | --- | --- |
| **A · Vitrine de Bronze** | Quatro ofertas lado a lado, baús de 96 × 96 px, preparação horizontal embaixo | Abismo `#171112`, painel `#261c1b`, ouro `#e7c183` | Mostra as raridades como uma vitrine e dá maior presença aos sprites dos pacotes |
| **B · Arsenal de Ferro** | Quatro ofertas em lista, ações alinhadas e preparação fixa na coluna lateral | Abismo `#13141d`, painel `#20212b`, ouro pálido `#ded1ad` | Alinha custos e bloqueios para comparar ofertas e mantém a próxima run ao lado |

## Componentes

- Os [temas Bronze e Ferro](../data/ui/) usam Cinzel para títulos e ações e Alegreya para leitura. Título principal em 37 px, título de oferta em 23 px, texto de apoio em 16–19 px, botões de 40 px de altura no mínimo. Rótulos informam disponibilidade e raridade.
- `FramedPanel` e `SlotPanel` usam StyleBoxTexture em 9-slice. As texturas têm 48 × 48 px e margens de corte de 16 px. `InsetPanel` usa borda reta de 1 px para os fundos recuados.
- Os botões compartilham os estados normal, hover, pressionado, desabilitado e foco. O hover clareia a face, o clique usa o relevo rebaixado do kit e o foco tem contorno de 2 px. A fonte muda de cor para acompanhar o contraste de cada estado. O tooltip usa fundo opaco com contorno do tema.
- A [cena de oferta](../scenes/ui/b01_offer.tscn) recebe textura, nome, custo, estado e orientação. Ela emite seleção por slot. Os dois temas também reutilizam indicadores de recurso com ícone, valor e tooltip.
- Cursores Kenney com 16 × 16 px e transparência binária. Seta em áreas passivas e ações desabilitadas, mão apontando em ações ativas. Hotspots da prévia de (1, 1) e (5, 1). A mão fechada está disponível com hotspot (8, 8) para integração futura de arraste.
- Moedas, maestria, ofertas e slots são exemplos estáticos. O clique em Common atualiza a indicação da oferta. **Ver formação** alterna o painel e o primeiro slot entre vazio e Knight ilustrativo.

## Escala e teste

Abra [a cena isolada](../scenes/ui/b01_preview.tscn) com **F6**. Troque com **1/2** ou o botão do cabeçalho. Use **Tab** e **Enter**, passe sobre os indicadores e segure o clique em uma oferta Common antes de soltar. Em janela independente, **F11** alterna tela cheia. Loja e maestria ocupam o canvas adaptativo com anchors e containers. Preparação e resultados centralizam a composição de referência sobre um cenário que preenche todo o cliente. O HUD permanece ancorado aos cantos. [Viewport adaptativo](ADAPTIVE_VIEWPORT.md)

A automação isolada está em [`tests/b01_preview.gd`](../tests/b01_preview.gd). Execute o Godot informado em `config/tools.local.json` do Studio com `--headless --path . --script res://tests/b01_preview.gd`. A execução com renderizador e `-- --capture-dir <diretório>` grava as duas capturas do viewport.
