"""Static audit of every fetchData() call in js/pages/*.js against js/catalog.js.

Checks, per call:
  - flow key exists in FLOWS
  - every filter dimension exists in the flow's dims
  - every literal code exists in the flow's codes (REF_AREA checked against areas)
  - variables fed from pbtnGroup toggles are resolved to their option values and checked
  - multi-code dimensions left unpinned (silent duplicate-row bug) are flagged

With --live, additionally resolves every call to a concrete data URL (toggle defaults
AND each toggle option, state.country=DEU) and fetches it, flagging zero-row queries
(= charts that would render empty).

Usage:  python tools/audit_pages.py [--live] [pagefile ...]   (default: all js/pages/*.js)
"""
import json, re, sys, io, glob, os, time, csv as csvmod, urllib.request

sys.stdout = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")

src = open("js/catalog.js", encoding="utf-8").read()
FLOWS = json.loads(re.search(r"export const FLOWS = (\{.*?\});\n", src, re.S).group(1))

# Dims that are OK to leave unpinned even when multi-code
AUTO_DEFAULT = {"STATISTICAL_OPERATION"}          # sdmx.js pins 'OBS'
WILDCARD_OK = {"REF_AREA"}                        # wildcarding countries is the point


def balanced(text, start):
    """Return substring from text[start]=='(' to its matching ')'."""
    depth = 0
    for i in range(start, len(text)):
        c = text[i]
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
            if depth == 0:
                return text[start:i + 1]
    return None


def split_top(s, sep=","):
    """Split s on sep at bracket depth 0, respecting quotes."""
    out, cur, depth, q = [], "", 0, None
    for c in s:
        if q:
            cur += c
            if c == q:
                q = None
            continue
        if c in "'\"`":
            q = c
            cur += c
            continue
        if c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        if c == sep and depth == 0:
            out.append(cur)
            cur = ""
        else:
            cur += c
    if cur.strip():
        out.append(cur)
    return out


STR = re.compile(r"^['\"`]([^'\"`]*)['\"`]$")


def parse_value(v):
    """Return (kind, payload): ('lit', code) | ('arr', [elems]) | ('dyn', expr)."""
    v = v.strip()
    m = STR.match(v)
    if m:
        return ("lit", m.group(1))
    if v.startswith("["):
        elems = [parse_value(e) for e in split_top(v[1:-1])]
        return ("arr", elems)
    return ("dyn", v)


def pbtn_options(js):
    """Map pbtn key -> list of option values from pbtnGroup('key', [[v,label],...])."""
    opts = {}
    for m in re.finditer(r"pbtnGroup\(\s*['\"]([^'\"]+)['\"]\s*,", js):
        arr = balanced(js, js.index("(", m.start()))
        # option values = first element of each inner [v, label]
        vals = re.findall(r"\[\s*['\"]([^'\"]+)['\"]\s*,", arr)
        opts[m.group(1)] = vals
    return opts


def const_arrays(js):
    """Module/function-level `const X = ['a','b',...]` arrays of string literals."""
    out = {}
    for m in re.finditer(r"(?:const|let|var)\s+(\w+)\s*=\s*\[", js):
        arr = balanced(js, js.index("[", m.end() - 1))
        elems = split_top(arr[1:-1])
        lits = [STR.match(e.strip()) for e in elems]
        if elems and all(lits):
            out[m.group(1)] = [l.group(1) for l in lits]
    return out


def param_vars(fn_body):
    """Map local var name -> pbtn key for `const x = param('key', ...)`."""
    return {m.group(1): m.group(2)
            for m in re.finditer(r"(?:const|let|var)\s+(\w+)\s*=\s*param\(\s*['\"]([^'\"]+)['\"]", fn_body)}


