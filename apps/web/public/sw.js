// Aucune invitation, requête privée ou image de billet dans le cache.
const cacheName="eventy-offline-31";
self.addEventListener("install",event=>event.waitUntil(caches.open(cacheName).then(cache=>cache.add("/offline.html"))));
self.addEventListener("activate",event=>event.waitUntil(self.clients.claim()));
self.addEventListener("fetch",event=>{
 const req=event.request;
 if(req.mode==="navigate"&&req.method==="GET"&&new URL(req.url).origin===self.location.origin){
 event.respondWith(fetch(req).catch(()=>caches.open(cacheName).then(cache=>cache.match("/offline.html"))))
 }
});
