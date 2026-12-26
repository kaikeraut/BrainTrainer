"""Offline content gate. Run before adding or expanding question banks."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

def validate(root=ROOT):
    errors = []
    def check(ok, label):
        if not ok:
            errors.append(label)
    manifest = json.loads((root / "tasks/manifest.json").read_text(encoding="utf8"))
    ids = sum((manifest.get(key, []) for key in ("tasks", "daily", "session_only", "standalone")), [])
    check(len(ids) == len(set(ids)), "manifest has duplicate games")
    for game in ids:
        spec = json.loads((root / "tasks" / (game + ".json")).read_text(encoding="utf8"))
        check(spec["id"] == game, game + ": ID mismatch")
        for presentation in spec["presentations"]:
            check((root / presentation["scene"].replace("res://", "")).is_file(), game + ": missing scene")
    vocabulary = json.loads((root / "data/vocabulary.json").read_text(encoding="utf8"))
    seen = set()
    for stage, rows in enumerate(vocabulary, 1):
        for row in rows:
            label = f"vocabulary stage {stage}: {row[0]}"
            check(len(row) == 6 and all(isinstance(x, str) and x.strip() for x in row), label + ": incomplete row")
            check(len({x.casefold() for x in (row[1], row[2], row[4], row[5])}) == 4, label + ": ambiguous duplicate choices")
            check(row[0].casefold() not in seen, label + ": repeated headword")
            seen.add(row[0].casefold())
    analogy = json.loads((root / "data/analogical_reasoning.json").read_text(encoding="utf8"))
    for stage, rows in enumerate(analogy, 1):
        for pairs, explanation in rows:
            label = f"analogy stage {stage}"
            check(len(pairs) == 5 and bool(explanation.strip()), label + ": group needs five pairs and an explanation")
            check(len({p[0].casefold() for p in pairs}) == 5, label + ": repeated prompt")
            check(len({p[1].casefold() for p in pairs}) == 5, label + ": repeated answer")
    return errors

if __name__ == "__main__":
    errors = validate()
    for error in errors:
        print("FAIL", error)
    print(f"{len(errors)} content errors" if errors else "Content validation passed")
    raise SystemExit(bool(errors))
