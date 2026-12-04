#!/usr/bin/env python3
import json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
errors = []

def load_json(path):
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)

type_chart = load_json(os.path.join(ROOT, "data/type_chart.json"))
moves = {}
for fn in os.listdir(os.path.join(ROOT, "data/moves")):
    if fn.endswith(".json"):
        m = load_json(os.path.join(ROOT, "data/moves", fn))
        moves[m["id"]] = m
        if m["type"] not in type_chart:
            errors.append(f"Move {m['id']} uses unknown type {m['type']}")

for fn in os.listdir(os.path.join(ROOT, "data/species")):
    if fn.endswith(".json"):
        s = load_json(os.path.join(ROOT, "data/species", fn))
        for t in s["types"]:
            if t not in type_chart:
                errors.append(f"Species {s['id']} uses unknown type {t}")
        for entry in s["learnset"]:
            if entry["moveId"] not in moves:
                errors.append(f"Species {s['id']} references missing move {entry['moveId']}")

def load_dir(name):
    folder = os.path.join(ROOT, "data", name)
    return {d["id"]: d for d in (load_json(os.path.join(folder, f)) for f in os.listdir(folder) if f.endswith(".json"))}

species, trainers, zones = load_dir("species"), load_dir("trainers"), load_dir("zones")
for s in species.values():
    target = s.get("evolution", {}).get("targetSpeciesId")
    if target and target not in species:
        errors.append(f"Species {s['id']} evolves into missing {target}")
for t in trainers.values():
    for m in t["team"]:
        if m["speciesId"] not in species:
            errors.append(f"Trainer {t['id']} uses missing species {m['speciesId']}")
for z in zones.values():
    errors += [f"Zone {z['id']} uses missing species {w}" for w in z["wild"] if w not in species]
    if z["trainer"] not in trainers:
        errors.append(f"Zone {z['id']} has missing trainer")
    for e in z["exits"].values():
        if e["to"] not in zones or e.get("requires", z["trainer"]) not in trainers:
            errors.append(f"Zone {z['id']} has a broken exit")

if errors:
    print("VALIDATION FAILED:")
    for e in errors:
        print(" -", e)
    sys.exit(1)
else:
    print(f"OK! Validated {len(moves)} moves and species data cleanly.")
