# Perfis de combate · B02-B

Os valores abaixo estão ativos na [sessão principal](../scenes/session.tscn). Pressione **F5**, compre um Common e abra a reserva na preparação. Os 14 PNGs existentes foram associados pelo ID da classe.

## Atributos efetivos

HP e ATK partem de **4/2**, **7/3** e **9/4** nos tiers 1, 2 e 3. Cada ponto de HP ou ATK adiciona uma unidade. Cada ponto de movimento, cadência ou alcance acrescenta 10% ao respectivo valor-base. O intervalo de ataque é o intervalo-base dividido pelo fator de cadência.

Os perfis-base reproduzem Knight para corpo a corpo, Archer para flecha e Mage para projétil mágico. Os números arredondados na tabela são de apresentação.

| Classe | Tier | Bônus | HP | ATK | Perfil | Movimento (px/s) | Intervalo (s) | Alcance (px) |
| --- | ---: | --- | ---: | ---: | --- | ---: | ---: | ---: |
| Knight | 1 | HP | 5 | 2 | Corpo a corpo | 75 | 1,50 | 40 |
| Archer | 1 | Movimento | 4 | 2 | Flecha | 77 | 1,50 | 160 |
| Mage | 1 | ATK | 4 | 3 | Mágico | 60 | 2,00 | 140 |
| Assassin | 1 | Cadência | 4 | 2 | Corpo a corpo | 75 | 1,36 | 40 |
| Guardian | 2 | HP | 8 | 3 | Corpo a corpo | 75 | 1,50 | 40 |
| Barbarian | 2 | ATK | 7 | 4 | Corpo a corpo | 75 | 1,50 | 40 |
| Cleric | 2 | Alcance | 7 | 3 | Mágico | 60 | 2,00 | 154 |
| Firemage | 2 | ATK e alcance | 7 | 4 | Mágico | 60 | 2,00 | 154 |
| Bard | 2 | Alcance | 7 | 3 | Mágico | 60 | 2,00 | 154 |
| Paladin | 3 | HP | 10 | 4 | Corpo a corpo | 75 | 1,50 | 40 |
| Lancer | 3 | ATK e movimento | 9 | 5 | Corpo a corpo | 82,5 | 1,50 | 40 |
| Druid | 3 | HP e cadência | 10 | 4 | Mágico | 60 | 1,82 | 140 |
| Necromancer | 3 | ATK e alcance | 9 | 5 | Mágico | 60 | 2,00 | 154 |
| Alchemist | 3 | Movimento | 9 | 4 | Mágico | 66 | 2,00 | 140 |

Flechas percorrem 320 px/s e projéteis mágicos 240 px/s. **Firemage tem 1 ATK a mais que Cleric e Bard e os mesmos demais atributos**. O usuário aprovou essa sobreposição para o protótipo. Lancer tem mais dano e velocidade que Paladin, que tem mais HP. Druid, Necromancer e Alchemist oferecem combinações diferentes de cadência, dano, alcance, vida e movimento.

## Pacotes e pesos provisórios

| Tipo | Preço | Ofertas iniciais | Tier 1 | Tier 2 | Tier 3 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Common | 3 | 2 | 85% | 15% | 0% |
| Rare | 5 | 0 | 30% | 60% | 10% |
| Epic | 7 | 0 | 10% | 40% | 50% |

Cada reserva sorteia primeiro o tier, depois uma classe elegível e finalmente uma das raridades autorizadas para aquela classe e pacote. As duas seleções dentro do tier são uniformes no playtest da A01. O HP/ATK soma +0/+1/+2 ao valor da classe para Common/Rare/Epic. Rare e Epic são tipos de pacote desbloqueáveis na [Mastery Tree](MASTERY.md). A matriz e os pesos-base oficiais constam na [especificação dos ajustes](https://codex-game-studio.vercel.app/ashen-souls/prototype-v0.2.md), com pesos e modificadores aprovados para playtest conforme [Decisões](DECISIONS.md).
