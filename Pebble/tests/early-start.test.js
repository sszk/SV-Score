const assert=require('assert');
const handlers={},sent=[],store={};
let detailRequest=null;
const schedule='<dl><dd><div class="time"><em>18:35</em></div><ul class="reset"><li><b><img src="/files/team/himeji/emblem.png">姫路</b></li><li><b><img src="/files/team/gunma/emblem.png">群馬</b></li></ul><a href="/match/detail/51515/"></a></dd></dl>';
const detail='<article><div class="heading"><div class="match pre"><div class="home"><b><img src="/files/team/himeji/emblem.png">姫路</b></div><div class="away"><b><img src="/files/team/gunma/emblem.png">群馬</b></div><div class="date"><em>2026.12.18</em><b>18:35</b></div></div></div></article>';
global.Pebble={addEventListener:(name,fn)=>{handlers[name]=fn;},sendAppMessage:(message,ok)=>{sent.push(message);if(ok)ok();},vibrate:()=>{},openURL:()=>{}};
global.localStorage={getItem:key=>store[key]||null,setItem:(key,value)=>{store[key]=value;}};
global.XMLHttpRequest=function(){this.open=(method,url)=>{this.url=url;};this.setRequestHeader=()=>{};this.send=()=>{if(this.url.indexOf('/match/detail/')>=0){detailRequest=this;return;}setTimeout(()=>{this.status=200;this.responseText=this.url.indexOf('/match/sv/men/')>=0?'<dl></dl>':schedule;this.readyState=4;this.onreadystatechange();},0);};};
require('../src/pkjs/index');
handlers.ready();
setTimeout(()=>{
  assert(detailRequest,'the detailed match request should start');
  const early=sent.find(message=>message.TYPE===2&&message.STATUS==='Scheduled');
  assert(early,'scheduled match summary should reach the watch before details load');
  assert.strictEqual(early.START,'18:35');
  detailRequest.status=200;detailRequest.responseText=detail;detailRequest.readyState=4;detailRequest.onreadystatechange();
  console.log('Early scheduled start display passed');
},30);