def audit_file(path):
    js = open(path, encoding="utf-8").read()
    pbtns = pbtn_options(js)
    consts = const_arrays(js)
    issues, calls, combos = [], 0, []

    for m in re.finditer(r"fetchData\(", js):
        args_txt = balanced(js, m.end() - 1)
        line_no = js[:m.start()].count("\n") + 1
        loc = f"{os.path.basename(path)}:{line_no}"
        args = split_top(args_txt[1:-1])
        if not args:
            continue
        calls += 1
        fk = STR.match(args[0].strip())
        if not fk:
            issues.append(f"{loc}  dynamic flow key: {args[0].strip()!r} — check manually")
            continue
        fk = fk.group(1)
        if fk not in FLOWS:
            issues.append(f"{loc}  UNKNOWN FLOW '{fk}'")
            continue
        flow = FLOWS[fk]
        dims, codes, areas = flow["dims"], flow["codes"], set(flow["areas"])

        # resolve `const base = { ... }` object literals defined earlier in the file
        def obj_entries(body, near):
            entries = {}
            for entry in split_top(body):
                entry = entry.strip()
                if entry.startswith("..."):
                    ref = entry[3:].strip()
                    dm = None
                    for dmm in re.finditer(r"(?:const|let|var)\s+" + re.escape(ref) + r"\s*=\s*\{", js[:near]):
                        dm = dmm
                    if dm:
                        inner = balanced(js, js.index("{", dm.end() - 1))
                        entries.update(obj_entries(inner[1:-1], dm.start()))
                    else:
                        issues.append(f"{loc}  [{fk}] unresolvable spread `...{ref}` — verify manually")
                    continue
                if ":" not in entry:
                    continue
                k, v = entry.split(":", 1)
                entries[k.strip()] = parse_value(v)
            return entries

        filters = {}
        if len(args) > 1 and args[1].strip().startswith("{"):
            filters = obj_entries(args[1].strip()[1:-1], m.start())

        # context: variables set via param() in the ~40 lines before the call
        ctx = js[max(0, m.start() - 2500):m.start()]
        pvars = param_vars(ctx)

        def check_code(dim, kind, payload, note=""):
            if dim == "REF_AREA":
                valid = areas
            else:
                valid = set(codes.get(dim, {}))
            if kind == "lit":
                if payload not in valid:
                    issues.append(f"{loc}  [{fk}] {dim}: code '{payload}'{note} NOT in flow "
                                  f"(buildKey silently wildcards it!)")
            elif kind == "arr":
                for ek, ep in payload:
                    check_code(dim, ek, ep, note)
            elif kind == "dyn":
                expr = payload
                if expr in pvars and pvars[expr] in pbtns:
                    for v in pbtns[pvars[expr]]:
                        check_code(dim, "lit", v, f" (toggle {pvars[expr]})")
                elif re.match(r"param\(\s*['\"]([^'\"]+)['\"]", expr):
                    key = re.match(r"param\(\s*['\"]([^'\"]+)['\"]", expr).group(1)
                    for v in pbtns.get(key, []):
                        check_code(dim, "lit", v, f" (toggle {key})")
                elif expr in ("state.country",):
                    pass
                else:
                    issues.append(f"{loc}  [{fk}] {dim}: dynamic value `{expr}` — verify manually")

        for dim, (kind, payload) in filters.items():
            if dim not in dims:
                issues.append(f"{loc}  [{fk}] filter dim '{dim}' NOT a dimension of this flow "
                              f"(ignored by buildKey → wildcard!)")
                continue
            check_code(dim, kind, payload)

        # unpinned multi-code dims
        for dim in dims:
            if dim in filters or dim in WILDCARD_OK or dim in AUTO_DEFAULT:
                continue
            n = len(codes.get(dim, {}))
            if n > 1:
                issues.append(f"{loc}  [{fk}] UNPINNED multi-code dim {dim} ({n} codes) — "
                              f"duplicate rows per country")

        # ── resolve to concrete combos for --live ──
        start = "2010"
        if len(args) > 2:
            sm = re.search(r"start:\s*['\"](\d{4})['\"]", args[2])
            if sm:
                start = sm.group(1)

        def resolve(dim, kind, payload):
            """→ (list of codes | [] for wildcard | None unresolvable, toggle_options)"""
            if kind == "lit":
                return [payload], None
            if kind == "arr":
                out = []
                for ek, ep in payload:
                    r, _ = resolve(dim, ek, ep)
                    if r is None:
                        return None, None
                    out += r
                return out, None
            expr = payload
            if expr == "state.country":
                return ["DEU"], None
            key = None
            if expr in pvars and pvars[expr] in pbtns:
                key = pvars[expr]
            else:
                pm = re.match(r"param\(\s*['\"]([^'\"]+)['\"]", expr)
                if pm and pm.group(1) in pbtns:
                    key = pm.group(1)
            if key:
                return [pbtns[key][0]], pbtns[key]
            if expr in consts:
                return consts[expr], None
            return None, None

        combo, toggles, ok = {}, {}, True
        for dim, (kind, payload) in filters.items():
            if dim not in dims:
                continue
            r, opts = resolve(dim, kind, payload)
            if r is None:
                ok = False
                break
            combo[dim] = r
            if opts:
                toggles[dim] = opts
        if ok:
            combos.append((loc, fk, combo, toggles, start))
        else:
            combos.append((loc, fk, None, None, start))
    return calls, issues, combos


