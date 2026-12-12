"""Generate the canonical skill table (data/skills.json, design/01_skill_table.md)
from the frozen GDD docx. Run: python -I tools/gen_skill_table.py
The GDD is never modified; statuses and aliases live in this script."""
import zipfile, re, html, json, sys, os
from collections import OrderedDict

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GDD = os.path.join(ROOT, "MemoryGame_GDD_Frozen_Framework_v1.0.docx")

# ---------- explicit decisions (the only editable part) ----------
STATUS = {
  # v1 trained and assessed
  "1.1.1.1":"v1","1.1.1.2":"v1","1.1.3.1":"v1","1.1.4.1":"v1","1.1.4.2":"v1",
  "1.2.1":"v1","1.2.2":"v1","1.2.3":"v1","1.2.4":"v1","1.2.7":"v1",
  "1.3.1.1":"v1","1.3.1.4":"v1","1.3.2.1":"v1","1.3.3.4":"v1",
  "1.4.2":"v1","1.4.7":"v1",
  "1.5.1":"v1","1.5.1.1":"v1","1.5.1.2":"v1","1.5.2":"v1","1.5.4":"v1","1.5.5":"v1",
  "1.8.3":"v1","1.8.4":"v1",
  "1.9.2":"v1","1.9.3":"v1","1.9.5":"v1",
  # v1 measured but not a target
  "1.1.3.2":"v1-measure","1.1.3.3":"v1-measure","1.1.2.1":"v1-measure","1.1.2.3":"v1-measure",
  "10.3":"v1-overlay","10.4":"v1-overlay","10.1":"v1-overlay",
  "9.1":"v1-context","4.7":"v1-context",
  "11.7":"v1-measure",
  # v2
  "1.1.2.2":"v2","1.1.2.4":"v2","1.1.1.3":"v2","1.1.1.3.1":"v2","1.1.1.3.2":"v2","1.1.3.4":"v2","1.1.4.3":"v2",
  "1.3.3.2":"v2","1.4.1":"v2","1.4.4":"v2","1.4.6":"v2","1.4.10":"v2","1.4.11":"v2","1.5.3":"v2",
  "1.7.1":"v2","1.7.2":"v2","1.7.7":"v2","1.9.4":"v2","1.9.6":"v2",
  "10.5":"v2","10.6":"v2","11.2":"v2","11.6":"v2","12.6":"v2","12.3":"v2","12.4":"v2",
  # v3 (coding only)
  "7.3":"v3","7.6":"v3","7.8":"v3","12.10":"v3",
  # cut (needs non-code assets, agreements, or user volume)
  "4.1":"cut","2.8":"cut",
}
UMBRELLA_DEFAULT = {  # default for leaves not listed above
  "1":"deferred","2":"never","3":"cut","4":"never","5":"cut","6":"never","7":"deferred",
  "8":"never","9":"never","10":"deferred","11":"deferred","12":"deferred",
}
ALIAS = {  # alias id -> canonical id
  "8":"1.6","8.1":"1.6.1","8.2":"1.6.2","8.4":"1.6.3","8.5":"1.6.4","8.6":"1.6.7","8.7":"1.6.6","8.8":"1.6.8",
  "1.8.5":"1.1.4.2","1.5.8":"10.1","1.5.9":"6.5","12.5":"10.5","5.2":"4.1","1.4.8":"1.8.3","9.5":"10.1",
  "1.2.5":"1.2.2",
}
NOTE = {
  "2":"Measured as learning curves and transfer, never a task target",
  "6":"Product motivation layer is a feature, never a score (frozen principle)",
  "9.1":"Session check-in rating only",
  "4.7":"Session check-in rating only",
  "1.6":"Exercised by Flanker Search and Symbol Coding, not scored",
  "3":"Open-ended output needs an external LLM judge",
  "5":"Needs licensed face and scene stimulus sets",
  "2.8":"Needs users and a study design",
  "4.1":"Needs licensed face stimulus sets",
  "1.7":"Single language in v2; localization framework is v3",
  "11.7":"Partly measured by Choice Reaction",
  "1.2.5":"Overlaps selective attention",
}
TASKS = {  # v1 task -> (primary skills, secondary skills)
  "spatial_span":(["1.1.4.2"],["1.1.1.1"]),
  "dual_nback":(["1.1.1.2"],["1.2.3","1.5.5"]),
  "grid_recall":(["1.1.4.1"],["1.1.1.1"]),
  "pair_association":(["1.1.3.1"],["1.1.3.2"]),
  "vigilance_stream":(["1.2.1","1.2.7"],["1.5.1.1"]),
  "flanker_search":(["1.2.2"],["1.3.1.1"]),
  "symbol_coding":(["1.3.1.1"],["1.1.3.1"]),
  "choice_reaction":(["1.3.2.1","1.3.1.4"],["1.2.1","11.7"]),
  "stroop_gonogo":(["1.5.1","1.5.1.1","1.5.1.2"],["1.2.2"]),
  "rule_switch":(["1.5.4","1.5.2"],["1.2.4"]),
  "mental_rotation":(["1.8.3"],["1.8.4"]),
  "number_sprint":(["1.9.3","1.9.2"],["1.3.3.4","1.9.5"]),
  "matrix_completion":(["1.4.2","1.4.7"],[]),
  "dual_task_mode":(["1.2.3"],[]),
  "confidence_overlay":(["10.3","10.4"],["10.1"]),
}
# ---------- end of decisions ----------

