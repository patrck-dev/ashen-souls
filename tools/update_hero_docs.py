"""Atualiza as referências de combate a partir dos Resources do jogo.

Sem argumentos, grava apenas a referência local. Com --studio, atualiza
também as páginas no checkout informado. Não publica nem executa operações Git.
"""
import argparse
import html
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ORDER = "knight archer mage assassin guardian barbarian cleric firemage bard paladin lancer druid necromancer alchemist".split()
NAMES = {"necromancer": "Necromancer"}
NOTES = {
    "knight": ("O básico toca os frames 3 e 4 a 10 FPS. O golpe sai no frame 4.", "Sonic Boom atinge um cone frontal de 110° e 52 u de alcance base. A onda visual usa escala 1,15."),
    "archer": ("A flecha individual segue o alvo, com o sprite 3 u acima da trajetória.", "Arrow Rain aplica quatro pulsos de 50% do ATK a cada 0,5 s. O retângulo de 140 × 52 u segue os eixos do mundo e fica centrado 8 u abaixo do alvo. A animação dura cerca de 2,42 s. F6 exibe o contorno."),
    "mage": ("Magic Orb tem deslocamento visual de −4 u em Y; a trajetória lógica permanece igual.", "Arcane Bolt explode no centro do alvo."),
    "assassin": ("Dagger Strike acerta nos frames 2 e 4 a 16 FPS, com 50% do ATK por golpe.", "Shadow Combo oculta o Assassin durante a execução e mantém a orientação padrão do efeito. Aplica três pulsos de cerca de 66,7% do ATK a cada 0,3 s."),
    "guardian": ("Heavy Swing usa 12 FPS.", "Shield Bash reduz em 50% o dano recebido pelo próprio Guardian por 5 s. O escudo visual usa escala 1,4."),
    "barbarian": ("Axe Sweep usa 16 FPS.", "Whirlwind usa raio base de 90 u, sem limite de alvos, com seis aplicações em 3 s. O contorno sobe 18 u."),
    "cleric": ("Holy Bolt usa área de impacto deslocada −22 u em Y.", "Divine Blessing cura 15% do HP máximo e concede +15% de ATK por 3 s aos aliados na área, incluindo o Cleric."),
    "firemage": ("Ember Shot causa 85% de ATK no alvo principal e 35% em até dois secundários na explosão.", "Fire Nova surge nos pés do alvo. Aplica 40% do ATK no impacto e em dois pulsos a cada 0,5 s."),
    "bard": ("Sound Wave usa cone de 70° e alcance de 70 u antes dos modificadores.", "War Anthem concede +25% de velocidade de ataque por 5 s aos aliados na área, incluindo o Bard."),
    "paladin": ("Holy Cleave usa o frame 2 a 16 FPS.", "Area Shield concede escudo de 20% do HP máximo por 4 s aos aliados na área, incluindo o Paladin."),
    "lancer": ("Spear Thrust usa faixa de 64 × 55 u, elevada 29 u; o segundo alvo recebe 60% do dano.", "Fury Attack usa faixa de 100 × 55 u, elevada 28 u. Seis aplicações a cada 0,2 s; execução de 1,1 s, VFX a 34 FPS e animação do herói a 11 FPS."),
    "druid": ("Thorn Burst aplica dano em área no alvo.", "Nature’s Grasp cria quatro círculos menores de raio base 25,6 u em sequência a cada 0,5 s. Cada foco aplica impacto e dois pulsos a cada 0,25 s. Não há círculo verde permanente."),
    "necromancer": ("Shadow Bolt usa área de impacto elevada 24 u.", "Raise the Dead invoca um esqueleto por uso, até dois ativos. Cada um dura 12 s e herda 40% do HP máximo e 50% do ATK do invocador."),
    "alchemist": ("Volatile Flask arremessa um frasco em arco e aplica dano em área.", "Poison Flask pousa 26 u abaixo da mira. A nuvem e a área acompanham o impacto, com raio base de 50 u e centro de dano 30 u acima do ponto de aterrissagem. São cinco pulsos de 35% do ATK a cada 1 s após o impacto. A torre encobre a parte sobreposta da nuvem quando o pivô inferior da nuvem fica atrás da base da torre."),
}
DEFAULT = dict(action="0", damage="1", initial_damage_scale="1", pulse_attack_scale="0", pulse_secondary_scale="1", cooldown="0", reach="0", radius="0", area_radius_bonus="0", width="0", area_width_bonus="0", angle="0", limit="1", duration="0", secondary="0", tick_interval="1", hits="1", execution_duration="0", animation_fps="0", area_world_offset="Vector2(0, 0)")
ACTIONS = ["Alvo único", "Projétil", "Golpe duplo", "Cone", "Círculo", "Cura", "Canção", "Julgamento", "Faixa", "Focos", "Invocação", "Frasco", "Área no alvo"]

