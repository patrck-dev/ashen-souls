"""Audit PO coverage against the English source for the isolated playtest."""
import argparse
import ast
from collections import Counter
from pathlib import Path
import re

LOCALE = Path(__file__).resolve().parents[1] / "locale"
NAMED = re.compile(r"\{([A-Za-z_][A-Za-z0-9_]*)\}")
POSITIONAL = re.compile(r"(?<!%)%(?:[-+0#]*\d*(?:\.\d+)?)?([sdifv])")
FIELD = re.compile(r'^(msgid_plural|msgid|msgstr(?:\[\d+\])?)\s+(".*")$')


def read_catalog(path):
    entries = {}
    for block in re.split(r"\n\s*\n", path.read_text(encoding="utf-8-sig")):
        fields = {}
        current = None
        for line in block.splitlines():
            match = FIELD.match(line)
            if match:
                current, quoted = match.groups()
                fields[current] = ast.literal_eval(quoted)
            elif current and line.startswith('"'):
                fields[current] += ast.literal_eval(line)
        if "msgid" in fields:
            key = fields["msgid"]
            if key in entries:
                raise ValueError(f"{path.name}: duplicate {key!r}")
            entries[key] = fields
    return entries


def signature(text):
    return Counter(NAMED.findall(text)), POSITIONAL.findall(text)


def forms(entry):
    return [value for field, value in entry.items() if field.startswith("msgstr")]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--strict", action="store_true", help="Fail on any missing translation")
    parser.add_argument("--list-missing", action="store_true")
    args = parser.parse_args()
    base = read_catalog(LOCALE / "en.po")
    base.pop("", None)
    invalid = False
    incomplete = False
    for path in sorted(LOCALE.glob("*.po")):
        catalog = read_catalog(path)
        missing = []
        malformed = []
        plural_header = catalog.get("", {}).get("msgstr", "")
        count_match = re.search(r"nplurals=(\d+)", plural_header)
        plural_count = int(count_match[1]) if count_match else 0
        for key, entry in base.items():
            candidates = forms(catalog.get(key, {}))
            if not candidates or not all(candidates):
                missing.append(key)
                continue
            expected_count = plural_count if "msgid_plural" in entry else 1
            expected_signatures = [signature(value) for value in forms(entry)]
            if len(candidates) != expected_count or any(signature(value) not in expected_signatures for value in candidates):
                malformed.append(key)
        invalid |= bool(malformed)
        incomplete |= bool(missing)
        print(f"{path.stem}: {len(base) - len(missing)}/{len(base)}; missing={len(missing)}; format errors={len(malformed)}")
        if malformed or (args.list_missing and missing):
            print("  ", ", ".join(malformed + (missing if args.list_missing else [])))
    return int(invalid or (args.strict and incomplete))


if __name__ == "__main__":
    raise SystemExit(main())
