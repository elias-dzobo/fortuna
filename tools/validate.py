#!/usr/bin/env python3
"""Validate edgebench results and the model registry.

  python3 tools/validate.py                 # whole repo: results/**/*.json + models/*.yaml
  python3 tools/validate.py FILE.json ...   # just these records (schema + semantic checks)
  python3 tools/validate.py --self-test     # prove the validator rejects known-bad input

Exit 0 = nothing invalid. Pre-v1 records (schemaVersion != 1.0.0) are reported as
`legacy`, not failed. Records under a `superseded/` directory are known-broken builds:
schema-checked but never matched against the registry.
"""
import json, sys
from pathlib import Path
import jsonschema, yaml

ROOT = Path(__file__).resolve().parent.parent
SCHEMA = json.loads((ROOT / "schema/result.v1.json").read_text())
V1 = jsonschema.Draft202012Validator(SCHEMA)


def load_registry(models_yaml=None, artifacts_yaml=None):
    m = yaml.safe_load((models_yaml or ROOT / "models/models.yaml").read_text())["models"]
    a = yaml.safe_load((artifacts_yaml or ROOT / "models/artifacts.yaml").read_text())["artifacts"]
    return {x["id"]: x for x in m}, {x["id"]: x for x in a}


def check_registry(models, artifacts, root=ROOT):
    errs = []
    for aid, a in artifacts.items():
        if a.get("model") not in models:
            errs.append(f"artifact {aid}: model {a.get('model')!r} not in models.yaml")
        if a.get("provenance", {}).get("tier") != "gold":
            continue
        recipe = a["provenance"].get("recipe")
        if not recipe or not (root / recipe).is_file():
            errs.append(f"artifact {aid}: gold needs a recipe that exists on disk (got {recipe!r})")
        for part in ("file", "tokenizer"):
            for k in ("sha256", "size_bytes"):
                v = (a.get(part) or {}).get(k)
                if part == "file" or a.get(part):
                    if v is None or str(v).strip().upper() == "TODO":
                        errs.append(f"artifact {aid}: {part}.{k} is {v!r}")
        rev = models.get(a.get("model"), {}).get("source", {}).get("revision")
        if rev is None or str(rev).strip().upper() == "TODO":
            errs.append(f"artifact {aid}: source revision of model {a.get('model')} is {rev!r}")
    return errs


def semantic_errors(r):
    """Labels that the data forces must be present; omitting one hides a caveat."""
    errs, b = [], r["build"]
    rec = set(r["labels"])
    def need(cond, label, why, have=rec):
        if cond and label not in have:
            errs.append(f"label {label} missing: {why}")
    need(not b["weights_sha256_verified"], "sha_unverified", "weights_sha256_verified is false")
    need(b["provenance_tier"] == "community", "community_tier_artifact", "provenance_tier is community")
    need(b["build_type"] == "debug", "debug_build", "build_type is debug")
    for w in r["workloads"]:
        wl = set(w["labels"])
        need(w["generated_tokens"]["p50"] < 0.9 * w["max_new_tokens"], "output_length_short",
             f"{w['id']}: generated p50 {w['generated_tokens']['p50']} < 90% of {w['max_new_tokens']}", wl)
        ts = w["thermal_state_start"]
        need(ts not in (None, "nominal"), "throttled", f"{w['id']}: thermal_state_start is {ts}", wl)
        if not wl <= rec:
            errs.append(f"{w['id']}: workload labels {sorted(wl - rec)} missing from record labels")
    return errs


def check_record(path, artifacts=None):
    """Return ('valid'|'legacy'|'invalid', [messages])."""
    try:
        r = json.loads(Path(path).read_text())
    except Exception as e:
        return "invalid", [f"unreadable JSON: {e}"]
    ver = r.get("schemaVersion") if isinstance(r, dict) else None
    if ver is None:
        return "invalid", ["no schemaVersion"]
    errs = []
    legacy = ver != "1.0.0"
    if not legacy:
        errs += [f"{'/'.join(map(str, e.absolute_path)) or '<root>'}: {e.message[:120]}" for e in V1.iter_errors(r)]
        if not errs:
            errs += semantic_errors(r)
    if artifacts is not None and "superseded" not in Path(path).parts:
        b = r.get("build", {})
        a = artifacts.get(b.get("artifact_id"))
        if not a:
            errs.append(f"build.artifact_id {b.get('artifact_id')!r} not in artifacts.yaml")
        elif b.get("weights_sha256") != a["file"]["sha256"]:
            errs.append(f"weights_sha256 {str(b.get('weights_sha256'))[:12]}… != registry {str(a['file']['sha256'])[:12]}…")
    return ("invalid" if errs else "legacy" if legacy else "valid"), errs


def self_test():
    bad, msgs = check_record(ROOT / "tools/testdata/bad_record.json")
    assert bad == "invalid" and msgs, "bad_record.json must be invalid"
    ok, msgs = check_record(ROOT / "schema/examples/run3.v1.json")
    assert ok == "valid", f"example must validate: {msgs}"
    r = json.loads((ROOT / "schema/examples/run3.v1.json").read_text()); r["workloads"][0]["labels"] = []
    assert any("output_length_short" in e for e in semantic_errors(r)), "early stop without label must be caught"
    models, arts = load_registry()
    arts = {k: dict(v) for k, v in arts.items()}
    k = next(i for i, a in arts.items() if a.get("provenance", {}).get("tier") == "gold")
    arts[k]["file"] = {**arts[k]["file"], "sha256": "TODO"}
    assert any(k in e and "sha256" in e for e in check_registry(models, arts)), "TODO sha256 must be named"
    print("self-test ok")


def main(argv):
    if argv == ["--self-test"]:
        return self_test() or 0
    models, artifacts = load_registry()
    counts, failed = {"valid": 0, "legacy": 0, "invalid": 0}, []
    explicit = [Path(a) for a in argv]
    files = explicit or sorted((ROOT / "results").rglob("*.json"))
    for f in files:
        status, errs = check_record(f, None if explicit else artifacts)
        counts[status] += 1
        for e in errs:
            failed.append(f"{f}: {e}")
    if not explicit:
        failed += [f"registry: {e}" for e in check_registry(models, artifacts)]
    print("\n".join(failed))
    print(f"records: valid {counts['valid']}, legacy {counts['legacy']}, invalid {counts['invalid']}; "
          f"registry problems: {sum(f.startswith('registry:') for f in failed)}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