def read_action(hero, kind):
    p = ROOT / "data/heroes/actions" / hero / (kind + ".tres")
    s = p.read_text(encoding="utf-8")
    values = DEFAULT | dict(re.findall(r"^([a-z_]+) = (.+)$", s.split("[resource]")[-1], re.M))
    values["title"] = values["title"].strip('"')
    values["sheets"] = re.findall(r'path="res://assets/runtime/vfx/([^"]+)"', s)
    return values

def number(v):
    return f"{float(v):.4g}".replace(".", ",")

def summary(v):
    a = int(v["action"])
    shape = ACTIONS[a]
    if a == 8:
        shape += f" {number(v['reach'])} × {number(float(v['width']) + float(v['area_width_bonus']))} u"
    elif a == 12 and "area_size" in v:
        shape = "Retângulo " + v["area_size"].replace("Vector2(", "").replace(")", "").replace(", ", " × ") + " u"
    elif a == 3:
        shape += f" {number(v['angle'])}°"
    elif float(v["radius"]) > 0:
        shape += f" · raio {number(float(v['radius']) + float(v['area_radius_bonus']))} u"
    limit = "todos" if v["limit"] == "0" else v["limit"]
    if a in (5, 6, 7, 10):
        return f"{shape} · limite {limit}"
    damage = float(v["damage"])
    if float(v["duration"]) > 0 and (float(v["secondary"]) > 0 or float(v["pulse_attack_scale"]) > 0):
        initial = damage * float(v["initial_damage_scale"])
        pulse = (damage * float(v["pulse_attack_scale"]) if float(v["pulse_attack_scale"]) > 0
                 else float(v["secondary"]) * float(v["pulse_secondary_scale"]))
        return f"{shape} · inicial {number(initial * 100)}% ATK · pulso {number(pulse * 100)}% ATK · limite {limit}"
    return f"{shape} · {number(damage * 100)}% ATK · limite {limit}"

def parameters(v):
    result = []
    if float(v["reach"]) > 0:
        result.append("Alcance configurado " + number(v["reach"]) + " u")
    if v["area_world_offset"] != "Vector2(0, 0)":
        result.append("Deslocamento da área " + v["area_world_offset"])
    if float(v["duration"]) > 0:
        result.append("Duração " + number(v["duration"]) + " s")
    if float(v["secondary"]) > 0 or float(v["pulse_attack_scale"]) > 0:
        pulse = (float(v["damage"]) * float(v["pulse_attack_scale"]) if float(v["pulse_attack_scale"]) > 0
                 else float(v["secondary"]) * float(v["pulse_secondary_scale"]))
        result.append("Valor secundário " + number(pulse * 100) + "% ATK")
    if float(v["execution_duration"]) > 0:
        result.append("Execução " + number(v["execution_duration"]) + " s")
    if float(v["animation_fps"]) > 0:
        result.append("Animação do herói " + number(v["animation_fps"]) + " FPS")
    if "hit_frames" in v:
        result.append("Frames de aplicação " + v["hit_frames"].replace("PackedInt32Array(", "").replace(")", ""))
    return " · ".join(result)

def write(p, content):
    p.write_text(content, encoding="utf-8", newline="\n")

