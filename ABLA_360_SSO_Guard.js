(function(){
'use strict';
if(window.__ABLA360_SSO_GUARD__)return;
window.__ABLA360_SSO_GUARD__=true;
const file=(location.pathname.split('/').pop()||'').toLowerCase();
if(file==='abla_360_sign_in.html'||file==='abla_360_parent_portal.html'||file.startsWith('attendance-qr-test')||file==='qr-encryption-key-generator.html')return;
const SUPABASE_URL='https://ffpxqqwtxfffmvmacweo.supabase.co';
const KEY='sb_publishable_-IpVH-u4tDWC9jxO4tcfww_UnvIl-og';
const STORAGE_KEY='sb-ffpxqqwtxfffmvmacweo-auth-token';
let started=false,settled=false,client=null,timeoutId=null;
function showError(message){
 let box=document.getElementById('abla-sso-runtime-error');
 if(!box){box=document.createElement('div');box.id='abla-sso-runtime-error';box.setAttribute('role','alert');box.style.cssText='position:fixed;z-index:2147483000;left:12px;right:12px;top:12px;max-width:680px;margin:auto;padding:14px 16px;border:1px solid #e2a23a;border-radius:12px;background:#fff8e8;color:#53350b;box-shadow:0 8px 30px #0002;font:14px/1.45 system-ui';document.body.appendChild(box);}
 document.getElementById('abla-sso-dashboard-gate')?.remove();document.body.style.visibility='visible';
 box.textContent='ABLA 360 secure sign-in could not start: '+message+' Please refresh this page or return to the central sign-in page.';
}
function goToSignIn(){
 const returnTo=location.pathname+location.search+location.hash;
 const target=new URL('./ABLA_360_Sign_In.html',location.href);
 target.searchParams.set('returnTo',returnTo);
 if(!location.pathname.toLowerCase().endsWith('/abla_360_sign_in.html'))location.replace(target.href);
}
const IDLE_LIMIT_MS=15*60*1000;
const LAST_ACTIVITY_KEY='abla360_staff_last_activity';
let idleTimer=null,signingOut=false;
function signInPage(reason){
 const target=new URL('./ABLA_360_Sign_In.html',location.href);
 if(reason)target.searchParams.set('reason',reason);
 location.replace(target.href);
}
async function signOut(reason){
 if(signingOut)return;
 signingOut=true;
 if(idleTimer)clearTimeout(idleTimer);
 try{localStorage.removeItem(LAST_ACTIVITY_KEY);}catch(e){}
 try{if(client)await client.auth.signOut({scope:'local'});}catch(e){}
 signInPage(reason||'manual');
}
window.abla360SignOut=signOut;
function resetIdleTimer(){
 if(!client||!settled||signingOut)return;
 if(idleTimer)clearTimeout(idleTimer);
 try{localStorage.setItem(LAST_ACTIVITY_KEY,String(Date.now()));}catch(e){}
 idleTimer=setTimeout(()=>signOut('idle'),IDLE_LIMIT_MS);
}
window.addEventListener('storage',event=>{
 if(event.key===LAST_ACTIVITY_KEY&&event.newValue&&client&&settled&&!signingOut){
  if(idleTimer)clearTimeout(idleTimer);
  const age=Date.now()-Number(event.newValue);
  idleTimer=setTimeout(()=>signOut('idle'),Math.max(0,IDLE_LIMIT_MS-age));
 }
});
['pointerdown','keydown','touchstart','scroll','click'].forEach(type=>{
 document.addEventListener(type,resetIdleTimer,{passive:true,capture:true});
});
function settle(session){
 if(settled)return;settled=true;
 if(timeoutId)clearTimeout(timeoutId);
 if(!session){goToSignIn();return;}
 let lastActivity=0;
 try{lastActivity=Number(localStorage.getItem(LAST_ACTIVITY_KEY)||0);}catch(e){}
 if(lastActivity&&Date.now()-lastActivity>=IDLE_LIMIT_MS){signOut('idle');return;}
 window.dispatchEvent(new CustomEvent('abla360:sso-ready',{detail:{user:session.user}}));
 resetIdleTimer();
}
function start(){
 if(started)return;started=true;
 if(!window.supabase||typeof window.supabase.createClient!=='function'){showError('The authentication service library did not load.');return;}
 try{
  client=window.abla360SsoClient||window.supabase.createClient(SUPABASE_URL,KEY,{auth:{storageKey:STORAGE_KEY,persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}});
  window.abla360SsoClient=client;
  timeoutId=setTimeout(()=>{if(!settled)showError('The secure session check timed out after 15 seconds. Check your connection, then refresh.');},15000);
  const {data,error}=client.auth.onAuthStateChange((event,session)=>{
   if(event==='INITIAL_SESSION')settle(session||null);
  });
  if(error)throw error;
  window.abla360SsoSubscription=data.subscription;
  // Explicitly resolve the current session as a fallback. Some mobile browsers
  // may not deliver INITIAL_SESSION promptly after a cross-page redirect.
  client.auth.getSession().then(({data:sessionData,error:sessionError})=>{
   if(sessionError)throw sessionError;
   settle(sessionData?.session||null);
  }).catch(sessionError=>{
   if(!settled)showError('The secure session could not be read. '+(sessionError.message||''));
  });
 }catch(e){if(timeoutId)clearTimeout(timeoutId);showError('The authentication client could not be initialised. '+(e.message||''));}
}
function loadLibrary(){
 if(window.supabase&&typeof window.supabase.createClient==='function'){start();return;}
 const existing=document.querySelector('script[data-abla-supabase-loader]');
 if(existing){existing.addEventListener('load',start,{once:true});existing.addEventListener('error',()=>showError('The authentication service library did not load.'),{once:true});return;}
 const script=document.createElement('script');script.src='https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2';script.async=true;script.dataset.ablaSupabaseLoader='1';
 script.onload=start;script.onerror=()=>showError('The authentication service library did not load.');
 document.head.appendChild(script);
}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',loadLibrary,{once:true});else loadLibrary();
})();