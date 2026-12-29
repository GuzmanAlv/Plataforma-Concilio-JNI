self.addEventListener('push', event => {
  event.waitUntil(self.registration.showNotification('Mañana hay cumpleaños', {
    body: 'Consulta los cumpleaños en Concilio JNI Dreamrs.',
    icon: '/icons/Icon-192.png', tag: 'jni-birthdays'
  }));
});
self.addEventListener('notificationclick', event => {
  event.notification.close();
  event.waitUntil(clients.openWindow('/dashboard'));
});
