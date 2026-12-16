# Hero Lab 1.0

Abra o projeto no Godot 4.7.2 e pressione **F5**. Na loja, clique em **Hero Lab**. O acesso também fica disponível na build Windows x64 de desenvolvimento. A build de produção mantém a entrada desabilitada.

## Áreas elípticas

Abra `res://data/ground_area_settings.tres` no painel **FileSystem** e edite **Ground Area Y Ratio** no Inspector. O valor padrão 0,5 mantém o raio no eixo X e usa metade no eixo Y. Rode a cena pelo F5 para testar o valor salvo.

Pressione **F6** no Lab para sobrepor os limites reais dos efeitos, os alcances e as trajetórias existentes. Em **Unidades**, use **Forçar básico**, **Forçar skill** ou **Demonstrar habilidade**. Posicione alvos estacionários dentro e fora das extremidades horizontais e verticais. Na aba **Roguelike Cards**, compare os impactos e pulsos com as áreas desenhadas. Avance **1 frame** se o Lab estiver em pausa. O contorno de depuração continua disponível com **Efeitos visuais das cartas** desligado. Em **Arena**, habilite o ataque da torre para conferir seu alcance.

## Cartas roguelike

Na aba **Cartas**, escolha qualquer carta para visualizar sua frente, simular uma oferta individual ou abrir uma oferta com a carta selecionada e as duas seguintes. As animações e o consumo são os mesmos da partida. Na aba **Roguelike Cards**, selecione e repita qualquer uma das 13 ativas e confira seus valores efetivos. Para testar a unidade compartilhada, ative **Exército de Esqueletos** e depois use **Unidades → Necromancer → Demonstrar habilidade** para repetir **Raise the Dead**. [Controles, parâmetros e detalhes](ROGUELIKE_CARDS_UI.md)

## Batalha com cartas

Em **Arena**, configure **Inimigos simultâneos** e **Heróis aleatórios iniciais**. O sorteio usa a seed da arena e pode repetir classes. **Respawn automático de inimigos** repõe baixas até a população configurada. **Torre invulnerável** protege a torre enquanto a opção estiver marcada. Clique em **Iniciar batalha com cartas**. As cinzas das baixas alimentam a Soul Bar e abrem ofertas reais de três cartas. Durante o confronto, abra **Roguelike Cards** para ativar uma das 12 cartas ativas diretamente ou **Cards / Cartas** para testar uma carta específica com a animação de escolha. As ativações de teste usam o próximo quadro ativo e dispensam cinzas. O confronto usa o perfil isolado do Hero Lab e continua até sair, reiniciar ou perder a torre.

## Usar o laboratório

- **Skill Test** · Na aba **Unidades**, selecione classe e raridade e clique em **Demonstrar habilidade**. Cada classe tem uma configuração de demonstração. Lancer recebe uma linha de inimigos, Barbarian recebe um círculo, Cleric começa ferido para demonstrar a própria cura e Necromancer recebe inimigos com geração contínua.
- **Combat Sandbox** · Selecione o modo na aba **Arena**. Adicione classes e duplicatas na aba **Unidades**. Para inimigos, selecione **Comuns**, **Chefe** ou **Alvo de treino** e ajuste quantidade e formação. Comuns e alvos de treino podem ficar estacionários. Alvos de treino usam o mesmo runtime leve, com HP configurável e ataque desativado.
- **Survival Test** · Monte a equipe com os heróis e raridades desejados e pressione **Iniciar Survival com a equipe**. A torre, as ondas leves e o boss usam a mesma configuração de **Batalhar**, com colisão mútua e E08.1 ligadas. Os cristais contam somente para os limiares e o resultado locais.

Clique no herói na arena ou selecione seu ID no painel esquerdo. O painel mostra atributos efetivos, habilidade, tipo, recarga, alvo, IA, status e métricas do selecionado. **Forçar skill** e **Forçar básico** usam a lógica da ação com a recarga ignorada. A demonstração preenche a barra do herói escolhido para mostrar a habilidade imediatamente. Heróis adicionados normalmente começam com carga zero. Para mover, pressione **Reposicionar** e clique em um destino livre. O destino e a recarga global passam pelo validador da arena. O painel também permite restaurar HP, ferir, alternar invulnerabilidade e remover o herói.

Em **Arena**, configure a seed antes de reiniciar, alterne IA dos dois times, ondas, ataque e invulnerabilidade da torre, e recargas. A opção de maestria lê uma cópia das melhorias do jogador e recalcula os atributos de teste. **Pausar** para o relógio de combate. **1 frame** executa um passo lógico de 1/60 s. As velocidades de 0,25×, 0,5×, 1×, 2× e 4× acumulam ou executam passos fixos no relógio local do laboratório. A interface permanece ativa durante a pausa. Após lançar uma ação, use **1 frame** para acompanhar a recuperação de movimento. O painel indica **Recuperando movimento** nos passos em que a IA aguarda a liberação.

