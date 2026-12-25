(()=>{'use strict';
const base=new URL('./',location.href);
const bar=document.createElement('div');
bar.id='abla360-connection-status';
bar.setAttribute('role','status');
bar.setAttribute('aria-live','polite');
bar.style.cssText='position:fixed;left:10px;right:10px;bottom:10px;z-index:100000;padding:10px 14px;border-radius:10px;background:#16803c;color:#fff;font:700 13px system-ui,Arial;box-shadow:0 3px 14px #0003;text-align:center';
function status(){
 const online=navigator.onLine;
 bar.textContent=online?'● ABLA 360 · ONLINE':'● ABLA 360 · OFFLINE — cached pages only; reconnect before saving or recording school data';
 bar.style.background=online?'#16803c':'#805d0b';
 bar.style.color='#fff';
}
function mount(){
 if(!document.body){return;}
 if(!document.getElementById(bar.id)){document.body.appendChild(bar);}
 status();
}
window.addEventListener('online',status);
window.addEventListener('offline',status);
if(document.readyState==='loading'){document.addEventListener('DOMContentLoaded',mount,{once:true});}else{mount();}
if('serviceWorker' in navigator){
 navigator.serviceWorker.register(new URL('sw.js',base),{scope:base.pathname}).catch(()=>{});
}
})();