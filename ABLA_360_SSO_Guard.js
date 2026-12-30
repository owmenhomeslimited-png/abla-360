(function(){
'use strict';
if(window.__ABLA360_SSO_GUARD__)return;
window.__ABLA360_SSO_GUARD__=true;
const file=(location.pathname.split('/').pop()||'').toLowerCase();
if(file==='abla_360_sign_in.html'||file==='abla_360_parent_portal.html'||file.startsWith('attendance-qr-test')||file==='qr-encryption-key-generator.html')return;
const URL='https://ffpxqqwtxfffmvmacweo.supabase.co';
const KEY='sb_publishable_-IpVH-u4tDWC9jxO4tcfww_UnvIl-og';
function goToSignIn(){
 const returnTo=location.pathname+location.search+location.hash;
 const target='./ABLA_360_Sign_In.html?returnTo='+encodeURIComponent(returnTo);
 if(!location.pathname.toLowerCase().endsWith('/abla_360_sign_in.html'))location.replace(target);
}
function start(){
 if(!window.supabase||typeof window.supabase.createClient!=='function')return;
 let client;
 try{client=window.supabase.createClient(URL,KEY);}catch(_){return;}
 window.abla360SsoClient=client;
 client.auth.getSession().then(({data,error})=>{
  if(error||!data?.session)goToSignIn();
 }).catch(goToSignIn);
 client.auth.onAuthStateChange((event,session)=>{
  if(event==='SIGNED_OUT'||!session)goToSignIn();
 });
}
if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',start,{once:true});else start();
})();