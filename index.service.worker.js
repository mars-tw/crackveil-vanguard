'use strict';

// Retire only the former game's offline cache. Save data lives in IndexedDB.
self.addEventListener('install', event => event.waitUntil(self.skipWaiting()));
self.addEventListener('activate', event => {
  event.waitUntil((async () => {
    const scope = new URL(self.registration.scope);
    await self.clients.claim();
    try {
      const keys = await caches.keys();
      await Promise.all(keys.filter(k => k.startsWith('Crackveil Vangua-sw-cache-'))
        .map(k => caches.delete(k)));
    } finally {
      const pages = await self.clients.matchAll({type:'window'});
      await self.registration.unregister();
      await Promise.allSettled(pages.map(page => {
        const url = new URL(page.url);
        const relative = url.href.split(/[?#]/)[0].slice(scope.href.length);
        if (url.href.startsWith(scope.href) && ['', 'index.html', 'index.offline.html'].includes(relative)) {
          return page.navigate(scope.href);
        }
      }));
    }
  })());
});

