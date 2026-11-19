"""Paced, resumable validation of the queries enumerated by test_published_values.R.

Example: python tools/audit_live_queries.py --flows earn_distr vet_dist vet_share exp_staff exp_cur_cap mobile_origin
Raw responses and the audit report are local verification artifacts, never derived data.
"""
import argparse
import csv
import hashlib
import io
import json
import math
from pathlib import Path
import time
import urllib.error
import urllib.request
from urllib.parse import urlsplit, urlunsplit, parse_qs, urlencode
from collections import defaultdict


APP = Path(__file__).resolve().parents[1]


def active_catalog_path():
    """The catalog of the published generation, as R/catalog_runtime.R resolves it;
    the bundled data/catalog.json only before any generation has been published."""
    pointer = APP / 'data/snapshot/active.json'
    if pointer.exists():
        generation = json.loads(pointer.read_text(encoding='utf-8')).get('generation', '')
        if not generation.startswith('generation-') or '/' in generation or '\\' in generation:
            raise ValueError(f'Invalid snapshot generation pointer: {generation!r}')
        path = APP / 'data/snapshot' / generation / 'catalog.json'
        if path.exists():
            return path
    return APP / 'data/catalog.json'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--queries', type=Path, default=Path('query-audit.json'))
    parser.add_argument('--catalog', type=Path, default=None,
                        help='catalog the queries were built from (default: the active generation)')
    parser.add_argument('--flows', nargs='*')
    parser.add_argument('--batch', action='store_true', help='Fetch one superset per dataflow, then validate every exact query by filtering rows')
    parser.add_argument('--output', type=Path, default=Path('live-query-audit'))
    args = parser.parse_args()
    args.output.mkdir(exist_ok=True)
    queries = json.loads(args.queries.read_text(encoding='utf-8'))
    if args.flows:
        queries = [q for q in queries if q['flow'] in args.flows]
    batches = defaultdict(list)
    for query in queries:
        batches[query['flow'] if args.batch else query['url']].append(query)
    catalog_path = args.catalog or active_catalog_path()
    catalog = json.loads(catalog_path.read_text(encoding='utf-8'))
    results = []
    for i, members in enumerate(batches.values()):
        query = members[0]
        url = query['url']
        flow = catalog['FLOWS'][query['flow']]
        dims = flow['dims']
        # The dataflow reference in the URL path is AGENCY,ID,VERSION.
        versions = {urlsplit(q['url']).path.rsplit('/', 2)[1].split(',')[-1] for q in members}
        if versions != {flow['version']}:
            raise ValueError(f"{query['flow']}: queries use version(s) {sorted(versions)} but "
                             f"{catalog_path} has {flow['version']}; pass the matching --catalog")
        keys = [urlsplit(q['url']).path.rsplit('/', 1)[1].split('.') for q in members]
        if any(len(key) != len(dims) for key in keys):
            raise ValueError('Query dimension order does not match current metadata')
        if args.batch:
            parts = []
            for j in range(len(dims)):
                parts.append('' if any(not key[j] for key in keys) else
                             '+'.join(sorted({code for key in keys for code in key[j].split('+')})))
            parsed = urlsplit(url)
            params = parse_qs(parsed.query)
            params['startPeriod'] = [min(parse_qs(urlsplit(q['url']).query)['startPeriod'][0] for q in members)]
            params['endPeriod'] = [max(parse_qs(urlsplit(q['url']).query)['endPeriod'][0] for q in members)]
            url = urlunsplit((parsed.scheme, parsed.netloc, parsed.path.rsplit('/', 1)[0] + '/' + '.'.join(parts),
                             urlencode(params, doseq=True), ''))
        cache = args.output / (hashlib.sha256(url.encode()).hexdigest() + '.csv')
        if cache.exists():
            body = cache.read_text(encoding='utf-8-sig')
        else:
            for attempt in range(4):
                try:
                    request = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
                    with urllib.request.urlopen(request, timeout=120) as response:
                        body = response.read().decode('utf-8-sig')
                    cache.write_text(body, encoding='utf-8')
                    break
                except urllib.error.HTTPError as error:
                    if error.code == 404:
                        body = ''
                        cache.write_text(body, encoding='utf-8')
                        break
                    if error.code not in (429, 500, 502, 503, 504) or attempt == 3:
                        raise
                    print('OECD cooldown: 90 seconds', flush=True)
                    time.sleep(90)
            time.sleep(2.2)
        rows = list(csv.DictReader(io.StringIO(body)))
        for member, key in zip(members, keys):
            params = parse_qs(urlsplit(member['url']).query)
            start, end = params['startPeriod'][0], params['endPeriod'][0]
            choices = [(dim, set(part.split('+'))) for dim, part in zip(dims, key) if part]
            subset = [row for row in rows if
                      all(row.get(dim) in codes for dim, codes in choices) and
                      start <= row.get('TIME_PERIOD', row.get('REF_PERIOD', '')) <= end]
            finite = 0
            for row in subset:
                try:
                    finite += math.isfinite(float(row.get('OBS_VALUE', '')))
                except ValueError:
                    pass
            results.append(dict(member, rows=len(subset), numeric_observations=finite,
                           status='ok' if finite else 'no_observations', raw_file=cache.name, source_url=url))
        (args.output / 'report.json').write_text(json.dumps(results, indent=2), encoding='utf-8')
        print(f"{i+1}/{len(batches)} {query['flow']}: checked {len(members)} queries against {len(rows)} source rows", flush=True)
    missing = [q for q in results if q['status'] != 'ok']
    print(f'Completed: {len(results)} queries; {len(missing)} have no observations')
    raise SystemExit(1 if missing else 0)


if __name__ == '__main__':
    main()
