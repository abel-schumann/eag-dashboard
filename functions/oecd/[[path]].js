// Same-origin proxy for the OECD SDMX API (Cloudflare Pages Function).
//
// Why: the OECD API sits behind Cloudflare bot management. Cross-origin browser
// fetches carry no __cf_bm cookie (third-party cookie rules) and full Sec-Fetch
// bot signals, so they get an extremely small request budget and are then answered
// with 429s that carry no CORS headers — which the browser surfaces as opaque
// "Failed to fetch" errors after only a handful of requests. Routing through our
// own origin makes every response (including 429s) readable, sends a clean
// server-side request upstream, and lets Cloudflare's edge cache share successful
// responses across all visitors, drastically cutting upstream traffic.
//
// GET /oecd/<path>?<query>  →  https://sdmx.oecd.org/public/rest/<path>?<query>
// Only OECD education data/structure paths are allowed.

const UPSTREAM = 'https://sdmx.oecd.org/public/rest';
const ALLOWED = /^(data|dataflow)\/OECD\.EDU\./;

export async function onRequestGet({ request }) {
  const u = new URL(request.url);
  const path = u.pathname.replace(/^\/oecd\//, '');
  if (!ALLOWED.test(path)) {
    return new Response('Forbidden: only OECD education API paths are proxied.', { status: 403 });
  }

  const res = await fetch(`${UPSTREAM}/${path}${u.search}`, {
    headers: {
      'User-Agent': 'eag-dashboard-proxy/1.0 (Education at a Glance companion; contact via repo)',
      'Accept': request.headers.get('Accept') || 'application/vnd.sdmx.data+csv, text/csv, */*',
    },
    // Edge-cache successful upstream responses for a day (shared across visitors).
    // 429s/5xx are not cached: OECD sends no-store on errors and CF skips them.
    cf: { cacheEverything: true, cacheTtl: 86400 },
  });

  const headers = new Headers({
    'Content-Type': res.headers.get('Content-Type') || 'text/plain',
  });
  if (res.status === 200 || res.status === 404) {
    headers.set('Cache-Control', 'public, max-age=86400');   // browser cache too
  } else {
    headers.set('Cache-Control', 'no-store');
    const ra = res.headers.get('Retry-After');
    if (ra) headers.set('Retry-After', ra);
  }
  return new Response(res.body, { status: res.status, headers });
}
