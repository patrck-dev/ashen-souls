# Hero Lab 1.0

Abra o projeto no Godot 4.7.2 e pressione **F5**. Na loja, clique em **Hero Lab**. O acesso também fica disponível na build Windows x64 de desenvolvimento. A build de produção mantém a entrada desabilitada.

## Usar o laboratório

- **Skill Test** · Na aba **Unidades**, selecione classe e raridade e clique em **Demonstrar habilidade**. Cada classe tem uma configuração de demonstração. Lancer recebe uma linha de inimigos, Barbarian recebe um círculo, Cleric começa ferido para demonstrar a própria cura e Necromancer recebe inimigos com geração contínua.
- **Combat Sandbox** · Selecione o modo na aba **Arena**. Adicione classes e duplicatas na aba **Unidades**. Para inimigos, selecione Goblin, Skeleton, Zombie, Boss ou Dummy e ajuste quantidade, formação, movimento e invulnerabilidade. O Dummy usa HP e regeneração configuráveis e pode se mover.
- **Survival Test** · Monte a equipe com os heróis e raridades desejados e pressione **Iniciar Survival com a equipe**. A torre e as ondas usam as regras reais do protótipo. O número de cristais da tentativa vale somente para os limiares internos das ondas.

Clique no herói na arena ou selecione seu ID no painel esquerdo. O painel mostra atributos efetivos, habilidade, tipo, recarga, alvo, IA, status e métricas do selecionado. **Forçar skill** e **Forçar básico** usam a lógica da ação com a recarga ignorada. A demonstração preenche a barra do herói escolhido para mostrar a habilidade imediatamente. Heróis adicionados normalmente começam com carga zero. Para mover, pressione **Reposicionar** e clique em um destino livre. O destino e a recarga global passam pelo validador da arena. O painel também permite restaurar HP, ferir, alternar invulnerabilidade e remover o herói.

Em **Arena**, configure a seed antes de reiniciar, alterne IA dos dois times, ondas, ataque e invulnerabilidade da torre, e recargas. A opção de maestria lê uma cópia das melhorias do jogador e recalcula os atributos de teste. **Pausar** para o relógio de combate. **1 frame** executa um passo lógico de 1/60 s. As velocidades de 0,25×, 0,5×, 1×, 2× e 4× acumulam ou executam passos fixos no relógio local do laboratório. A interface permanece ativa durante a pausa. Após lançar uma ação, use **1 frame** para acompanhar a recuperação de movimento. O painel indica **Recuperando movimento** nos passos em que a IA aguarda a liberação.

Na aba **Debug**, alterne ataques básicos e habilidades de forma independente. Selecione o herói no painel esquerdo e use os botões para zerar ou completar sua carga. Escolha uma classe na aba **Unidades** para ajustar seu SKILL CDR na aba **Debug**. Os overlays alternam independentemente alcance e áreas do básico e da habilidade, detecção, colisões, trajetórias, alvos, barras de HP e de carga, recargas, números de dano e cura, status, VFX, sprites e FPS/entidades. Áreas de ataque aparecem durante a execução. A trajetória técnica do frasco mostra seu deslocamento no plano. O arco é desenhado à parte.

## Hit, Faint e proteção

**Reduzir HP** aplica dano pela regra normal, inclusive escudo, Hit e proteção. **Aplicar dano fatal**, em **Debug**, permite observar o quadro Faint e a dissolução. O painel do herói mostra a animação atual, a janela de Hit ou proteção e o tempo acumulado em Hit.

Marque **Proteção pós-hit · redução de 25%** em **Debug** para testar a redução enquanto a proteção estiver ativa. Para comparar, reinicie o mesmo cenário com a opção desmarcada. Em **Unidades**, selecione **Círculo**, escolha pelo menos seis inimigos, desmarque **Estacionários** e gere o grupo em torno de Guardian, Knight ou Paladin. Use os relatórios JSON para comparar `survival_seconds`, `total_dps` e `hit_seconds`. A opção fica restrita à sessão do Lab.

## Métricas e exportação

**Exportar relatório JSON** salva um arquivo `hero-lab-*.json` em `user://` e mostra o caminho na interface. O arquivo contém seed, duração, totais por unidade e classe e os últimos 180 eventos. Inclui dano e DPS básicos, de habilidade e totais, além de dano direto e periódico efetivo, dano recebido, DPS, baixas, ataques, ativações, hits, cura efetiva, dano absorvido, controle, invocações e tempo de sobrevivência.

Dano efetivo mede a redução real de HP, com excesso descartado. Absorção é registrada em campo próprio. DPS de unidade usa seu tempo de vida observado. DPS por classe usa o tempo total simulado. Invocações têm ficha própria de unidade e entram no agregado da classe do Necromancer pelo dano, baixas e hits. A ficha do invocador registra o dano de sua invocação separadamente.

## Isolamento

A loja permanece em memória enquanto a arena temporária está aberta. Survival usa a progressão de ondas da arena, com resultado local. Reset e saída descartam o estado de combate, inclusive projéteis, métricas, efeitos e status. A única escrita iniciada pelo laboratório é a exportação solicitada de um relatório. Use **Sair** para voltar à mesma loja e às mesmas reservas.

Amostras com parâmetros, comandos, resultados gráficos e desempenho estão no [relatório da atualização](hero-combat-qa/RESULTADOS.md).

## Hero Masteries 2.0

Na aba **Maestrias**, selecione melhorias individuais da classe escolhida em **Unidades**, ou ative as quatro. **Aplicar e demonstrar** recria a arena com os parâmetros selecionados. O painel mostra a origem e o valor efetivo. A caixa de maestria em **Arena** alterna o perfil de teste com a cópia do save. [Exemplo do Cleric](hero-masteries-qa/maestrias-cleric.png)
