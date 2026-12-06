// Service worker minimal : permet d'installer l'appli sur l'écran d'accueil.
// Rien n'est mis en cache : les données restent toujours à jour.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', e => e.waitUntil(self.clients.claim()));
self.addEventListener('fetch', () => {});
