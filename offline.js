(()=>{'use strict';
const base=new URL('./',location.href);

// Keep offline caching available without displaying a persistent status banner.
if('serviceWorker' in navigator){
 navigator.serviceWorker.register(new URL('sw.js',base),{scope:base.pathname}).catch(()=>{});
}
})();
