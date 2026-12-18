const assert=require('assert');
const handlers={},sent=[],store={};
global.Pebble={addEventListener:(name,fn)=>{handlers[name]=fn;},sendAppMessage:(message,ok)=>{sent.push(message);if(ok)ok();},vibrate:()=>{},openURL:()=>{}};
global.localStorage={getItem:key=>store[key]||null,setItem:(key,value)=>{store[key]=value;}};
const schedule='<dl><dd><div class="time"><em>12:00</em></div><ul class="reset"><li><b><img src="/files/team/aichi/emblem.png">A愛知</b><div class="game"><span>2</span></div></li><li><b><img src="/files/team/himeji/emblem.png">姫路</b><div class="game"><span>1</span></div></li></ul><a href="/match/detail/37521/"></a></dd></dl>';
const detail='<article><div class="heading"><div class="match live"><div class="home"><b><img src="/files/team/aichi/emblem.png">A愛知</b></div><div class="away"><b><img src="/files/team/himeji/emblem.png">姫路</b></div><div class="score"><strong>2</strong><strong>1</strong><ul><li>25-20</li><li>22-25</li><li>25-18</li><li>18-15</li></ul></div></div></div></article>';
global.XMLHttpRequest=function(){this.open=(method,url)=>{this.url=url;};this.setRequestHeader=()=>{};this.send=()=>setTimeout(()=>{this.status=200;this.responseText=this.url.indexOf('/match/detail/')>=0?detail:schedule;this.readyState=4;this.onreadystatechange();},0);};
require('../src/pkjs/index');handlers.ready();
setTimeout(()=>{const score=sent.find(message=>message.TYPE===2);assert(score);assert.strictEqual(score.MATCH_ID,'37521');assert.strictEqual(score.HOME,'AICHI');assert.strictEqual(score.ACTIVE_SET,4);assert.strictEqual(score.P4H,18);assert.strictEqual(score.P5H,-1);console.log('PebbleKit JS schedule/detail checks passed');},40);
