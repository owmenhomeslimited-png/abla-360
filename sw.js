const CACHE_VERSION='abla360-shell-v11';
const SUPABASE_CLIENT='https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2';
const SHELL=[
  './',
  './index.html',
  './ABLA_360_Central_Dashboard.html',
  './ABLA_360_Gate_Attendance.html',
  './ABLA_360_Daily_Teaching_Confirmation.html',
  './ABLA_360_School_Calendar.html',
  './ABLA_360_Academic_Calendar.html',
  './ABLA_360_Curriculum_Timetable_Manager.html',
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
  './manifest.webmanifest',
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
      const cached=await cache.match(SUPABASE_CLIENT);
      if(cached) return cached;
      return fetch(request);
    })());
    return;
  }
  if(url.origin!==self.location.origin) return;
  if(url.pathname.includes('/rest/')||url.pathname.includes('/auth/')||url.pathname.includes('/storage/')) return;
  if(request.mode==='navigate'){
    event.respondWith((async()=>{
      try{
        const response=await fetch(request);
        if(response.ok){
          const cache=await caches.open(CACHE_VERSION);
          await cache.put(request,response.clone());
        }
        return response;
      }catch(_){
        const cache=await caches.open(CACHE_VERSION);
        return await cache.match(request)||await cache.match(new URL('./index.html',self.location.href).href)||new Response('ABLA 360 is offline. Open a page you have previously loaded.',{status:503,headers:{'Content-Type':'text/plain; charset=utf-8'}});
      }
    })());
    return;
  }
  event.respondWith((async()=>{
    const cache=await caches.open(CACHE_VERSION);
    const cached=await cache.match(request);
    if(cached) return cached;
    try{
      const response=await fetch(request);
      if(response.ok&&response.type==='basic') await cache.put(request,response.clone());
      return response;
    }catch(_){return new Response('',{status:503});}
  })());
});