'use strict';
// Obol service worker: offline support for the Flutter web build.
//
// It is served as sw.js, the same name the old React PWA used, so an
// installed copy of that app picks this up as an update: activation deletes
// the old Workbox caches and reloads its open windows into the new app.
//
// Strategy:
// - Files with a content hash in their name never change: cache first.
// - Everything else (index.html, flutter_bootstrap.js, icons, CanvasKit):
//   network first, falling back to the cache when offline.
// - The page posts the URLs it loaded, so the renderer variant this browser
//   uses is cached on the first visit without precaching all of them.

const CACHE = 'obol-v3';
const SHELL = ['./', 'index.html', 'flutter_bootstrap.js', 'manifest.json', 'favicon.png', 'icons/Icon-192.png'];
const HASHED = /\.[0-9a-f]{8}(\.[a-z0-9]+)?$/;

const scopeUrl = (path) => new URL(path, self.registration.scope).href;

async function precache() {
  const cache = await caches.open(CACHE);
  await cache.addAll(SHELL.map(scopeUrl));
  try {
    const manifest = await (await fetch(scopeUrl('precache_manifest.json'), { cache: 'no-cache' })).json();
    const hashed = manifest.entries.filter((e) => e.urlHashed).map((e) => scopeUrl(e.url));
    await cache.addAll(hashed);
  } catch (e) {
    console.warn('Obol: precache manifest unavailable', e);
  }
}

/** Drops hashed files from earlier deploys. */
async function pruneHashed() {
  try {
    const manifest = await (await fetch(scopeUrl('precache_manifest.json'), { cache: 'no-cache' })).json();
    const current = new Set(manifest.entries.map((e) => scopeUrl(e.url)));
    const cache = await caches.open(CACHE);
    for (const request of await cache.keys()) {
      if (HASHED.test(new URL(request.url).pathname) && !current.has(request.url)) await cache.delete(request);
    }
  } catch (e) {
    // Offline: prune next time.
  }
}

self.addEventListener('install', (event) => {
  event.waitUntil(precache().then(() => self.skipWaiting()));
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      const names = await caches.keys();
      const fromOldApp = names.some((n) => n.startsWith('workbox-'));
      await Promise.all(names.filter((n) => n !== CACHE).map((n) => caches.delete(n)));
      await self.clients.claim();
      await pruneHashed();
      if (fromOldApp) {
        for (const client of await self.clients.matchAll({ type: 'window' })) {
          if ('navigate' in client) client.navigate(client.url);
        }
      }
    })(),
  );
});

async function cacheFirst(request) {
  const cached = await caches.match(request);
  if (cached) return cached;
  const response = await fetch(request);
  if (response.ok) (await caches.open(CACHE)).put(request, response.clone());
  return response;
}

async function networkFirst(request) {
  try {
    const response = await fetch(request);
    if (response.ok) (await caches.open(CACHE)).put(request, response.clone());
    return response;
  } catch (e) {
    const cached = await caches.match(request, { ignoreSearch: true });
    if (cached) return cached;
    if (request.mode === 'navigate') {
      const shell = await caches.match(scopeUrl('index.html'));
      if (shell) return shell;
    }
    throw e;
  }
}

self.addEventListener('fetch', (event) => {
  const { request } = event;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== self.location.origin || !request.url.startsWith(self.registration.scope)) return;
  if (url.pathname.endsWith('/sw.js')) return;
  event.respondWith(HASHED.test(url.pathname) ? cacheFirst(request) : networkFirst(request));
});

// The page sends the URLs it loaded (renderer, fonts) once it has drawn.
self.addEventListener('message', (event) => {
  if (event.data?.type !== 'cache-urls') return;
  event.waitUntil(
    (async () => {
      const cache = await caches.open(CACHE);
      for (const href of event.data.urls) {
        if (!href.startsWith(self.registration.scope) || (await cache.match(href))) continue;
        try {
          const response = await fetch(href);
          if (response.ok) await cache.put(href, response);
        } catch (e) {
          // Try again next visit.
        }
      }
    })(),
  );
});
