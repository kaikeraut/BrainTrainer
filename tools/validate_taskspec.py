"""Validate TaskSpec files against schema/taskspec.schema.json plus the semantic
rules in design/03_taskspec_schema.md. No third-party packages.
Run: python -I tools/validate_taskspec.py [tasks/*.json]"""
import json, re, sys, os, glob

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCHEMA = json.load(open(os.path.join(ROOT, "schema", "taskspec.schema.json"), encoding="utf8"))
SKILLS = {s["id"]: s for s in json.load(open(os.path.join(ROOT, "data", "skills.json"), encoding="utf8"))["skills"]}
TAGGABLE = {"v1", "v1-measure", "v1-overlay", "v2", "v3"}

def is_type(v, t):
    return {"object": lambda: isinstance(v, dict), "array": lambda: isinstance(v, list),
            "string": lambda: isinstance(v, str), "boolean": lambda: isinstance(v, bool),
            "integer": lambda: isinstance(v, int) and not isinstance(v, bool),
            "number": lambda: isinstance(v, (int, float)) and not isinstance(v, bool),
            "null": lambda: v is None}[t]()

def deref(ref):
    node = SCHEMA
    for k in ref[2:].split("/"): node = node[k]
    return node

def check(v, sch, path, errs):
    if "$ref" in sch: return check(v, deref(sch["$ref"]), path, errs)
    n0 = len(errs)
    e = lambda m: errs.append(f"{path}: {m}")
    if "const" in sch and v != sch["const"]: e(f"expected {sch['const']!r}, got {v!r}")
    if "enum" in sch and v not in sch["enum"]: e(f"{v!r} not one of {sch['enum']}")
    if "type" in sch:
        ts = sch["type"] if isinstance(sch["type"], list) else [sch["type"]]
        if not any(is_type(v, t) for t in ts): e(f"expected {sch['type']}, got {type(v).__name__}"); return False
    if "oneOf" in sch:
        results = []
        for alt in sch["oneOf"]:
            sub = []; check(v, alt, path, sub); results.append(sub)
        ok = [r for r in results if not r]
        if len(ok) != 1:
            e(f"oneOf matched {len(ok)} alternatives")
            if not ok:
                for i, r in enumerate(results): errs.extend(f"  alt{i} {x}" for x in r[:3])
    if isinstance(v, dict):
        for r in sch.get("required", []):
            if r not in v: e(f"missing required '{r}'")
        props = sch.get("properties", {})
        for k, x in v.items():
            if k in props: check(x, props[k], f"{path}.{k}", errs)
            elif "additionalProperties" in sch:
                ap = sch["additionalProperties"]
                if ap is False: e(f"unexpected property '{k}'")
                elif isinstance(ap, dict): check(x, ap, f"{path}.{k}", errs)
        if "minProperties" in sch and len(v) < sch["minProperties"]: e("too few properties")
    if isinstance(v, list):
        if "minItems" in sch and len(v) < sch["minItems"]: e(f"needs at least {sch['minItems']} items")
        if "items" in sch:
            for i, x in enumerate(v): check(x, sch["items"], f"{path}[{i}]", errs)
    if isinstance(v, str) and "pattern" in sch and not re.search(sch["pattern"], v): e(f"'{v}' does not match {sch['pattern']}")
    if is_type(v, "number"):
        if "minimum" in sch and v < sch["minimum"]: e(f"{v} < minimum {sch['minimum']}")
        if "maximum" in sch and v > sch["maximum"]: e(f"{v} > maximum {sch['maximum']}")
        if "exclusiveMinimum" in sch and v <= sch["exclusiveMinimum"]: e(f"{v} must be > {sch['exclusiveMinimum']}")
    return len(errs) == n0

def sign(x): return (x > 0) - (x < 0)

def composite(dims, vec, weights):
    tot = 0.0; wsum = 0.0
    for name, d in dims.items():
        w = weights.get(name, 1.0); wsum += w
        tot += w * (vec[name] - d["min"]) / (d["max"] - d["min"])
    return tot / wsum if wsum else 0.0

