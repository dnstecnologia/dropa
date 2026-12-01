// Dropa PWA Service Worker — Versioned per portal scope
const BUILD_ID = '__DROPA_BUILD_ID__';
const SCOPE_PATH = new URL(self.registration.scope).pathname;
const CACHE_PREFIX = 'dropa-cache-' + SCOPE_PATH;
const CACHE_NAME = CACHE_PREFIX + '-' + BUILD_ID;

const CORE_ASSETS = [
  './',
  './index.html',
  './manifest.json',
  './favicon.png',
  './icons/Icon-192.png',
  './icons/Icon-512.png',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    (async () => {
      try {
        const cache = await caches.open(CACHE_NAME);
        await Promise.allSettled(
          CORE_ASSETS.map((url) =>
            cache.add(new Request(url, { cache: 'reload' }))
          )
        );
      } catch (_) {}
      // Activate new Service Worker right away when first installed or on rebuild
      await self.skipWaiting();
    })()
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    (async () => {
      try {
        const keys = await caches.keys();
        const deletedAny = keys.some(
          (k) => k.startsWith(CACHE_PREFIX) && k !== CACHE_NAME
        );
        await Promise.all(
          keys
            .filter((k) => k.startsWith(CACHE_PREFIX) && k !== CACHE_NAME)
            .map((k) => caches.delete(k))
        );
        await self.clients.claim();
        if (deletedAny) {
          const allClients = await self.clients.matchAll({
            type: 'window',
            includeUncontrolled: true,
          });
          for (const client of allClients) {
            client.postMessage({
              type: 'DROPA_SW_UPDATED',
              buildId: BUILD_ID,
            });
          }
        }
      } catch (_) {}
    })()
  );
});

self.addEventListener('message', (event) => {
  if (!event.data) return;
  if (event.data.type === 'SKIP_WAITING') {
    self.skipWaiting();
  } else if (event.data.type === 'CLEAR_SCOPE_CACHE') {
    event.waitUntil(
      caches.keys().then((keys) =>
        Promise.all(
          keys
            .filter((k) => k.startsWith(CACHE_PREFIX))
            .map((k) => caches.delete(k))
        )
      )
    );
  }
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;

  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;
  if (!url.pathname.startsWith(SCOPE_PATH)) return;

  const relPath = url.pathname.slice(SCOPE_PATH.length);
  if (
    (SCOPE_PATH === '/' || SCOPE_PATH === '/oenigma/') &&
    /^(cliente|studio|admin)(\/|$)/.test(relPath)
  ) {
    return;
  }

  // Never cache sw.js or version.json so updates are detected immediately
  if (
    relPath === 'sw.js' ||
    relPath === 'version.json' ||
    relPath === 'flutter_service_worker.js'
  ) {
    event.respondWith(fetch(req, { cache: 'no-store' }));
    return;
  }

  const isCriticalShell =
    req.mode === 'navigate' ||
    relPath === '' ||
    relPath === 'index.html' ||
    relPath === '404.html' ||
    relPath === 'flutter_bootstrap.js' ||
    relPath === 'flutter.js' ||
    relPath === 'main.dart.js' ||
    relPath === 'manifest.json';

  if (isCriticalShell) {
    event.respondWith(
      (async () => {
        try {
          const fresh = await fetch(
            new Request(req, { cache: 'no-cache' })
          );
          if (fresh && fresh.ok && fresh.type === 'basic') {
            const cache = await caches.open(CACHE_NAME);
            cache.put(req, fresh.clone());
          }
          return fresh;
        } catch (_) {
          const cached = await caches.match(req);
          if (cached) return cached;
          if (req.mode === 'navigate') {
            return caches.match('./index.html');
          }
          throw _;
        }
      })()
    );
    return;
  }

  // Static assets, CanvasKit WASM, fonts, icons: Cache-first + background refresh
  event.respondWith(
    (async () => {
      const cache = await caches.open(CACHE_NAME);
      const cached = await cache.match(req);
      if (cached) return cached;
      const fresh = await fetch(req);
      if (fresh && fresh.ok && fresh.type === 'basic') {
        cache.put(req, fresh.clone());
      }
      return fresh;
    })()
  );
});