Na aba **Debug**, alterne ataques básicos e habilidades de forma independente. Selecione o herói no painel esquerdo e use os botões para zerar ou completar sua carga. Escolha uma classe na aba **Unidades** para ajustar seu SKILL CDR na aba **Debug**. Os overlays alternam independentemente alcance e áreas do básico e da habilidade, detecção, colisões, trajetórias, alvos, barras de HP e de carga, recargas, números de dano e cura, status, VFX, sprites e entidades. **F3** alterna o contador de FPS da arena. Áreas de ataque aparecem durante a execução. A trajetória técnica do frasco mostra seu deslocamento no plano. O arco é desenhado à parte.

## Hit, Faint e proteção

**Reduzir HP** aplica dano pela regra normal, inclusive escudo, Hit e proteção. **Aplicar dano fatal**, em **Debug**, permite observar o quadro Faint e a dissolução. O painel do herói mostra a animação atual, a janela de Hit ou proteção e o tempo acumulado em Hit.

Marque **Proteção pós-hit · redução de 25%** em **Debug** para testar a redução enquanto a proteção estiver ativa. Para comparar, reinicie o mesmo cenário com a opção desmarcada. Em **Unidades**, selecione **Círculo**, escolha pelo menos seis inimigos, desmarque **Estacionários** e gere o grupo em torno de Guardian, Knight ou Paladin. Use os relatórios JSON para comparar `survival_seconds`, `total_dps` e `hit_seconds`. A opção fica restrita à sessão do Lab.

## Métricas e exportação

**Exportar relatório JSON** salva um arquivo `hero-lab-*.json` em `user://` e mostra o caminho na interface. O arquivo contém seed, duração, totais por unidade e classe e os últimos 180 eventos. Inclui dano e DPS básicos, de habilidade e totais, além de dano direto e periódico efetivo, dano recebido, DPS, baixas, ataques, ativações, hits, cura efetiva, dano absorvido, invocações e tempo de sobrevivência.

Dano efetivo mede a redução real de HP, com excesso descartado. Absorção é registrada em campo próprio. DPS de unidade usa seu tempo de vida observado. DPS por classe usa o tempo total simulado. Invocações têm ficha própria de unidade e entram no agregado da classe do Necromancer pelo dano, baixas e hits. A ficha do invocador registra o dano de sua invocação separadamente.

## Performance

### Minimal Enemy Benchmark

Em **Performance**, selecione **Minimal Enemy Benchmark**, escolha de **100** a **2.000** entidades e clique em **Iniciar teste**. Use **A** para sprites estáticos, **B** para movimento direto, **C** para movimento direto com caminhada Original e **D** para movimento com caminhada Original e física sem colisão mútua. Para trocar de modo ou quantidade, clique novamente em **Iniciar teste**. **Sair do benchmark** restaura a arena do Lab.

O painel mostra FPS, entidades, entidades em movimento, draw calls e chamadas físicas por segundo simulado. O cenário começa em 1× e roda ao vivo. A formação reproduz a seed e o circuito do benchmark Original. Com 2.000 entidades, a grade é mais densa para manter a mesma área de referência. O modo D usa a pegada da torre como obstáculo e ignora a colisão entre inimigos.

### Stress de dano em área

Em **Performance → Stress de dano em área**, escolha **100**, **200**, **500** ou **1.000** e clique em **Iniciar teste**. O **Minimal Enemy Benchmark → D** continua disponível com seu circuito de movimento.

Os inimigos avançam para a torre até entrarem a 32 px do contorno da base. Use **Adicionar alvo** e clique no terreno para colocar um marcador de herói. Clique em um marcador para selecioná-lo e em outro ponto livre para movê-lo. **Remover alvo selecionado** apaga o marcador atual. **Usar só a torre** limpa todos os marcadores.

Cada inimigo sem perseguição procura o aliado mais próximo a cada 0,20 s, em grupos distribuídos pelos ticks de física. Os 120 px de detecção também limitam a retenção do alvo. Os marcadores têm raio de 12 px, e a parada respeita seu contorno. Quando a torre bloqueia o caminho, os inimigos contornam sua base. A sobreposição depende da opção de colisão mútua.

O ataque aplica 1 de dano no primeiro quadro e mostra a pose por 0,15 s. O próximo golpe fica disponível 1,0 s após o anterior, inclusive após uma troca de alvo. **HP inicial dos alvos** vale para novos marcadores e para a torre ao reiniciar. Desmarque **Alvos invulneráveis** para acompanhar a perda de HP do marcador selecionado ou da torre. Com invulnerabilidade ativa, os contatos entram na taxa de hits e o HP fica intacto. Marcadores abatidos continuam selecionáveis. Se a torre cair, os inimigos ainda podem detectar marcadores vivos.

Use **Atingir referência** ou **Atingir todos** para conferir HP e Hit. Para dano em área, ajuste **Dano do hit**, **Raio da área** e **Intervalo dos hits**. Clique em **Posicionar área** e depois no terreno. Use **Aplicar dano em área** para um pulso ou ligue **Dano automático em área** para repetir a cada 1 s por padrão. Dano 2 é letal contra um inimigo com HP cheio.

