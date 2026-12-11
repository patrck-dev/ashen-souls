"""Importa o projeto e valida a inicialização da cena principal em headless."""

import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path


PROJECT = Path(__file__).resolve().parents[1]
ERROR_LINE = re.compile(r"^\s*(?:(?:SCRIPT|USER) )?ERROR:", re.IGNORECASE)


def configured_godot():
    relative = (PROJECT / ".studio-path").read_text(encoding="utf-8").strip()
    config = PROJECT / relative / "config" / "tools.local.json"
    return Path(json.loads(config.read_text(encoding="utf-8-sig"))["godot"])


def run_stage(label, command, cwd, env, timeout, marker=None):
    try:
        result = subprocess.run(
            command, cwd=cwd, env=env, capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=timeout,
        )
    except (OSError, subprocess.TimeoutExpired) as error:
        print(f"FAIL {label}: {error}", file=sys.stderr)
        return False

    output = f"{result.stdout}\n{result.stderr}"
    errors = [line.strip() for line in output.splitlines() if ERROR_LINE.match(line)]
    if result.returncode or errors or (marker and marker not in result.stdout.splitlines()):
        print(f"FAIL {label}: exit={result.returncode}, marcador={marker or 'n/a'}", file=sys.stderr)
        print(output.strip(), file=sys.stderr)
        return False
    print(f"PASS {label}")
    return True


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, help="caminho para o executável do Godot")
    parser.add_argument("--timeout", type=int, default=60, help="tempo máximo por etapa, em segundos")
    parser.add_argument("--test-input", action="store_true", help="testa as ações da cena demonstrativa")
    args = parser.parse_args()
    if args.timeout < 1:
        parser.error("O timeout deve ser de pelo menos um segundo.")
    try:
        godot = (args.godot or configured_godot()).resolve(strict=True)
        if not godot.is_file():
            raise ValueError("O caminho do Godot deve apontar para um arquivo.")
    except (OSError, KeyError, TypeError, ValueError) as error:
        parser.error(f"Godot indisponível. {error}")

    command = [str(godot), "--headless", "--no-header", "--path", str(PROJECT)]
    with tempfile.TemporaryDirectory(prefix="studio-godot-") as temp:
        appdata = Path(temp) / "appdata"
        appdata.mkdir()
        env = {
            **os.environ,
            "APPDATA": str(appdata),
            "LOCALAPPDATA": str(appdata),
            "XDG_CACHE_HOME": str(appdata),
            "XDG_CONFIG_HOME": str(appdata),
            "XDG_DATA_HOME": str(appdata),
        }
        if not run_stage("importação Godot", command + ["--editor", "--import"], temp, env, args.timeout):
            return 1
        cache = PROJECT / ".godot" / "global_script_class_cache.cfg"
        if not cache.is_file():
            print("FAIL importação Godot: cache de classes ausente.", file=sys.stderr)
            return 1
        if not run_stage(
            "cena principal", command + ["--quit-after", "120", "--", "--studio-validate"],
            temp, env, args.timeout, "GODOT_SMOKE_OK",
        ):
            return 1
        if not run_stage(
            "geometria da arena", command + ["--script", "res://tests/arena.gd"],
            temp, env, args.timeout, "GODOT_ARENA_OK",
        ):
            return 1
        if not run_stage(
            "matriz de viewport adaptativo",
            command + ["--fixed-fps", "60", "--script", "res://tests/adaptive_viewport.gd"],
            temp, env, args.timeout, "GODOT_ADAPTIVE_VIEWPORT_OK",
        ):
            return 1
        if not run_stage(
            "combate", command + ["--fixed-fps", "60", "--script", "res://tests/combat.gd"],
            temp, env, args.timeout, "GODOT_COMBAT_OK",
        ):
            return 1
        if not run_stage(
            "IA dos inimigos", command + ["--fixed-fps", "60", "--script", "res://tests/enemy_ai.gd"],
            temp, env, args.timeout, "GODOT_ENEMY_AI_OK",
        ):
            return 1
        if not run_stage(
            "heróis", command + ["--fixed-fps", "60", "--script", "res://tests/heroes.gd"],
            temp, env, args.timeout, "GODOT_HEROES_OK",
        ):
            return 1
        if not run_stage(
            "reposicionamento", command + ["--script", "res://tests/reposition.gd"],
            temp, env, args.timeout, "GODOT_REPOSITION_OK",
        ):
            return 1
        if not run_stage(
            "progressão da run", command + ["--fixed-fps", "60", "--script", "res://tests/progression.gd"],
            temp, env, args.timeout, "GODOT_PROGRESSION_OK",
        ):
            return 1
        if not run_stage(
            "drop e coleta de cristais", command + ["--fixed-fps", "60", "--script", "res://tests/crystals.gd"],
            temp, env, args.timeout, "GODOT_CRYSTALS_OK",
        ):
            return 1
        if not run_stage(
            "efeitos de morte e carga",
            command + ["--fixed-fps", "60", "--script", "res://tests/death_effects.gd"],
            temp, env, args.timeout, "GODOT_DEATH_EFFECTS_OK",
        ):
            return 1
        if not run_stage(
            "sessão e pacotes", command + ["--fixed-fps", "60", "--script", "res://tests/session.gd"],
            temp, env, args.timeout, "GODOT_SESSION_OK",
        ):
            return 1
        if not run_stage(
            "catálogo e pools B02-B", command + ["--fixed-fps", "60", "--script", "res://tests/b02_b.gd"],
            temp, env, args.timeout, "GODOT_B02_B_OK",
        ):
            return 1
        if not run_stage(
            "maestria e save", command + ["--fixed-fps", "60", "--script", "res://tests/mastery.gd"],
            temp, env, args.timeout, "GODOT_MASTERY_OK",
        ):
            return 1
        if not run_stage(
            "ciclo completo B04", command + ["--fixed-fps", "60", "--script", "res://tests/b04_playtest.gd"],
            temp, env, args.timeout, "GODOT_B04_PLAYTEST_OK",
        ):
            return 1
        if not run_stage(
            "velocidade da run", command + ["--fixed-fps", "60", "--script", "res://tests/run_speed.gd"],
            temp, env, args.timeout, "GODOT_RUN_SPEED_OK",
        ):
            return 1
        if not run_stage(
            "42 combinações de habilidades e Hero Lab",
            command + ["--fixed-fps", "60", "--script", "res://tests/hero_skills.gd"],
            temp, env, args.timeout, "GODOT_HERO_SKILLS_OK",
        ):
            return 1
        if not run_stage(
            "Santuário, recrutamento e coleção",
            command + ["--fixed-fps", "60", "--script", "res://tests/sanctuary.gd"],
            temp, env, args.timeout, "GODOT_SANCTUARY_OK",
        ):
            return 1
        if not run_stage(
            "animações, hit e proteção de stagger",
            command + ["--fixed-fps", "60", "--script", "res://tests/hero_animations.gd"],
            temp, env, args.timeout, "GODOT_HERO_ANIMATIONS_OK",
        ):
            return 1
        if args.test_input and not run_stage(
            "movimentação", command + ["--script", "res://tests/movement.gd"],
            temp, env, args.timeout, "GODOT_MOVEMENT_OK",
        ):
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