def read_gdd():
    x = zipfile.ZipFile(GDD).read("word/document.xml").decode("utf8")
    out = []
    for p in re.findall(r"<w:p[ >].*?</w:p>", x, flags=re.S):
        st = re.search(r'<w:pStyle w:val="([^"]+)"', p)
        t = html.unescape("".join(re.findall(r"<w:t[^>]*>(.*?)</w:t>", p, flags=re.S))).strip()
        if t: out.append((st.group(1) if st else "", t))
    return out

def parse(lines):
    skills = OrderedDict()
    in_framework = False
    for style, t in lines:
        if t.startswith("Foundation 1"): break
        if "Frozen Mental-Performance Framework" in t: in_framework = True
        if not in_framework: continue
        m = re.match(r"^(\d+(?:\.\d+)*)\.?\s+(.+)$", t)
        if not m: continue
        sid, name = m.group(1), m.group(2).strip()
        name = re.sub(r"\s+—.*$", "", name)  # strip "— Frozen Detailed Structure"
        if sid not in skills: skills[sid] = name
    return skills

def build():
    skills = parse(read_gdd())
    ids = list(skills)
    children = {s: [i for i in ids if i.startswith(s + ".") and i.count(".") == s.count(".") + 1] for s in ids}
    task_map = {}
    for task, (prim, sec) in TASKS.items():
        for s in prim: task_map.setdefault(s, []).append(task + " (primary)")
        for s in sec: task_map.setdefault(s, []).append(task + " (secondary)")
    rows = []
    for sid in ids:
        umb = sid.split(".")[0]
        leaf = not children[sid]
        if sid in ALIAS:
            status = "alias"
        elif sid in STATUS:
            status = STATUS[sid]
        elif not leaf:
            status = "group"
        else:
            # inherit explicit status of nearest listed ancestor, else umbrella default
            anc = sid
            status = None
            while "." in anc:
                anc = anc.rsplit(".", 1)[0]
                if anc in STATUS and STATUS[anc] in ("v2", "v3", "cut", "never"):
                    status = STATUS[anc]; break
                if anc in ALIAS: status = "alias"; break
            if status is None: status = UMBRELLA_DEFAULT[umb]
        rows.append({
            "id": sid, "name": skills[sid], "umbrella": umb,
            "parent": sid.rsplit(".", 1)[0] if "." in sid else None,
            "leaf": leaf, "status": status,
            "canonical": ALIAS.get(sid, sid),
            "tasks": task_map.get(sid, []),
            "note": NOTE.get(sid, ""),
        })
    # group by umbrella, keep GDD order inside each umbrella
    rows.sort(key=lambda r: int(r["umbrella"]))
    return rows

STATUS_DESC = {
  "v1":"Trained and assessed in v1","v1-measure":"Measured in v1 as part of other tasks, not a target",
  "v1-overlay":"Measured in v1 by the per-trial confidence overlay","v1-context":"Session check-in context only, never scored",
  "v2":"Planned for v2","v3":"Planned for v3 (coding only)","deferred":"Not planned; eligible for a later version",
  "cut":"Cut: needs non-code assets, agreements or user volume","never":"Never a trained skill by design",
  "alias":"Duplicate of a canonical ID; tasks must tag the canonical ID","group":"Grouping heading, not a skill",
}

def write(rows):
    os.makedirs(os.path.join(ROOT, "data"), exist_ok=True)
    os.makedirs(os.path.join(ROOT, "design"), exist_ok=True)
    with open(os.path.join(ROOT, "data", "skills.json"), "w", encoding="utf8") as f:
        json.dump({"source": os.path.basename(GDD), "generated_by": "tools/gen_skill_table.py",
                   "status_legend": STATUS_DESC, "skills": rows}, f, indent=2, ensure_ascii=False)
    counts = {}
    for r in rows: counts[r["status"]] = counts.get(r["status"], 0) + 1
    md = ["# 01 - Canonical Skill Table", "",
          "Generated from the frozen GDD by `tools/gen_skill_table.py`. Do not edit by hand; change the decision tables in the script and regenerate. Machine-readable copy: `data/skills.json`.", "",
          "## Status legend", "", "| Status | Meaning | Count |", "|---|---|---|"]
    for k, v in STATUS_DESC.items(): md.append(f"| {k} | {v} | {counts.get(k,0)} |")
    md += ["", "## Rules", "",
           "- Every TaskSpec tags skills by **canonical ID** only. An alias ID is rejected by the validator.",
           "- A `group` row is a heading in the GDD and is never tagged.",
           "- Changing a status is a scope change and must be logged in `MemoryGame_Scope_v1.0.md`.", ""]
    cur = None
    for r in rows:
        if r["umbrella"] != cur:
            cur = r["umbrella"]
            top = next(x for x in rows if x["id"] == cur)
            md += ["", f"## {cur}. {top['name']}", "", "| ID | Name | Status | Canonical | v1 tasks | Note |", "|---|---|---|---|---|---|"]
        if r["id"] == cur:
            continue
        canon = "" if r["canonical"] == r["id"] else r["canonical"]
        md.append(f"| {r['id']} | {r['name']} | {r['status']} | {canon} | {', '.join(r['tasks'])} | {r['note']} |")
    # umbrella-level notes
    md += ["", "## Umbrella-level notes", ""]
    for r in rows:
        if "." not in r["id"]:
            md.append(f"- **{r['id']}. {r['name']}** - status {r['status']}. {r['note']}".rstrip())
    with open(os.path.join(ROOT, "design", "01_skill_table.md"), "w", encoding="utf8") as f:
        f.write("\n".join(md) + "\n")
    return counts

if __name__ == "__main__":
    rows = build()
    counts = write(rows)
    print(len(rows), "entries;", json.dumps(counts))
