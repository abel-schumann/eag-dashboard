"""Print a compact digest (dims + codes) for given flow keys from js/catalog.js."""
import json, re, sys, io

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
src = open("js/catalog.js", encoding="utf-8").read()
m = re.search(r"export const FLOWS = (\{.*?\});\n", src, re.S)
FLOWS = json.loads(m.group(1))

for key in sys.argv[1:]:
    f = FLOWS[key]
    print(f"\n## {key}  ({f['id']} v{f['version']})  — {f['name']}")
    print("dims:", ".".join(f["dims"]))
    print(f"areas({len(f['areas'])}): {' '.join(f['areas'][:8])} ...")
    for dim in f["dims"]:
        if dim == "REF_AREA":
            continue
        codes = f["codes"].get(dim, {})
        if len(codes) == 1:
            c, lbl = next(iter(codes.items()))
            print(f"  {dim}: [pinned] {c} = {lbl}")
        else:
            items = "; ".join(f"{c}={l}" for c, l in codes.items())
            if len(items) > 700:
                items = items[:700] + f" …(+{len(codes)} total)"
            print(f"  {dim} ({len(codes)}): {items}")
