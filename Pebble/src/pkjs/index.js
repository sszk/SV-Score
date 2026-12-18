var Parser=require('./dom').SVParser;
var ROOT='https://www.svleague.jp/';
var BUILD_VERSION='1.0.28';
var defaults={favorites:['himeji'],interval:30,vibrate:true};
function settings(){try{return JSON.parse(localStorage.getItem('settings'))||defaults;}catch(e){return defaults;}}
var cfg=settings(), selected=localStorage.getItem('match')||'', scheduleReady=false, request=0, activeRequest=0, lastRequest=0, retryUntil=0, errorDelay=30, blocked=false, xhr=null, lastData=null, lastSchedule=[], seen={}, firstData=true;
function sendError(id,msg){var d={TYPE:3,REQUEST_ID:id,ERROR:msg}; Pebble.sendAppMessage(d,function(){},function(){});}
function get(url,done,fail){
  var x=new XMLHttpRequest(), finished=false, guard=setTimeout(function(){if(finished)return;finished=true;if(xhr===x)xhr=null;try{x.abort();}catch(e){}fail('Timeout');},25000);xhr=x;
  x.onreadystatechange=function(){if(x.readyState!==4||finished)return;finished=true;clearTimeout(guard);if(xhr===x)xhr=null;if(x.status>=200&&x.status<300)done(x.responseText,x);else fail('HTTP '+x.status,x);};
  x.onerror=function(){if(!finished){finished=true;clearTimeout(guard);if(xhr===x)xhr=null;fail('Network error',x);}};
  x.open('GET',url,true);x.setRequestHeader('Accept','text/html');x.send();return x;
}
function japanDate(){var d=new Date(Date.now()+9*3600000);return {y:d.getUTCFullYear(),m:d.getUTCMonth()+1,d:d.getUTCDate()};}
function matchID(href){var m=href.match(/^\/match\/detail\/([0-9]{1,12})\/?/);return m&&m[1];}
function teamFrom(n){var img=Parser.first(n,'img'),src=Parser.attr(img,'src'),m=src.match(/\/team\/([^/]+)\//);return {id:m?m[1]:Parser.textOf(n),name:Parser.textOf(n)};}
function scheduleLeague(league,date,cb){
 var url=ROOT+'match/sv/'+league+'/?s='+(date.m>=7?date.y:date.y-1)+'&y='+date.y+'&m='+date.m+'&d='+date.d+'&mode=ajax';
 get(url,function(html){try{var doc=Parser.parseHTML(html),rows=Parser.all(doc,'dd'),list=[];
  for(var i=0;i<rows.length;i++){var anchors=Parser.all(rows[i],'a'),a=null,id=null;for(var ai=0;ai<anchors.length;ai++){id=matchID(Parser.attr(anchors[ai],'href'));if(id){a=anchors[ai];break;}}if(!a)continue;
   var ul=Parser.first(rows[i],'ul','reset'),sides=ul?Parser.children(ul,'li'):[];if(sides.length<2)continue;
   var time=Parser.textOf(Parser.first(rows[i],'em')),statusText=Parser.textOf(rows[i]),sets=[];
   for(var si=0;si<2;si++){var game=Parser.first(sides[si],null,'game'),spans=game?Parser.all(game,'span'):[];sets.push(spans.length?parseInt(Parser.textOf(spans[spans.length-1]),10):0);}
   var status=statusText.indexOf('延期')>=0?'Postponed':statusText.indexOf('中止')>=0?'Cancelled':statusText.indexOf('試合終了')>=0||Math.max(sets[0],sets[1])===3?'Finished':Parser.first(rows[i],null,'live')?'Live':statusText.indexOf('LIVE')>=0?'Live':time?'Scheduled':'Unknown';
   list.push({id:id,home:teamFrom(sides[0]),away:teamFrom(sides[1]),status:status,time:time});
  }cb(null,list);
 }catch(e){cb(e);}},function(e,res){cb(new Error(e),null,res);});
}
function chooseSchedule(all){if(selected){for(var i=0;i<all.length;i++)if(all[i].id===selected)return all[i];}
 for(var f=0;f<cfg.favorites.length;f++)for(i=0;i<all.length;i++)if(all[i].home.id===cfg.favorites[f]||all[i].away.id===cfg.favorites[f])if(all[i].status==='Live')return all[i];
 for(f=0;f<cfg.favorites.length;f++)for(i=0;i<all.length;i++)if(all[i].home.id===cfg.favorites[f]||all[i].away.id===cfg.favorites[f])return all[i];
 for(i=0;i<all.length;i++)if(all[i].status==='Live')return all[i];return all[0]||null;
}
var shortNames={himeji:'HIMEJI',aichi:'AICHI',denso:'DENSO',saga:'SAGA',okayama:'OKAYAMA',osaka:'OSAKA',kurobe:'KUROBE',gunma:'GUNMA',toray:'TORAY',nec:'NEC',saitama:'SAITAMA',hitachi:'HITACHI',victorina:'HIMEJI'};
function displayName(t){if(shortNames[t.id.toLowerCase()])return shortNames[t.id.toLowerCase()];var ascii=t.id.replace(/[^A-Za-z0-9]/g,'');return ascii?ascii.toUpperCase().slice(0,9):t.name.replace(/[^\x00-\x7F]/g,'').slice(0,9)||'TEAM';}
function upcomingFavorite(done){get(ROOT,function(html){try{done(null,Parser.parseUpcoming(html,cfg.favorites,Date.now()));}catch(e){done(e);}},function(e,res){done(new Error(e),null,res);});}
function getSchedule(id,done){var d=japanDate();scheduleLeague('women',d,function(err,w,res){if(err){done(err,null,null,res);return;}scheduleLeague('men',d,function(e,m,resp){if(e){done(e,null,null,resp);return;}var all=w.concat(m),chosen=(id&&all.filter(function(x){return x.id===id;})[0])||chooseSchedule(all);if(chosen){lastSchedule=all.slice();done(null,chosen,all);return;}upcomingFavorite(function(error,next,response){if(error){done(error,null,all,response);return;}if(next&&next.start){var nd=new Date(next.start+9*3600000);if(nd.getUTCFullYear()===d.y&&nd.getUTCMonth()+1===d.m&&nd.getUTCDate()===d.d)all.push(next);}lastSchedule=all.slice();done(null,next,all);});});});}
function notify(oldData,newData){if(firstData){firstData=false;return;}if(!cfg.vibrate||!newData.favorite)return;
 var previous=oldData?oldData.sets[0]+oldData.sets[1]:0, current=newData.sets[0]+newData.sets[1], key=newData.id+':'+current+':'+newData.status;
 if(seen[key])return;if(current>previous&&current>0||newData.status==='Finished'&&oldData&&oldData.status!=='Finished'){seen[key]=true;Pebble.vibrate('short');}}
function jstTime(){var d=new Date(Date.now()+9*3600000),h=('0'+d.getUTCHours()).slice(-2),m=('0'+d.getUTCMinutes()).slice(-2);return h+':'+m;}
function pack(match,id){var d={TYPE:2,REQUEST_ID:id,MATCH_ID:match.id,HOME:displayName(match.home),AWAY:displayName(match.away),STATUS:match.status,SETS_HOME:match.sets[0],SETS_AWAY:match.sets[1],UPDATED:match.updatedAt||jstTime(),ACTIVE_SET:match.active||0,START:match.start||''};
 for(var i=0;i<5;i++){d['P'+(i+1)+'H']=match.points[i]?match.points[i][0]:-1;d['P'+(i+1)+'A']=match.points[i]?match.points[i][1]:-1;}
 return d;}
function replayLastData(id){if(!lastData)return false;Pebble.sendAppMessage(pack(lastData,id),function(){},function(){});return true;}
function failRequest(id,msg,res){var wait=0;if(res&&res.getResponseHeader){var ra=res.getResponseHeader('Retry-After');if(ra){wait=parseInt(ra,10)*1000||Date.parse(ra)-Date.now();if(wait>0)retryUntil=Date.now()+wait;}}
 if(msg==='HTTP 403'||msg==='HTTP 429'){blocked=true;if(!retryUntil)retryUntil=Date.now()+3600000;}
 else if(!wait){retryUntil=Date.now()+errorDelay*1000;errorDelay=Math.min(300,errorDelay*2);}
 sendError(id,blocked?'Paused (HTTP limit)':msg||'Network error');}
function refresh(manual,watchID){var now=Date.now(),id=watchID||++request;if(xhr){if(!replayLastData(id))sendError(id,'Update in progress');return;}if(blocked&&!manual){if(!replayLastData(id))sendError(id,'Paused (HTTP limit)');return;}if(!manual&&lastData&&['Finished','Postponed','Cancelled'].indexOf(lastData.status)>=0){replayLastData(id);return;}if(blocked&&manual&&now<retryUntil){sendError(id,'Retry-After');return;}if(manual){blocked=false;}
 request=Math.max(request,id);activeRequest=id;var interval=lastData&&lastData.status==='Scheduled'?300000:Math.max(30000,(cfg.interval||30)*1000);if(now-lastRequest<interval){if(manual)sendError(id,'Wait before updating');else if(!replayLastData(id))sendError(id,'Update pending');return;}if(now<retryUntil){if(manual)sendError(id,'Retry-After');else if(!replayLastData(id))sendError(id,'Retry-After');return;}lastRequest=now;
 if(!scheduleReady){getSchedule(selected,function(err,m,list,res){if(id!==activeRequest)return;if(err){failRequest(id,err.message,res);return;}if(!m){sendError(id,'No matches today');return;}selected=m.id;scheduleReady=true;localStorage.setItem('match',selected);fetchDetail(m.id,id,m);});}
 else fetchDetail(selected,id,null);
}
function fetchDetail(id,reqId,summary){var url=ROOT+'match/detail/'+id+'/?tab=live';xhr=get(url,function(html,res){if(reqId!==activeRequest)return;try{var data=Parser.parseDetail(html,id);if(summary&&summary.time)data.start=summary.time;data.favorite=cfg.favorites.indexOf(data.home.id)>=0||cfg.favorites.indexOf(data.away.id)>=0;data.updatedAt=jstTime();notify(lastData,data);lastData=data;errorDelay=30;retryUntil=0;localStorage.setItem('score',JSON.stringify(data));Pebble.sendAppMessage(pack(data,reqId),function(){},function(){sendError(reqId,'Watch unavailable');});}catch(e){sendError(reqId,'Page format changed');}},function(msg,res){if(reqId!==activeRequest)return;failRequest(reqId,msg,res);});}
function showList(id){if(xhr){sendError(id,'Update in progress');return;}activeRequest=id;getSchedule('',function(err,m,list,res){if(id!==activeRequest)return;if(err){failRequest(id,err.message,res);return;}var names=[];for(var i=0;i<list.length&&i<5;i++)names.push(list[i].id+'~'+displayName(list[i].home)+'~'+displayName(list[i].away));Pebble.sendAppMessage({TYPE:4,REQUEST_ID:id,LIST:names.join(';')},function(){},function(){});});}
function selectionAllowed(id){var interval=lastData&&lastData.status==='Scheduled'?300000:Math.max(30000,(cfg.interval||30)*1000);if(xhr){sendError(id,'Update in progress');return false;}if(Date.now()-lastRequest<interval){sendError(id,'Wait before updating');return false;}return true;}
function selectMatch(id,matchID){if(!selectionAllowed(id))return;selected=String(matchID);scheduleReady=true;localStorage.setItem('match',selected);lastData=null;firstData=true;refresh(true,id);}
function moveMatch(id,delta){if(lastSchedule.length===1&&lastSchedule[0].id===selected&&replayLastData(id))return;if(!selectionAllowed(id))return;activeRequest=id;getSchedule('',function(err,m,list,res){if(id!==activeRequest)return;if(err){failRequest(id,err.message,res);return;}if(!list.length){sendError(id,'No matches today');return;}var index=-1;for(var i=0;i<list.length;i++)if(list[i].id===selected)index=i;if(index<0)index=delta>0?-1:0;var next=list[(index+delta+list.length)%list.length];if(next.id===selected&&replayLastData(id))return;selected=next.id;scheduleReady=true;localStorage.setItem('match',selected);lastData=null;firstData=true;refresh(true,id);});}
Pebble.addEventListener('ready',function(){var cached=localStorage.getItem('score');if(cached)try{lastData=JSON.parse(cached);Pebble.sendAppMessage(pack(lastData,++request),function(){},function(){});}catch(e){}refresh(false);});
Pebble.addEventListener('appmessage',function(e){var t=e.payload.TYPE,id=e.payload.REQUEST_ID;if(t===1){refresh(!!e.payload.SELECT,id);}else if(t===4){showList(id);}else if(t===5){selectMatch(id,e.payload.SELECT||'');}else if(t===6){moveMatch(id,e.payload.SELECT||1);}});
Pebble.addEventListener('showConfiguration',function(){var style='<style>:root{color-scheme:light}body{margin:16px;background:#fff;color:#111;font-family:-apple-system,BlinkMacSystemFont,sans-serif}input,select,button{color:#111;background:#fff;border:1px solid #666;border-radius:4px;padding:7px;font:inherit}button{background:#eee}input[type=checkbox]{accent-color:#1463c5}</style>';var favoriteText=cfg.favorites.join(',').replace(/&/g,'&amp;').replace(/"/g,'&quot;').replace(/</g,'&lt;');var html='<!doctype html><meta name="viewport" content="width=device-width"><meta name="color-scheme" content="light">'+style+'<h2>SV Score</h2><label>Favorite team IDs, priority order<br><input id="f" value="'+favoriteText+'"></label><p>Update interval <select id="i"><option>30</option><option>60</option><option>120</option><option>300</option></select> seconds</p><label><input id="v" type="checkbox"> Vibrate for set and match end</label><p><button onclick="var q=new URLSearchParams();q.set(\'settings\',JSON.stringify({favorites:document.getElementById(\'f\').value.split(\',\'),interval:+document.getElementById(\'i\').value,vibrate:document.getElementById(\'v\').checked}));location.href=\'pebblejs://close#\'+encodeURIComponent(q.toString())">Save</button></p><script>document.getElementById("i").value="'+cfg.interval+'";document.getElementById("v").checked='+!!cfg.vibrate+'</script>';
 html=html.replace('<h2>SV Score</h2>','<h2>SV Score</h2><p><small>Version '+BUILD_VERSION+'</small></p>');Pebble.openURL('data:text/html;charset=utf-8,'+encodeURIComponent(html));});
Pebble.addEventListener('webviewclosed',function(e){if(!e.response)return;try{var q=decodeURIComponent(e.response),m=q.match(/settings=([^&]+)/);if(m){cfg=JSON.parse(decodeURIComponent(m[1]));cfg.favorites=(cfg.favorites||[]).map(function(x){return String(x).trim().toLowerCase();}).filter(function(x){return /^[a-z0-9-]{1,40}$/.test(x);});if(!cfg.favorites.length)cfg.favorites=['himeji'];if([30,60,120,300].indexOf(+cfg.interval)<0)cfg.interval=30;cfg.interval=+cfg.interval;cfg.vibrate=!!cfg.vibrate;localStorage.setItem('settings',JSON.stringify(cfg));refresh(true);}}catch(err){}});