def diagram(v):
    action = int(v["action"])
    if action == 3:
        half = float(v["angle"]) * 3.14159265 / 360
        import math
        x, y = 52 + 65 * math.cos(half), 52 - 65 * math.sin(half)
        x2, y2 = x, 104 - y
        shape = f'<path d="M52 52 L{x:.1f} {y:.1f} A65 65 0 0 1 {x2:.1f} {y2:.1f} Z"/>'
    elif action == 8:
        shape = '<rect x="52" y="31" width="103" height="42"/>'
    elif action == 12 and "area_size" in v:
        shape = '<rect x="91" y="30" width="92" height="44"/>'
    elif action == 9:
        shape = ''.join(f'<circle cx="{x}" cy="{y}" r="16"/>' for x, y in ((132,52),(105,39),(155,36),(137,77)))
    elif action in (1, 11):
        shape = '<path d="M52 52 Q96 9 142 52" fill="none" stroke-dasharray="4 3"/><circle cx="142" cy="52" r="20"/>'
    elif action in (0, 2):
        shape = '<circle cx="142" cy="52" r="13"/>'
    else:
        shape = '<circle cx="105" cy="52" r="32"/>'
    return f'<figure><svg viewBox="0 0 220 104" role="img" aria-label="Esquema da geometria"><rect width="220" height="104" fill="#18181e"/><g fill="#dfc38d" fill-opacity=".18" stroke="#dfc38d" stroke-width="1.5">{shape}</g><circle cx="42" cy="52" r="7" fill="#729cd0"/><circle cx="142" cy="52" r="4" fill="#c96d6d"/></svg><figcaption>Esquema conceitual, sem escala.</figcaption></figure>'

def page(kind):
    title = "Hero Basic Attacks" if kind == "basic" else "Hero Skills"
    other = "hero-skills.html" if kind == "basic" else "hero-basic-attacks.html"
    esc = html.escape
    cards = []
    for hero in ORDER:
        v = read_action(hero, kind)
        sheets = ", ".join(v["sheets"]) or "Animação do herói"
        extra = f"Recarga base {number(v['cooldown'])} s." if kind == "skill" else "Cadência conforme ATK SPD."
        cards.append(f'<article id="{hero}"><h2>{esc(hero.title())} · {esc(v["title"])}</h2>{diagram(v)}<p>{esc(summary(v))}</p><p>{esc(NOTES[hero][kind == "skill"])}</p><p>{extra}</p><details><summary>Parâmetros e VFX</summary><p>{esc(parameters(v))}</p><p>{esc(sheets)}</p></details></article>')
    links = " · ".join(f'<a href="#{h}">{h.title()}</a>' for h in ORDER)
    rules = ("O básico usa a cadência efetiva. O alvo precisa estar no alcance no início da ação; a aplicação segue os frames configurados." if kind == "basic" else
             "A carga começa em zero e avança na simulação. A skill pronta tem prioridade na próxima ação válida. Suporte pode ativar sem inimigos; invocação respeita o limite de esqueletos. A recarga começa na ativação.")
    return f'''<!doctype html>
<html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Ashen Souls — {title}</title>
<style>body{{background:#17171c;color:#e8e2d2;font:16px/1.6 system-ui;max-width:1100px;margin:auto;padding:24px}}a,h1,h2,summary{{color:#dfc38d}}article,aside{{background:#222229;border:1px solid #424149;border-radius:8px;padding:16px;margin:12px 0}}main{{display:grid;grid-template-columns:repeat(auto-fit,minmax(280px,1fr));gap:12px}}h2{{font-size:21px;margin:0}}p{{margin:8px 0}}nav{{line-height:2}}summary{{cursor:pointer}}figure{{margin:8px 0}}svg{{display:block;width:100%;max-height:140px}}figcaption{{font-size:12px;color:#b8b3aa}}input{{padding:8px;background:#222229;color:inherit;border:1px solid #424149}}[hidden]{{display:none!important}}</style></head>
<body><header><a href="index.html">Master GDD</a> · <a href="{other}">Catálogo complementar</a> · <a href="hero-animations.md">Animações</a> · <a href="vfx-2.0/README.md">VFX</a><h1>{title} · implementação</h1></header>
<aside><p>{rules}</p><p>Valores base sem maestria. Alcance de ativação, geometria de dano e posição do VFX são parâmetros independentes. Multiplicadores usam o ATK efetivo. O número de alvos é por aplicação, salvo efeitos com limite próprio.</p><p>Run e Hero Lab compartilham a simulação. Em depuração, F6 exibe a geometria real e trajetórias. No Hero Lab, use os controles de Depuração para isolar ações.</p></aside>
<nav>{links}</nav><label>Buscar classe ou ação <input id="search" type="search"></label><main>{''.join(cards)}</main>
<footer>Fonte técnica · <code>data/heroes/actions/&lt;classe&gt;/{'basic' if kind == 'basic' else 'skill'}.tres</code>. Valores efetivos podem mudar com maestrias e atributos.</footer>
<script>document.getElementById('search').addEventListener('input',e=>{{const q=e.target.value.toLowerCase();document.querySelectorAll('article').forEach(a=>a.hidden=!a.textContent.toLowerCase().includes(q))}});document.querySelectorAll('nav a').forEach(a=>a.addEventListener('click',()=>{{document.getElementById('search').value='';document.querySelectorAll('article').forEach(x=>x.hidden=false)}}));</script></body></html>
'''

