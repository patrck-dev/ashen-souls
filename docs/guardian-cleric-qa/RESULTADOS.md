# Guardian e Cleric

**10/12/2026 · Godot 4.7.2 Compatibility**

Guardian é a classe Tier 2 existente com Heavy Swing e Shield Bash. O recurso, a pasta de runtime do sprite e o ID foram renomeados. A classe mantém a mesma posição no pool e as mesmas máscaras de raridade. Loja, cartas de preparação, Hero Lab, métricas e logs derivam o nome do novo ID. O sprite foi movido sem alterar o PNG. A Mastery Tree usa atributos globais e não continha referência específica à classe.

Na leitura dos saves v2, o ID antigo é convertido antes de resolver a classe e validar a elegibilidade. A próxima gravação usa `guardian`. A regressão abre um save com duas reservas da classe no ID antigo, uma revelada e outra fechada. Confere slots, raridades, seed, moedas, melhorias e saldo de maestria. As duas reservas legítimas permanecem distintas.

A auditoria rastreou os Knights ao preset anterior de demonstração do Cleric. Ele adicionava dois aliados ao montar a arena de debug. O preset agora deixa o Cleric ferido para demonstrar a própria cura. Na run normal, Divine Blessing aplica cura e buff somente às unidades vivas já presentes na área. Holy Bolt mantém sua ação independente. Raise the Dead continua criando esqueletos pelo Necromancer.

## Evidências e testes

- As 16 etapas de `tools/validate.py --test-input` passaram, incluindo as 42 variantes, a migração de save, os pools e o ciclo completo de loja e combate.
- O Hero Lab exercitou Guardian em Common, Rare e Epic nas mesmas matrizes de atributos, básicos, especiais e limites. [Guardian no Lab](guardian.png)
- O Cleric ativou Divine Blessing três vezes sozinho, com HP cheio e sem criar unidades. O caso coletivo testa aliados feridos e buffs de Clerics duplicados. A matriz preserva Holy Bolt e os casos de invocação do Necromancer. [Cleric no Lab](cleric.png)
- Uma run normal com Cleric revelado de um pacote Rare disparou três bênçãos sem registrar novas unidades. [Divine Blessing em uma run](cleric-run.png)
- O ciclo gráfico de loja, pacotes e resultado manteve as três trajetórias de referência. A seed 704 terminou em derrota com 32 cristais. As seeds 21 e 88 venceram com 58 e 55 cristais. [Guardian Rare na preparação](guardian-preparacao.png) · [Guardian em combate](guardian-run.png)

As referências textuais ao ID anterior ficam no leitor de saves, no teste de migração e no registro da decisão. Capturas históricas de outras entregas preservam o texto renderizado na época.

A versão jogável está na cena principal do projeto via **F5**. Para conferir o Cleric em grupo, adicione aliados no Hero Lab, fira-os e teste Divine Blessing. O próximo playtest de balanceamento segue registrado no [roadmap](../TASKS.md).