def semantic(spec, errs):
    e = errs.append
    # 1 targets
    for kind in ("primary", "secondary"):
        for sid in spec["targets"].get(kind, []):
            s = SKILLS.get(sid)
            if not s: e(f"targets.{kind}: {sid} not in data/skills.json"); continue
            if s["status"] == "alias": e(f"targets.{kind}: {sid} is an alias of {s['canonical']}; tag the canonical id")
            elif s["status"] == "group": e(f"targets.{kind}: {sid} is a group heading")
            elif s["status"] not in TAGGABLE: e(f"targets.{kind}: {sid} has status {s['status']} and cannot be a target")
    dims = spec["difficulty"]["dimensions"]
    weights = spec["difficulty"].get("weights", {})
    # 2 names
    def need(name, where):
        if name not in dims: e(f"{where}: '{name}' is not a difficulty dimension")
    for n in spec["difficulty"]["order"]: need(n, "difficulty.order")
    for n in weights: need(n, "difficulty.weights")
    succ = spec["measures"]["success"]
    if "rt_dimension" in succ: need(succ["rt_dimension"], "measures.success.rt_dimension")
    for fld in ("stimulus.exposure_ms", "input.timeout_ms"):
        a, b = fld.split("."); val = spec[a].get(b)
        if isinstance(val, str) and val.startswith("difficulty:"): need(val[11:], fld)
    # 3 dimension sanity
    for name, d in dims.items():
        if d["min"] == d["max"]: e(f"difficulty.dimensions.{name}: min == max")
        lo, hi = sorted((d["min"], d["max"]))
        if not (lo <= d["start"] <= hi): e(f"difficulty.dimensions.{name}: start outside [min, max]")
        if sign(d["step"]) != sign(d["max"] - d["min"]): e(f"difficulty.dimensions.{name}: step sign must match max - min")
        if d["type"] == "int" and any(x != int(x) for x in (d["min"], d["max"], d["start"], d["step"])):
            e(f"difficulty.dimensions.{name}: int dimension has non-integer values")
        # 3b plain wording (14 Dec): every setting has a plain name; formats and words must fit
        if not d.get("label"): e(f"difficulty.dimensions.{name}: needs a plain label")
        fmt = d.get("format")
        if fmt in ("share10", "share20"):
            per = 10 if fmt == "share10" else 20
            if not all(0 <= x <= 1 for x in (d["min"], d["max"])): e(f"difficulty.dimensions.{name}: {fmt} needs values between 0 and 1")
            if any(abs(x * per - round(x * per)) > 1e-9 for x in (d["min"], d["max"], d["start"], d["step"])):
                e(f"difficulty.dimensions.{name}: {fmt} values must be whole steps of 1/{per}")
        if fmt == "grid" and d["type"] != "int": e(f"difficulty.dimensions.{name}: grid needs an int dimension")
        if "values" in d:
            if d["type"] != "int": e(f"difficulty.dimensions.{name}: values need an int dimension")
            else:
                count = int(round(abs(d["max"] - d["min"]) / abs(d["step"]))) + 1
                if len(d["values"]) != count: e(f"difficulty.dimensions.{name}: {count} steps need {count} values, not {len(d['values'])}")
            if fmt: e(f"difficulty.dimensions.{name}: give format or values, not both")
        if fmt == "row" and d["type"] != "int": e(f"difficulty.dimensions.{name}: row needs an int dimension")
        # round 8 (15 Dec): a change you can see shows on its own first; words for going up and down
        if "new_look" in d:
            if d["type"] != "int": e(f"difficulty.dimensions.{name}: new_look needs an int dimension")
            count = int(round(abs(d["max"] - d["min"]) / abs(d["step"]))) + 1
            for way in ("up", "down"):
                w = d["new_look"].get(way)
                texts = w if isinstance(w, list) else [w]
                if isinstance(w, list) and len(w) != count:
                    e(f"difficulty.dimensions.{name}.new_look.{way}: {count} steps need {count} entries, not {len(w)}")
                for x in texts:
                    for ph in re.findall(r"\{([^}]*)\}", str(x)):
                        if ph not in ("n", "added", "symbol"):
                            e(f"difficulty.dimensions.{name}.new_look.{way}: unknown placeholder {{{ph}}}")
            if isinstance(d["new_look"].get("up"), list) and d["new_look"]["up"][0]:
                e(f"difficulty.dimensions.{name}.new_look.up: the first step can't be reached going up, so its words must be empty")
            if isinstance(d["new_look"].get("down"), list) and d["new_look"]["down"][-1]:
                e(f"difficulty.dimensions.{name}.new_look.down: the last step can't be reached going down, so its words must be empty")
        # 18 Dec: a line of its own on the round page and end page when this setting changes
        if "change_note" in d:
            for way in ("round", "end"):
                for ph in re.findall(r"\{([^}]*)\}", str(d["change_note"].get(way, ""))):
                    if ph != "steps" or name != "n":
                        e(f"difficulty.dimensions.{name}.change_note.{way}: unknown placeholder {{{ph}}} ({{steps}} is for the setting n)")
    # 4-5 assessment (v2 item 2, 17 Dec: a session_only game has none; its first play is its starting point.
    # v2 item 3, 18 Dec: nor has a daily game, Pair Review; v2 item 4, 18 Dec: nor Listening, no_assessment)
    own = spec.get("session_only") or spec.get("daily")
    if spec.get("session_only") and spec.get("daily"): e("session_only and daily: a game is one or the other")
    a = spec.get("assessment")
    if spec.get("no_assessment") and a is not None: e("no_assessment: the game has an assessment")
    if a is None:
        if not (own or spec.get("no_assessment")): e("assessment: required, unless the game is session_only, daily or no_assessment")
        a = {}
    if a.get("type") == "ladder":
        prev = -1.0
        for i, lvl in enumerate(a["levels"]):
            missing = set(dims) - set(lvl); extra = set(lvl) - set(dims)
            if missing: e(f"assessment.levels[{i}]: missing dimensions {sorted(missing)}")
            if extra: e(f"assessment.levels[{i}]: unknown dimensions {sorted(extra)}")
            if not missing and not extra:
                D = composite(dims, lvl, weights)
                if D < prev - 1e-9: e(f"assessment.levels[{i}]: composite difficulty decreases ({D:.3f} < {prev:.3f})")
                prev = D
        if ("pass_count" in a) == ("pass_accuracy" in a): e("assessment: give exactly one of pass_count or pass_accuracy")
        if a.get("pass_count", 0) > a["trials_per_level"]: e("assessment.pass_count > trials_per_level")
    elif a.get("type") == "fixed_block":
        missing = set(dims) - set(a["difficulty"]); extra = set(a["difficulty"]) - set(dims)
        if missing: e(f"assessment.difficulty: missing dimensions {sorted(missing)}")
        if extra: e(f"assessment.difficulty: unknown dimensions {sorted(extra)}")
    # 5a editions (14 Dec) share the band field with age bands, so a task has one or the other
    if "edition" in a and spec.get("age_bands"): e("assessment.edition: a task with age_bands cannot also have an edition")
    if "edition_change" in a and "edition" not in a: e("assessment.edition_change: only an assessment with an edition says what changed")
    # 5a2 catch games (round 8, 15 Dec): only what the player should tap counts
    if "catch" in spec["measures"] and spec["response"]["type"] not in ("set", "go_nogo"):
        e("measures.catch: only games with keys to tap (response set or go_nogo) can count catches")
    if a.get("score") == "catch" and "catch" not in spec["measures"]: e("assessment.score catch: needs measures.catch")
    # 5b plain unit for the result (14 Dec): how players read the score
    u = a.get("unit", {})
    kind = u.get("kind")
    if a.get("type") == "ladder" and kind not in ("ladder_dim", "ladder_level"):
        e("assessment.unit: a ladder needs kind ladder_dim or ladder_level")
    if a.get("type") == "fixed_block":
        want = {"rt_median": "seconds", "ies": "seconds", "accuracy": "percent_right", "catch": "percent_right", "dprime": "points"}.get(a.get("score"))
        if kind != want: e(f"assessment.unit: score {a.get('score')} needs kind {want}, not {kind}")
    if kind == "ladder_dim" and not u.get("did"): e("assessment.unit: ladder_dim needs did, the verb for one try")
    if kind != "ladder_dim" and "did" in u: e("assessment.unit.did: only kind ladder_dim has a verb")
    if kind == "ladder_dim":
        dim = u.get("dimension")
        if dim not in dims: e(f"assessment.unit.dimension: {dim} is not a difficulty dimension")
        elif a.get("type") == "ladder":
            vals = [lvl.get(dim) for lvl in a["levels"]]
            if any(x is None for x in vals): e(f"assessment.unit.dimension: {dim} is missing from a level")
            elif any(y < x for x, y in zip(vals, vals[1:])): e(f"assessment.unit.dimension: {dim} must not fall from one level to the next")
            elif len(set(vals[:2])) < 2: e(f"assessment.unit.dimension: {dim} must change between levels 1 and 2")
    elif "dimension" in u:
        e("assessment.unit.dimension: only kind ladder_dim names a dimension")
    # 6 success rule
    if succ["rule"] == "correct_within_limit" and "rt_dimension" not in succ: e("measures.success: correct_within_limit needs rt_dimension")
    if succ["rule"] == "accuracy_at_least" and "value" not in succ: e("measures.success: accuracy_at_least needs value")
    # 7 adaptation
    ad = spec["training"]["adaptation"]
    if ad["scope"] == "trial" and not ("harder_after" in ad and "easier_after" in ad): e("training.adaptation: trial scope needs harder_after and easier_after")
    if ad["scope"] == "round":
        if not ("round_harder_accuracy" in ad and "round_easier_accuracy" in ad): e("training.adaptation: round scope needs both accuracy thresholds")
        elif ad["round_easier_accuracy"] >= ad["round_harder_accuracy"]: e("training.adaptation: round_easier_accuracy must be < round_harder_accuracy")
    if ad["scope"] == "misses":
        if not own: e("training.adaptation: misses scope is for session_only and daily games (one step per play)")
        if not ("harder_max_misses" in ad and "easier_min_misses" in ad): e("training.adaptation: misses scope needs harder_max_misses and easier_min_misses")
        elif ad["harder_max_misses"] >= ad["easier_min_misses"]: e("training.adaptation: harder_max_misses must be < easier_min_misses")
    if ad["scope"] == "set":   # v2 item 4 (18 Dec): after each set of questions (a Listening message)
        if own: e("training.adaptation: set scope is for games the task runner plays")
        if not ("harder_max_misses" in ad and "easier_min_misses" in ad): e("training.adaptation: set scope needs harder_max_misses and easier_min_misses")
        elif ad["harder_max_misses"] >= ad["easier_min_misses"]: e("training.adaptation: harder_max_misses must be < easier_min_misses")
    # 8b placeholders in player text (14 Dec): {steps} reads the n dimension ("2 steps")
    for txt in list(spec.get("instructions", [])) + [spec.get("reminder", "")]:
        if "{steps}" in txt and "n" not in dims: e("instructions: {steps} needs an n dimension")
        rest = txt.replace("{steps}", "")
        if "{" in rest or "}" in rest: e(f"instructions: unknown placeholder in {txt!r}")
    # 8 presentations
    if sum(1 for p in spec["presentations"] if p.get("default")) != 1: e("presentations: exactly one must have default: true")
    # 10 age bands (13 Dec): the copy for each band must itself pass rules 3 and 5
    bands = spec.get("age_bands", [])
    if bands:
        defaults = [b for b in bands if b.get("default")]
        if len(defaults) != 1: e("age_bands: exactly one must have default: true")
        for b in defaults:
            if any(k in b for k in ("dimensions", "generator_params", "typical_trial_s", "assessment")):
                e(f"age_bands {b['id']}: the default band is the spec as written and changes nothing")
        ids = [b["id"] for b in bands]
        if len(set(ids)) != len(ids): e("age_bands: ids must be unique")
        spans = sorted((b["min_age"], b["max_age"], b["id"]) for b in bands)
        for lo, hi, bid in spans:
            if lo > hi: e(f"age_bands {bid}: min_age > max_age")
        for (lo1, hi1, b1), (lo2, hi2, b2) in zip(spans, spans[1:]):
            if lo2 <= hi1: e(f"age_bands {b1} and {b2} overlap")
            elif lo2 != hi1 + 1: e(f"age_bands: ages {hi1 + 1} to {lo2 - 1} have no band")
        params = spec["generator"].get("params", {})
        for b in bands:
            where = f"age_bands {b['id']}"
            for k, ov in b.get("dimensions", {}).items():
                if "values" in dims.get(k, {}) and ("min" in ov or "step" in ov):
                    e(f"{where}: {k} has a word for each step, so a band may change only its max and start")
            merged = {k: dict(v) for k, v in dims.items()}
            for k, over in b.get("dimensions", {}).items():
                if k not in dims: e(f"{where}: '{k}' is not a difficulty dimension"); continue
                merged[k].update(over)
            for name, d in merged.items():
                if d["min"] == d["max"]: e(f"{where}: {name} min == max")
                lo, hi = sorted((d["min"], d["max"]))
                if not (lo <= d["start"] <= hi): e(f"{where}: {name} start outside [min, max]")
                if sign(d["step"]) != sign(d["max"] - d["min"]): e(f"{where}: {name} step sign must match max - min")
                if d["type"] == "int" and any(x != int(x) for x in (d["min"], d["max"], d["start"])):
                    e(f"{where}: {name} int dimension has non-integer values")
            for k in b.get("generator_params", {}):
                if k not in params: e(f"{where}: generator param '{k}' is not in generator.params")
            ad = b.get("assessment", {}).get("difficulty")
            if ad is not None:
                if a.get("type") != "fixed_block": e(f"{where}: assessment.difficulty needs a fixed_block assessment")
                missing = set(dims) - set(ad); extra = set(ad) - set(dims)
                if missing: e(f"{where}: assessment.difficulty missing dimensions {sorted(missing)}")
                if extra: e(f"{where}: assessment.difficulty unknown dimensions {sorted(extra)}")
                for k, v in ad.items():
                    if k in merged:
                        lo, hi = sorted((merged[k]["min"], merged[k]["max"]))
                        if not (lo <= v <= hi): e(f"{where}: assessment.difficulty.{k} {v} outside the band's [{lo}, {hi}]")