def reference():
    lines = ["# Referência de ataques e skills", "", "Valores base dos Resources de combate. Consulte os arquivos para parâmetros completos e modificadores.", ""]
    for hero in ORDER:
        lines += [f"## {hero.title()}", ""]
        for kind in ("basic", "skill"):
            v = read_action(hero, kind)
            lines += [f"**{v['title']}** — {summary(v)}.", NOTES[hero][kind == "skill"]]
            details = parameters(v)
            if kind == "skill":
                details = " · ".join(filter(None, (f"Recarga base {number(v['cooldown'])} s", details)))
            if details:
                lines.append(details + ".")
            lines.append("")
    lines += ["F6 mostra a geometria real em depuração. Consulte [configuração e VFX](HERO_ACTION_RESOURCES.md).", ""]
    return "\n".join(lines)

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--studio", type=Path)
    args = parser.parse_args()
    write(ROOT / "docs/HERO_COMBAT_REFERENCE.md", reference())
    if not args.studio:
        return
    base = args.studio / "ashen-souls"
    if not all((base / f).is_file() for f in ("hero-skills.html", "hero-basic-attacks.html", "hero-animations.md")):
        raise SystemExit("Checkout do Studio inválido")
    write(base / "hero-skills.html", page("skill"))
    write(base / "hero-basic-attacks.html", page("basic"))
    anim = base / "hero-animations.md"
    previous = anim.read_text(encoding="utf-8")
    marker = "## Implementação vigente — ações e VFX"
    previous = previous.split(marker)[0].rstrip()
    if "> **Referência vigente**" not in previous:
        previous = previous.replace("# Ashen Souls — Hero Animation System 1.1", "# Ashen Souls — Hero Animation System 1.1\n\n> **Referência vigente** — Os valores de aplicação e velocidades das ações estão nos Resources e na seção ao final. A especificação histórica abaixo registra a baseline.", 1)
    write(anim, previous + "\n\n" + marker + "\n\nKnight básico usa os frames 3 e 4 a 10 FPS, com aplicação no frame 4. Guardian básico usa 12 FPS. Assassin, Barbarian, Bard, Paladin e Lancer básicos usam 16 FPS. Barbarian especial usa 12 FPS em loop. Lancer especial usa 11 FPS no herói, mantém o último frame durante a execução de 1,1 s e exibe o VFX a 34 FPS. Os demais valores são resolvidos pelos perfis de animação e pelos Resources.\n\nA geometria é calculada em coordenadas de mundo. O VFX pode ter escala e pivô próprios. F6 mostra a geometria usada para dano. Consulte [básicos](hero-basic-attacks.html), [skills](hero-skills.html) e [VFX](vfx-2.0/README.md).\n")
    gallery = ["# VFX 2.0 — uso em Ashen Souls", "", "A pasta preserva a galeria original de sprites. A integração usa derivados em `assets/runtime/vfx/<classe>/` e configura recortes, FPS, origem, escala e eventos nos Resources de ação. A arte não define a área de dano.", "", "| Classe | Básico | Skill |", "| --- | --- | --- |"]
    for hero in ORDER:
        cells = [", ".join(read_action(hero, k)["sheets"]) or "Sem spritesheet próprio" for k in ("basic", "skill")]
        gallery.append(f"| {hero.title()} | {cells[0]} | {cells[1]} |")
    gallery += ["", "Os nomes acima são caminhos relativos ao diretório runtime de VFX. Alguns efeitos usam animação do herói ou apresentação procedural. A ordenação de chão usa o pivô inferior. A nuvem do Alchemist fica à frente dos inimigos e é recortada pela torre quando seu pivô está atrás da base dela.", "", "[Básicos](../hero-basic-attacks.html) · [Skills](../hero-skills.html) · [Animações](../hero-animations.md)", ""]
    write(base / "vfx-2.0/README.md", "\n".join(gallery))

if __name__ == "__main__":
    main()
