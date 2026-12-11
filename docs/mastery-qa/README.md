# Recortes do atlas de Mastery

Fonte: `assets/runtime/ui/mastery-icons/icons.png`, RGBA 512 × 512 px. O atlas original permanece intacto. As regiões abaixo alimentam recursos `AtlasTexture` individuais em `data/mastery/icons/`, referenciados pelo ID lógico no catálogo.

O mosaico `selected_icons.png` mostra os 33 recortes em escala nearest, com seus IDs. `atlas_grid.png` é a inspeção ampliada do atlas com guias de 32 px usada para localizar as regiões. As coordenadas finais, nomes semânticos e IDs estão em `icon_manifest.csv`.

Convenções visuais aplicadas:

- `capacity_1` a `capacity_7` compartilham a pilha de moedas, pois representam níveis do mesmo atributo.
- Os nós `offer_*` usam distintivos de pacote Common, Rare ou Epic conforme o tipo do slot definido no catálogo atual.
- Torre e heróis usam símbolos de dano, cadência, vida, alcance, movimento e projétil.
- `drag_1` a `drag_4` compartilham o cronômetro da recarga de reposicionamento.
- Os nós de tier usam estrelas coloridas por pacote, sem palavras incorporadas no ícone.

Todos os recortes preservam alfa e vêm diretamente do atlas. Os elementos não usam imagens grayscale pré-geradas. O shader da interface dessatura apenas o ícone.
