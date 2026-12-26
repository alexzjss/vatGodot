"""Export the web game's ordered character IDs as a Unity seed file."""

import argparse
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
GROUPS = ("heroes", "bosses", "guests")


def read_roster(path):
    source = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(source, dict):
        raise ValueError("o elenco precisa ser um objeto JSON")
    roster = {"schemaVersion": 1}
    for group in GROUPS:
        ids = source.get(group)
        if not isinstance(ids, list) or any(
            not isinstance(item, str) or re.fullmatch(r"[a-z0-9][a-z0-9_-]*", item) is None
            for item in ids
        ):
            raise ValueError(f"{group}: esperado um array de IDs")
        if len(ids) != len(set(ids)):
            raise ValueError(f"{group}: IDs duplicados")
        roster[group] = ids
    return roster


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=ROOT.parent / "vatBattles/fighters/roster.json")
    parser.add_argument("--output", type=Path, default=ROOT / "Assets/_Project/Data/Seed/roster_seed.json")
    args = parser.parse_args()
    try:
        roster = read_roster(args.source)
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(json.dumps(roster, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    except (OSError, ValueError) as error:
        parser.exit(1, f"Erro ao migrar elenco: {error}\n")
    print(f"Elenco: {len(roster['heroes'])} heróis, {len(roster['bosses'])} chefes, {len(roster['guests'])} convidados")
    print(f"Seed: {args.output.resolve()}")


if __name__ == "__main__":
    main()
