// Cloudflare Pages middleware — simple password gate for the whole site.
//
// Every request must carry HTTP Basic Auth with the password below (any username).
// Browsers show their native login prompt on first visit and remember the
// credentials for the session. This runs at the edge before any asset is served,
// so the content itself is protected (not just hidden behind a client-side screen).
//
// Note: this is a lightweight shared-password gate, not real user management —
// the password sits in this file in plain text, which is fine for keeping a
// preview deployment semi-private, and nothing more.

const PASSWORD = 'eag-dashboard';

export async function onRequest(context) {
  const auth = context.request.headers.get('Authorization') || '';

  if (auth.startsWith('Basic ')) {
    try {
      const decoded = atob(auth.slice(6).trim());
      const password = decoded.slice(decoded.indexOf(':') + 1);
      if (password === PASSWORD) {
        return context.next();
      }
    } catch { /* malformed header — fall through to the 401 */ }
  }

  return new Response('Authentication required.', {
    status: 401,
    headers: {
      'WWW-Authenticate': 'Basic realm="EAG Dashboard", charset="UTF-8"',
      'Cache-Control': 'no-store',
    },
  });
}
