// Run with node --test test/birthday_web_test.cjs
const {test} = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const script = fs.readFileSync('web/birthdays.js','utf8');

test('iPhone needs an installed web app before permission',async()=>{
  const ctx={navigator:{userAgent:'iPhone'},matchMedia:()=>({matches:false}),window:{}};
  vm.runInNewContext(script,ctx);
  assert.match(await ctx.window.birthdayAction('permission'),/pantalla de inicio/);
  assert.equal(await ctx.window.birthdayAction('status'),'');
});

test('subscription, restore and opt out in standalone mode',async()=>{
  let current, prompts=0;
  const Notification={permission:'default',requestPermission:async()=>{
    prompts++;return Notification.permission='granted';
  }};
  const endpoint='https://web.push.apple.com/test';
  const reg={scope:'https://test.invalid/alerts/',active:true,pushManager:{
    getSubscription:async()=>current,
    subscribe:async options=>{
      assert.equal(options.userVisibleOnly,true);
      return current={endpoint,toJSON:()=>({endpoint}),unsubscribe:async()=>{current=null;}};
    },
  }};
  const ctx={URL,atob,Notification,navigator:{userAgent:'iPhone',standalone:true,serviceWorker:{
    getRegistration:async()=>reg,register:async()=>reg,
  }},window:{PushManager:{},Notification}};
  vm.runInNewContext(script,ctx);
  const run=ctx.window.birthdayAction;
  assert.equal(await run('status'),'');
  assert.equal(prompts,0);
  assert.equal(await run('permission'),'granted');
  assert.equal(JSON.parse(await run('subscribe','AA')).endpoint,endpoint);
  assert.equal(JSON.parse(await run('status')).endpoint,endpoint);
  assert.equal(await run('disable'),endpoint);
  assert.equal(await run('status'),'');
  assert.equal(prompts,1);
});

test('push is visible, private and opens dashboard',async()=>{
  const handlers={};let title,route;
  vm.runInNewContext(fs.readFileSync('web/birthday-worker.js','utf8'),{
    self:{addEventListener:(k,h)=>handlers[k]=h,registration:{showNotification:t=>title=t}},
    clients:{openWindow:path=>route=path}
  });
  handlers.push({waitUntil(){}});
  assert.equal(title,'Mañana hay cumpleaños');
  handlers.notificationclick({waitUntil(){},notification:{close(){}}});
  assert.equal(route,'/dashboard');
});