UA = {"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) eag-dashboard-audit"}
CACHE_FILE = os.path.join(os.path.dirname(__file__), ".live_cache.json")


def fetch_rows(url):
    """→ row count, or -status for HTTP errors, or None for network errors.
    Retries 429 with a long backoff (Cloudflare limiter)."""
    for attempt in range(6):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=90) as resp:
                txt = resp.read().decode("utf-8-sig")
            return sum(1 for r in csvmod.DictReader(io.StringIO(txt))
                       if (r.get("OBS_VALUE") or "").strip())
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return 0
            if e.code == 429 and attempt < 5:
                print(f"    …429, backing off 90 s (attempt {attempt + 1})", flush=True)
                time.sleep(90)
                continue
            return -e.code
        except Exception:
            if attempt < 5:
                time.sleep(10)
                continue
            return None


def live_check(all_combos):
    try:
        seen = json.load(open(CACHE_FILE, encoding="utf-8"))
    except Exception:
        seen = {}
    # only trust cached positives; retry empties/errors
    seen = {u: n for u, n in seen.items() if isinstance(n, int) and n > 0}
    skipped = 0
    print("\n== LIVE CHECK (zero-row queries flagged) ==")
    for loc, fk, combo, toggles, start in all_combos:
        if combo is None:
            skipped += 1
            print(f"  ?  {loc}  [{fk}]  unresolvable filters — check in browser")
            continue
        flow = FLOWS[fk]
        variants = [combo]
        for dim, opts in (toggles or {}).items():
            for o in opts[1:]:
                v = dict(combo)
                v[dim] = [o]
                variants.append(v)
        for v in variants:
            key = []
            for d in flow["dims"]:
                if d in v:
                    key.append("+".join(v[d]))
                elif d in AUTO_DEFAULT:
                    key.append("OBS" if "OBS" in flow["codes"].get(d, {}) else "")
                else:
                    cs = list(flow["codes"].get(d, {}))
                    key.append(cs[0] if len(cs) == 1 and d != "REF_AREA" else "")
            url = (f"https://sdmx.oecd.org/public/rest/data/OECD.EDU.IMEP,{flow['id']},{flow['version']}"
                   f"/{'.'.join(key)}?format=csvfilewithlabels&startPeriod={start}&endPeriod=2025")
            if url in seen:
                continue
            time.sleep(2.0)
            n = fetch_rows(url)
            seen[url] = n
            json.dump(seen, open(CACHE_FILE, "w", encoding="utf-8"))
            if not n or n < 0:
                tag = "EMPTY" if n == 0 else ("ERR" if n is None else f"HTTP {-n}")
                print(f"  ✗  {loc}  [{fk}]  {tag}  {url}")
    good = sum(1 for n in seen.values() if isinstance(n, int) and n > 0)
    bad = sum(1 for n in seen.values() if not n or n < 0)
    print(f"  {len(seen)} distinct queries: {good} with data, {bad} empty/error, {skipped} unresolvable")


argv = sys.argv[1:]
live = "--live" in argv
paths = [a for a in argv if a != "--live"] or sorted(glob.glob("js/pages/*.js"))
total_calls, total_issues, all_combos = 0, 0, []
for p in paths:
    calls, issues, combos = audit_file(p)
    total_calls += calls
    total_issues += len(issues)
    all_combos += combos
    status = "OK" if not issues else f"{len(issues)} issue(s)"
    print(f"\n== {p}  ({calls} fetchData calls) — {status}")
    for i in issues:
        print("  •", i)
print(f"\nTOTAL: {total_calls} calls, {total_issues} issues")
if live:
    live_check(all_combos)
