const CACHE_VERSION='abla360-shell-v17';
const SUPABASE_CLIENT='https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2';
const SHELL=[
  './',
  './index.html',
  './ABLA_360_Central_Dashboard.html',
  './ABLA_360_Gate_Attendance.html',
  './ABLA_360_Attendance_Settings.html',
  './ABLA_360_Attendance_Discrepancy_Report.html',
  './ABLA_360_Daily_Teaching_Confirmation.html',
  './ABLA_360_School_Calendar.html',
  './ABLA_360_Academic_Calendar.html',
  './ABLA_360_Curriculum_Timetable_Manager.html',
  './ABLA_360_Academic_Performance_Report_Cards.html',
  './ABLA_360_Lesson_Planning_Centre.html',
  './ABLA_360_Staff_Communications.html',
  './ABLA_360_Staff_Management.html',
  './ABLA_360_Live_Desk_Manager.html',
  './ABLA_360_Invoices_Integrated_Fixed.html',
  './ABLA_360_Family_Statements_Integrated.html',
  './ABLA_360_Parent_Portal.html',
  './ABLA_360_Finance_Recording.html',
  './ABLA_360_Financial_Year_Setup.html',
  './ABLA_360_Finance_Control_Centre.html',
  './offline.js',
  './manifest.webmanifest',
  './parent-manifest.webmanifest',
  './icons/abla-192.svg',
  './icons/abla-512.svg'
];
self.addEventListener('install',event=>{
  event.waitUntil((async()=>{
    const cache=await caches.open(CACHE_VERSION);
    try{
      const library=await fetch(SUPABASE_CLIENT,{mode:'cors',cache:'reload'});
      if(library.ok) await cache.put(SUPABASE_CLIENT,library);
    }catch(_){}
    await Promise.all(SHELL.map(async path=>{
      try{
        const response=await fetch(path,{cache:'reload'});
        if(response.ok && response.type==='basic') await cache.put(path,response);
      }catch(_){}
    }));
    await self.skipWaiting();
  })());
});
self.addEventListener('activate',event=>{
  event.waitUntil((async()=>{
    const keys=await caches.keys();
    await Promise.all(keys.filter(key=>key.startsWith('abla360-')&&key!==CACHE_VERSION).map(key=>caches.delete(key)));
    await self.clients.claim();
  })());
});
self.addEventListener('fetch',event=>{
  const request=event.request;
  const url=new URL(request.url);
  if(request.method!=='GET') return;
  if(url.href===SUPABASE_CLIENT){
    event.respondWith((async()=>{
      const cache=await caches.open(CACHE_VERSION);
      try{
        const response=await fetch(request);
        if(response.ok) await cache.put(SUPABASE_CLIENT,response.clone());
        return response;
      }catch(_){
        return await cache.match(SUPABASE_CLIENT)||new Response('',{status:503});
      }
    })());
    return;
  }
  if(url.origin!==self.location.origin) return;
  if(url.pathname.includes('/rest/')||url.pathname.includes('/auth/')||url.pathname.includes('/storage/')||url.pathname.includes('/functions/')) return;
  event.respondWith((async()=>{
    const cache=await caches.open(CACHE_VERSION);
    try{
      const response=await fetch(request);
      if(response.ok&&response.type==='basic') await cache.put(request,response.clone());
      return response;
    }catch(_){
      const cached=await cache.match(request);
      if(cached) return cached;
      if(request.mode==='navigate'){
        const home=await cache.match(new URL('./index.html',self.location.href).href);
        if(home) return home;
        return new Response('ABLA 360 is offline. Open a page you have previously loaded.',{status:503,headers:{'Content-Type':'text/plain; charset=utf-8'}});
      }
      return new Response('',{status:503});
    }
  })());
});

// Parent PWA push display foundation. Server subscription/delivery is not activated yet.
// Lock-screen text and navigation are fixed locally; never trust payload text or deep links.
self.addEventListener('push',event=>{
  const parentPortal=new URL('./ABLA_360_Parent_Portal.html',self.registration.scope);
  let notificationTag='abla360-parent-update';
  try{
    const payload=event.data?.json();
    // A validated, non-visible tag lets retries replace the same announcement
    // without causing unrelated announcements to overwrite one another.
    if(payload?.category==='announcement'&&
       typeof payload.tag==='string'&&
       /^abla-announcement-[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(payload.tag)){
      notificationTag=payload.tag;
    }
  }catch(_){}
  event.waitUntil(self.registration.showNotification('ABLA 360',{
    body:'You have a new school update. Sign in to ABLA 360 Parent Portal to view it.',
    icon:new URL('./icons/abla-192.svg',self.registration.scope).href,
    badge:new URL('./icons/abla-192.svg',self.registration.scope).href,
    tag:notificationTag,
    data:{url:parentPortal.href},
    renotify:false
  }));
});
self.addEventListener('notificationclick',event=>{
  event.notification.close();
  const target=new URL('./ABLA_360_Parent_Portal.html',self.registration.scope);
  event.waitUntil((async()=>{
    const windows=await self.clients.matchAll({type:'window',includeUncontrolled:true});
    for(const client of windows){
      if(new URL(client.url).origin===target.origin&&new URL(client.url).pathname===target.pathname){
        await client.focus();
        if('navigate' in client)await client.navigate(target.href);
        return;
      }
    }
    if(self.clients.openWindow)await self.clients.openWindow(target.href);
  })());
});