def validate(path):
    spec = json.load(open(path, encoding="utf8"))
    errs = []
    check(spec, SCHEMA, "$", errs)
    if not errs: semantic(spec, errs)
    return errs

def validate_skill_texts(task_files):
    ## 14 Dec: every skill a game measures directly has its approved texts (data/skill_texts.json).
    errs = []
    path = os.path.join(ROOT, "data", "skill_texts.json")
    try:
        doc = json.load(open(path, encoding="utf8"))
    except Exception as x:
        return [f"data/skill_texts.json unreadable: {x}"]
    texts = doc.get("skills", {})
    primary = []
    for f in task_files:
        for sid in json.load(open(f, encoding="utf8")).get("targets", {}).get("primary", []):
            if sid not in primary: primary.append(sid)
    for sid in primary:
        t = texts.get(sid)
        if t is None: errs.append(f"skill {sid}: no texts"); continue
        for k in ("name", "one_line", "what", "why", "in_avadhan"):
            if not str(t.get(k, "")).strip(): errs.append(f"skill {sid}: empty {k}")
        if len(t.get("where", [])) != 5: errs.append(f"skill {sid}: needs 5 'where you use it' items")
    for sid in texts:
        if sid not in primary: errs.append(f"skill {sid}: has texts but no game measures it directly")
    grouped = [sid for g in doc.get("groups", []) for sid in g.get("skills", [])]
    if sorted(grouped) != sorted(texts): errs.append("groups must list every skill exactly once")
    return errs

if __name__ == "__main__":
    files = sys.argv[1:] or sorted(f for f in glob.glob(os.path.join(ROOT, "tasks", "*.json")) if not f.endswith("manifest.json"))
    bad = 0
    for f in files:
        errs = validate(f)
        print(("FAIL " if errs else "ok   ") + os.path.relpath(f, ROOT))
        for x in errs: print("     " + x)
        bad += bool(errs)
    if not sys.argv[1:]:
        errs = validate_skill_texts(files)
        print(("FAIL " if errs else "ok   ") + os.path.join("data", "skill_texts.json"))
        for x in errs: print("     " + x)
        bad += bool(errs)
    sys.exit(1 if bad else 0)
