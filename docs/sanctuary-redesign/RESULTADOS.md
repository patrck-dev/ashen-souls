# Redesign estrutural do Sanctuary

14/12/2026 · Disponível pelo F5 do Godot · Aguardando aprovação visual.

## Hierarquia

```text
Sanctuary (Node, cena inicial)
└── CanvasLayer
    └── SanctuaryHome (Control)
        ├── Background (ColorRect)
        └── Margins (MarginContainer)
            └── Frame (PanelContainer)
                └── Page (VBoxContainer)
                    ├── Header (HBoxContainer)
                    │   ├── Identidade e placeholder
                    │   ├── Wallet (HBoxContainer com três PanelContainers)
                    │   └── Settings (Button)
                    ├── Navigation (HBoxContainer com botões)
                    ├── MainContent (HBoxContainer, 58 / 42)
                    │   ├── Preparation (PanelContainer → VBoxContainer)
                    │   │   ├── Título e Presentation (PanelContainer)
                    │   │   ├── Loadout (HBoxContainer)
                    │   │   │   ├── Contracts (PanelContainer → HFlowContainer)
                    │   │   │   └── Relics (PanelContainer → HFlowContainer)
                    │   │   └── Orientação e Battle (Button)
                    │   └── Shop (PanelContainer → VBoxContainer)
                    │       ├── Título e contador
                    │       ├── OfferScroll (ScrollContainer → VBoxContainer)
                    │       │   └── ContractOffer (Button, uma instância por oferta)
                    │       └── Acquire (Button), ajuda e aviso
                    └── Footer (HBoxContainer com atalhos)
```

A [cena do Sanctuary](../../scenes/ui/sanctuary_home.tscn) e a [cena da oferta](../../scenes/ui/sanctuary_contract_offer.tscn) são editáveis separadamente no Godot. O [tema local](../../data/ui/sanctuary_home_theme.tres) define superfícies, contornos, tipografia e estados. Arena e Battle abrem a mesma etapa de preparação com confirmação de início. A nova redação está no catálogo EN e as chaves existentes continuam respeitando o idioma de Settings.

A composição segue a referência anexada e as cópias locais da [especificação de UX](https://github.com/patrck-dev/codex-game-studio/blob/main/ashen-souls/sanctuary-ux-ui.md) e do [protótipo navegável](https://codex-game-studio.vercel.app/ashen-souls/ui-demo/). As capturas usam estoque ampliado de dez ofertas, uma reserva, duas relíquias equipadas e um slot livre, provenientes de um perfil descartável.

- [Captura 1280 × 720](sanctuary-1280x720.png)
- [Captura 1920 × 1080](sanctuary-1920x1080.png)

## Validação

- `GODOT_SANCTUARY_HOME_OK` em janela real. Verificou as duas resoluções de captura e redimensionamentos para 960 × 540, 1360 × 900 e 1600 × 720. Cobriu foco, navegação e retorno das seis telas auxiliares, estados das ofertas, lista completa, compra, persistência e preparação com confirmação.
- `GODOT_SMOKE_OK` na cena principal. `GODOT_ACTIVATION_OK` e `GODOT_ACTIVATION_REOPEN_OK` no ciclo de combate e reabertura. `GODOT_SANCTUARY_THEME_OK` e `GODOT_PLAYTEST_SETTINGS_OK` na navegação e preferências.
- `tools/validate.py --test-input` passou pela importação, cena principal, filtros e geometria da arena. A matriz legada `tests/adaptive_viewport.gd` parou em um rótulo da GameSession fora do viewport em 1280 × 720. A suíte geral encerrou nesse ponto.

Próxima tarefa após seu aceite visual. Aplicar assets gráficos ou estender o layout às demais telas somente conforme o próximo escopo autorizado.

## Correções do console

O estado compartilhado do indicador de FPS é inicializado quando a primeira instância entra na cena. F3 mantém a preferência ao trocar de arena. As correções de tipos e nomes preservam valores ausentes como nulos no relatório do Hero Lab. O retorno ao Sanctuary também limpa a referência ao botão de Settings da arena anterior, evitando erro ao iniciar duas batalhas em sequência.

A inicialização e a captura do Hero Lab passaram em uma cópia descartável com as quatro categorias de aviso reportadas tratadas como erro. O teste do F3 confirmou a preferência entre instâncias. A navegação e a preparação passaram em janela com depuração ativa. Também passaram os testes de chefes menores, eventos, relíquias, maestria e Soul Choices. A matriz legada de viewport continua com a pendência registrada acima.

### Inicialização pelo F5 com o debugger conectado

A cena inicial associa o controlador da sessão depois que a SceneTree nativa já existe. A configuração anterior carregava o script de loop antes de o Godot criar a árvore, permitindo que uma solicitação do debugger falhasse durante o carregamento e aparecesse com o inicializador de FPS na pilha. A execução pelo F5 em uma cópia descartável abriu o Sanctuary. Após F8, a saída mostrava zero erros e zero avisos e a aba Erros do Debugger estava vazia. A cena inicial também passou em headless com `GODOT_SMOKE_OK`.
