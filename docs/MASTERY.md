# Mastery Tree 1.0

No **F5**, abra **Mastery Tree**. Arraste o fundo para percorrer o mapa e gire a rodinha para aproximar ou afastar a área sob o cursor. Passe o mouse sobre um ícone para ler o título e o efeito. O tooltip mostra o custo em vermelho quando faltam cristais e oculta o preço após a compra. Pressione e solte no mesmo nó para comprar. Arrastar 5 px cancela a compra. Os saldos e o botão **Voltar à loja** ficam à vista acima do mapa.

Um perfil novo vê apenas **Reservas I** e duas ofertas Common. A primeira compra revela Reservas II, Oferta I, Dano da torre e Dano dos heróis, inclusive com saldo zero. Nós adquiridos permanecem verdes e coloridos. Os demais ficam cinza até o hover. Cada ícone ocupa um lugar fixo no mapa. A rodinha varia o zoom de 40% a 200% e o tooltip mantém o tamanho de leitura. O arraste e o zoom mantêm ao menos uma melhoria revelada inteira dentro do painel. As conexões acompanham os nós e são recortadas no contorno do painel.

| Ramo | Custos provisórios em cristais | Efeito |
| --- | --- | --- |
| Reservas I–VII | 5 / 7 / 15 / 20 / 25 / 30 / 40 | +2/+2/+2/+2/+2/+2/+3 de capacidade, até 20. Preenche só os espaços novos |
| Oferta I–VIII | 5 / 8 / 12 / 18 / 22 / 26 / 32 / 38 | Rare, Common, Rare, Epic, Rare, Common, Rare, Epic. Cada nível acrescenta um slot. Na progressão de um perfil novo, Reservas I precede toda a cadeia. Estoque final 4/4/2 |
| Torre | 7 ATK / 15 cadência / 5 HP | +1 ATK, +10% cadência e +5 HP |
| Heróis | 10 alcance / 7 ATK / 10 movimento / 10 projéteis / 5 HP | +1 ponto por melhoria. ATK e HP diretos. Demais +10% da base. Velocidade de projétil só afeta projéteis |
| Reposicionamento I–IV | 5 / 10 / 15 / 20 | −0,3 s por melhoria, de 5,0 para 3,8 s |
| Sorte I–II por pacote | 10 / 20 | +5 e +10 p.p. cumulativos, transferidos do tier inferior para o maior tier elegível. Rare e Epic exigem seu desbloqueio |

Melhorias de combate entram na próxima run. A identidade de pacotes sorteados antes de uma melhoria continua na reserva. Raridades Common/Rare/Epic acrescentam +0/+1/+2 de HP e de ATK à base da classe. O saldo de maestria recebe os cristais da run sem o antigo bônus de Maestria I.

Comprar Oferta I acrescenta o primeiro Rare à loja. Comprar Oferta IV acrescenta o primeiro Epic. Common I e Rare I de sorte partem da Oferta I. Epic I de sorte parte da Oferta IV. Cada segundo nível soma mais 10 p.p. aos 5 do primeiro. A composição final de pacotes é distinta da raridade individual sorteada para o herói.

## Save local

O perfil começa limpo e grava em `user://ashen-souls-progress-v2.json`. O save v1 ativo e seu backup automático foram removidos conforme autorização. Arquivos de reinícios anteriores foram preservados. O novo save grava melhorias, saldos, reservas e raridade, com o mesmo mecanismo de backup e restauração.

Ao fechar durante o combate, o próximo início reapresenta a reserva paga. Após o resultado, reabrir recupera a recompensa e o estoque renovado. **Recomeçar jogo** na loja reinicia o perfil mediante confirmação e arquiva o save anterior.

[Catálogo de nós](../data/mastery/tree.tres) · [Teste de progressão e save](../tests/mastery.gd)

Os saves A03 sem o marcador `shop_layout` usam a ordem anterior de slots. A leitura converte os índices das reservas mantendo a ordem de compra, os pacotes e o débito. O próximo salvamento registra `shop_layout = 1`. Os IDs já adquiridos continuam válidos mesmo se a nova árvore introduziu um ancestral. A conversão preserva o saldo e não concede os ancestrais. Uma falha de gravação cancela a compra da melhoria e repõe o estado anterior. Um perfil protegido por recuperação de backup conserva o aviso e bloqueia novas compras permanentes até a recuperação do arquivo.

## Evidências da revisão

- [Catálogo completo com posições e requisitos](../data/mastery/tree.tres)
- [Recortes do atlas por melhoria](mastery-qa/icon_manifest.csv) e [folha de conferência](mastery-qa/selected_icons.png)
- [Comparação das 40 runs](mastery-qa/RUNS.md)
