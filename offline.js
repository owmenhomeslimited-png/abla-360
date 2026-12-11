(()=>{'use strict';
if(!('serviceWorker' in navigator)) return;
const base=new URL('./',location.href);
const bar=document.createElement('div');
bar.id='abla360-connection-status';
bar.setAttribute('role','status');
bar.style.cssText='position:fixed;left:10px;right:10px;bottom:10px;z-index:100000;padding:9px 13px;border-radius:10px;background:#10243a;color:#fff;font:600 13px system-ui,Arial;box-shadow:0 3px 14px #0003;text-align:center';
function status(){
 const online=navigator.onLine;
 bar.textContent=online?'ABLA 360 · Online':'ABLA 360 · Offline — cached pages available; changes need connection unless marked as saved offline';
 bar.style.background=online?'#16803c':'#805d0b';
}
window.addEventListener('online',status);
window.addEventListener('offline',status);
window.addEventListener('DOMContentLoaded',()=>{
 document.body.appendChild(bar);status();
 navigator.serviceWorker.register(new URL('sw.js',base),{scope:base.pathname}).catch(()=>{bar.textContent='ABLA 360 · Offline support could not start on this visit';});
});
})();