**Respawn automático** repõe a população nas posições de spawn no próximo passo de simulação. **Ashen Fade** e **Drop de cristais** afetam as próximas mortes, e os efeitos já ativos terminam normalmente. Os inimigos do cenário nascem no nível 1. Os cristais iniciam a coleta após 1 s e vão até a porta da torre, sem crédito permanente. **Pausar** congela os relógios, **1 frame** avança 1/60 s, e **Reiniciar cenário** limpa a área e os efeitos.

O painel mostra FPS, inimigos vivos, hits/s, mortes/s, cadáveres em fade e cristais ativos. A taxa de hits soma os golpes recebidos pelos comuns e os contatos dos ataques contra a torre ou os marcadores.

Use **Colisão entre inimigos comuns** para alternar entre **A**, desligada, e **B**, colisão física. A opção aparece antes de iniciar e também pode ser alterada durante o teste.

### Combate com inimigos comuns

Em **Performance → Combate com inimigos comuns**, escolha **100**, **200**, **500** ou **1.000** e clique em **Iniciar teste**. Use **Respawn dos inimigos** para repor a população. O painel mostra FPS, inimigos vivos, total de hits e mortes, e cristais ativos.

Em **Unidades**, escolha classe, raridade e quantidade e use **Adicionar heróis**. Em **Arena**, ajuste **Ataque da torre** e **Torre invulnerável**. Selecione um herói para reposicioná-lo pelo painel, com os limites e o cooldown usuais. Em **Debug**, ligue ou desligue básicos e habilidades, ou force o básico do herói selecionado. O painel do herói também permite forçar a habilidade. **Pausar** e **1 frame** controlam o relógio. **Reiniciar arena** mantém os heróis vivos da equipe, repõe os inimigos e limpa projéteis, cadáveres e cristais.

Arcane Bolt tem base de 170% do ATK e Shield Bash de 120% em cone. Adicione Alchemists e Druids em **Unidades**, ligue o respawn em **Performance** e use **Pausar**, **1 frame** ou a velocidade de 0,25× para observar alvos entrando e saindo das áreas. O contador **Áreas ativas** acompanha a expiração e volta a zero ao reiniciar.

Corrosive Flask causa 75% do ATK no impacto e cinco pulsos de 35% em raio de 70 px. Nature’s Grasp causa 50% no impacto e dois pulsos de 50% em raio de 80 px. Os pulsos ocorrem a cada 1 s e atingem até oito inimigos vivos por área. Áreas sobrepostas aplicam hits independentes.

Para testar as maestrias da E10, escolha a classe em **Unidades**, configure as melhorias em **Maestrias** e clique em **Aplicar e demonstrar**. O Lab reinicia o cenário, seleciona o herói e prepara sua habilidade. Compare combinações de melhorias usando a seleção de teste ou use as aquisições do perfil. A configuração do Lab é temporária.

Alterne **Colisão entre inimigos comuns** em **Performance**. Para comparar a formação inicial, use a mesma seed e quantidade e reinicie em cada modo. Nos dois modos, torre e heróis continuam bloqueando movimento. Em B, spawn e respawn pulam pontos ocupados e tentam os próximos. Ao ativar B durante o combate, corpos já sobrepostos podem continuar assim enquanto estiverem parados.

Para comparar o congestionamento no stress e no combate, mantenha **Colisão entre inimigos comuns** ligada e alterne **Congestion-Aware Movement (E08.1)**. O painel mostra bloqueados e tentativas por segundo de simulação. Cada tentativa conta um pedido de movimento, incluindo seu eventual deslizamento. A espera começa após três tentativas seguidas contra comuns com menos de 15% de deslocamento e varia de cerca de 167 a 233 ms. Mudar de alvo ou virar mais de 30° permite tentar de novo imediatamente. Uma vaga aberta pela morte do bloqueador é aproveitada na próxima tentativa programada.

## Isolamento

A loja permanece em memória enquanto a arena temporária está aberta. Survival usa a progressão de ondas da arena, com resultado local. Reset e saída descartam o estado de combate, inclusive projéteis, métricas, efeitos e status. O laboratório grava apenas os relatórios exportados. Use **Sair** para voltar à mesma loja e às mesmas reservas.

Amostras com parâmetros, comandos, resultados gráficos e desempenho estão no [relatório da atualização](hero-combat-qa/RESULTADOS.md).

## Hero Masteries 2.0

Na aba **Maestrias**, selecione melhorias individuais da classe escolhida em **Unidades**, ou ative as quatro. **Aplicar e demonstrar** recria a arena com os parâmetros selecionados. O painel mostra a origem e o valor efetivo. A caixa de maestria em **Arena** alterna o perfil de teste com a cópia do save. [Exemplo do Cleric](hero-masteries-qa/maestrias-cleric.png)
