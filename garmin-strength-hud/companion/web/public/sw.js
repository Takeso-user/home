const CACHE_NAME = "strength-hud-pwa-v2.10";
const ASSETS = [
  "/",
  "/styles.css?v=2.10",
  "/app.mjs?v=2.10",
  "/docs-i18n.mjs?v=2.6",
  "/importer.mjs",
  "/exercise-muscles.mjs",
  "/muscle-map.mjs",
  "/manifest.webmanifest",
  "/terms",
  "/privacy",
  "/support"
];

self.addEventListener("install", (event) => {
  self.skipWaiting();
  event.waitUntil(caches.open(CACHE_NAME).then((c) => c.addAll(ASSETS)));
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k)))
    ).then(() => self.clients.claim())
  );
});

self.addEventListener("fetch", (event) => {
  if (event.request.method !== "GET") return;
  const url = new URL(event.request.url);
  if (url.pathname.startsWith("/v1/") || url.pathname === "/health") {
    return;
  }
  // Cache-first for immutable exercise animation WebP assets (fast + offline-ready)
  if (url.pathname.startsWith("/media/exercises/")) {
    event.respondWith(
      caches.match(event.request).then((cached) => {
        if (cached) return cached;
        return fetch(event.request).then((res) => {
          if (res.ok) {
            const clone = res.clone();
            caches.open(CACHE_NAME).then((c) => c.put(event.request, clone));
          }
          return res;
        });
      })
    );
    return;
  }
  // Network-first so Railway updates apply immediately, falling back to cache offline
  event.respondWith(
    fetch(event.request)
      .then((res) => {
        if (res.ok) {
          const clone = res.clone();
          caches.open(CACHE_NAME).then((c) => c.put(event.request, clone));
        }
        return res;
      })
      .catch(() => caches.match(event.request))
  );
});
