window.birthdayAction = async function (action, key) {
  const ios = /iPhone|iPad|iPod/.test(navigator.userAgent) ||
    (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
  if (ios && !navigator.standalone && !matchMedia('(display-mode: standalone)').matches) {
    return action === 'permission' ? 'En iPhone o iPad con iOS 16.4 o posterior, abre Safari, toca Compartir y Añadir a pantalla de inicio. Abre el icono nuevo y activa el aviso.' : '';
  }
  if (!('serviceWorker' in navigator && 'PushManager' in window && 'Notification' in window)) {
    return action === 'permission' ? 'Este navegador no admite avisos web. Usa un navegador compatible y actualizado.' : '';
  }
  if (action === 'permission') {
    return (await Notification.requestPermission()) === 'granted'
      ? 'granted' : 'Permite las notificaciones del sitio en los ajustes del navegador.';
  }
  if (action !== 'disable' && Notification.permission !== 'granted') return '';
  // Separate scope avoids collisions with Flutter's application service worker.
  const scope = '/alerts/';
  let reg = await navigator.serviceWorker.getRegistration(scope);
  if (reg && new URL(reg.scope).pathname !== scope) reg = undefined;
  if (action === 'subscribe') {
    reg = await navigator.serviceWorker.register('/birthday-worker.js', {scope});
    for (let i=0; !reg.active && i<100; i++) await new Promise(r=>setTimeout(r,50));
  }
  if (!reg) return '';
  let sub = await reg.pushManager.getSubscription();
  if (action === 'disable') {
    if (sub) await sub.unsubscribe();
    return sub?.endpoint || '';
  }
  if (!sub && action === 'subscribe') {
    const raw = atob(key.replace(/-/g,'+').replace(/_/g,'/').padEnd(Math.ceil(key.length/4)*4,'='));
    sub = await reg.pushManager.subscribe({userVisibleOnly: true,
      applicationServerKey: Uint8Array.from(raw,c=>c.charCodeAt(0))});
  }
  return sub ? JSON.stringify(sub.toJSON()) : '';
};
