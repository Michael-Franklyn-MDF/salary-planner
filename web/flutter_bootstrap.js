{{flutter_js}}
{{flutter_build_config}}

// Flutter's own service worker is deprecated; Obol registers sw.js instead.
_flutter.loader.load();

if ('serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    navigator.serviceWorker
      .register(new URL('sw.js', document.baseURI), { scope: new URL('./', document.baseURI).pathname })
      .catch((e) => console.warn('Obol: service worker registration failed', e));
  });
  // Once the app has drawn, ask the worker to keep what this browser loaded
  // (the renderer variant and fonts) so the next visit works offline.
  window.addEventListener('flutter-first-frame', () => {
    navigator.serviceWorker.ready.then((registration) => {
      const urls = performance.getEntriesByType('resource').map((e) => e.name);
      registration.active?.postMessage({ type: 'cache-urls', urls });
    });
  });
}
