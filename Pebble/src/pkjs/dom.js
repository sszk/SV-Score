/* Small tree-building HTML tokenizer for the two official page fragments used here.
 * It deliberately does not interpret markup with a regular expression. */
function parseHTML(html) {
  var root={tag:'#root',attrs:{},children:[],parent:null}, stack=[root], i=0;
  function addText(s){if(s)stack[stack.length-1].children.push({tag:'#text',text:s,parent:stack[stack.length-1],children:[],attrs:{}});}
  while(i<html.length){
    if(html.charAt(i)!=='<'){var j=html.indexOf('<',i);if(j<0)j=html.length;addText(html.slice(i,j));i=j;continue;}
    if(html.substr(i,4)==='<!--'){var end=html.indexOf('-->',i+4);i=end<0?html.length:end+3;continue;}
    var close=html.charAt(i+1)==='/';var p=i+(close?2:1);while(p<html.length&&/\s/.test(html.charAt(p)))p++;
    var start=p;while(p<html.length&&/[A-Za-z0-9:-]/.test(html.charAt(p)))p++;
    if(p===start){i++;continue;}var tag=html.slice(start,p).toLowerCase();
    var q=null,quote='';for(;p<html.length;p++){var c=html.charAt(p);if(quote){if(c===quote)quote='';}else if(c==='"'||c==="'")quote=c;else if(c==='>')break;}
    var raw=html.slice(start+tag.length,p);i=p+1;
    if(close){for(var k=stack.length-1;k>0;k--)if(stack[k].tag===tag){stack.length=k;break;}continue;}
    var attrs={},a=0;while(a<raw.length){while(a<raw.length&&/[\s/]/.test(raw.charAt(a)))a++;var n=a;while(a<raw.length&&/[A-Za-z0-9_:-]/.test(raw.charAt(a)))a++;if(a===n){a++;continue;}var key=raw.slice(n,a).toLowerCase();while(/\s/.test(raw.charAt(a)))a++;var val='';if(raw.charAt(a)==='='){a++;while(/\s/.test(raw.charAt(a)))a++;var z=raw.charAt(a);if(z==='"'||z==="'"){a++;n=a;while(a<raw.length&&raw.charAt(a)!==z)a++;val=raw.slice(n,a++);}else{n=a;while(a<raw.length&&!/[\s>]/.test(raw.charAt(a)))a++;val=raw.slice(n,a);}}attrs[key]=val;}
    var node={tag:tag,attrs:attrs,children:[],parent:stack[stack.length-1]};node.parent.children.push(node);
    if(!/^(area|base|br|col|embed|hr|img|input|link|meta|param|source|track|wbr)$/.test(tag)&&raw.charAt(raw.length-1)!=='/')stack.push(node);
  }
  return root;
}
function textOf(node){var out='';for(var i=0;i<node.children.length;i++)out+=node.children[i].tag==='#text'?node.children[i].text:' '+textOf(node.children[i]);return out.replace(/&nbsp;|&#160;/gi,' ').replace(/&amp;/gi,'&').replace(/&lt;/gi,'<').replace(/&gt;/gi,'>').replace(/&quot;/gi,'"').replace(/&#39;|&apos;/gi,"'").replace(/\s+/g,' ').trim();}
function hasClass(n,name){return (' '+(n.attrs['class']||'').replace(/\s+/g,' ')+' ').indexOf(' '+name+' ')>=0;}
function all(n,tag,cls,out){out=out||[];for(var i=0;i<n.children.length;i++){var c=n.children[i];if((!tag||c.tag===tag)&&(!cls||hasClass(c,cls)))out.push(c);all(c,tag,cls,out);}return out;}
function first(n,tag,cls){return all(n,tag,cls,[])[0]||null;}
function children(n,tag,cls){var out=[];for(var i=0;i<n.children.length;i++){var c=n.children[i];if((!tag||c.tag===tag)&&(!cls||hasClass(c,cls)))out.push(c);}return out;}
function attr(n,key){return n&&n.attrs[key]||'';}
function parseDetail(html,id){
  var doc=parseHTML(html),articles=all(doc,'article'),board=null;
  for(var i=0;i<articles.length;i++){var head=first(articles[i],null,'heading');if(head&&(board=first(head,null,'match')))break;}
  if(!board)throw new Error('HTML structure');
  var home=first(board,null,'home'),away=first(board,null,'away');if(!home||!away)throw new Error('Teams missing');
  function team(n){var b=first(n,'b'),name=b?textOf(b):textOf(n);var img=first(n,'img');var src=attr(img,'src');var m=src.match(/\/team\/([^/]+)\//);return {id:m?m[1]:name,name:name};}
  var score=first(board,null,'score');var strong=score?all(score,'strong'):[];
  function number(n){var v=textOf(n).replace(/[^0-9]/g,'');return v===''?null:parseInt(v,10);}
  if(strong.length===1)throw new Error('Set count invalid');
  if(!strong.length&&!hasClass(board,'pre'))throw new Error('Set count missing');
  var sets=strong.length?[number(strong[0]),number(strong[1])]:[0,0];if(sets[0]===null||sets[1]===null)throw new Error('Set count invalid');
  var points=[];var lis=score?all(score,'li'):[];for(i=0;i<lis.length&&i<5;i++){var m=textOf(lis[i]).match(/([0-9]{1,3})\s*[-–]\s*([0-9]{1,3})/);points.push(m?[parseInt(m[1],10),parseInt(m[2],10)]:null);}while(points.length<5)points.push(null);
  var label=textOf(board),status='Unknown';if(label.indexOf('試合終了')>=0||Math.max(sets[0],sets[1])===3)status='Finished';else if(hasClass(board,'live'))status='Live';else if(hasClass(board,'pre'))status='Scheduled';else if(label.indexOf('延期')>=0)status='Postponed';else if(label.indexOf('中止')>=0)status='Cancelled';
  var active=status==='Live'&&points.lastIndexOf(null)!==4?points.lastIndexOf(null)+2:0;
  if(status==='Live'){active=0;for(i=4;i>=0;i--)if(points[i]){active=i+1;break;}if(active!==sets[0]+sets[1]+1)active=0;}
  var homeTeam=team(home),awayTeam=team(away),serve=0;
  if(status==='Live'){
    var liveRoot=null,divs=all(doc,'div');for(i=0;i<divs.length;i++)if(attr(divs[i],'id')==='live-score-v2'){liveRoot=divs[i];break;}
    var content=liveRoot?first(liveRoot,'div','tab-content'):null,events=content?all(content,'dd'):[];
    if(events.length){var teamNode=first(events[0],'div','team'),img=teamNode?first(teamNode,'img'):null,src=attr(img,'src'),slug=src.match(/\/team\/([^/]+)\//);if(slug)serve=slug[1]===homeTeam.id?1:slug[1]===awayTeam.id?2:0;}
  }
  var date=first(board,null,'date'),pre=date?first(date,'b'):null;
  return {id:id,home:homeTeam,away:awayTeam,status:status,sets:sets,points:points,active:active,start:pre?textOf(pre):'',serve:serve};
}
function parseUpcoming(html,favorites,now,returnAll){
  var doc=parseHTML(html),overviews=all(doc,null,'overview'),matches=[],foundSchedule=false;
  if(!overviews.length)throw new Error('Upcoming schedule structure');
  for(var oi=0;oi<overviews.length;oi++)for(var si=0;si<all(overviews[oi],'section').length;si++){
    var section=all(overviews[oi],'section')[si],schedule=first(section,null,'schedule');if(!schedule)continue;foundSchedule=true;
    var slides=all(schedule,null,'swiper-slide'),year=new Date(now+9*3600000).getUTCFullYear(),previousMonth=null,day=null;
    for(var di=0;di<slides.length;di++){
      var labelNode=first(slides[di],'em'),label=labelNode?textOf(labelNode):'',dateMatch=label.match(/^([0-9]{1,2})\.([0-9]{1,2})$/);
      if(dateMatch){var month=parseInt(dateMatch[1],10),dateDay=parseInt(dateMatch[2],10);
        if(previousMonth===12&&month===1)year++;
        if(previousMonth===null&&new Date(now+9*3600000).getUTCMonth()===11&&month===1)year++;
        if(previousMonth===null&&new Date(now+9*3600000).getUTCMonth()===0&&month===12)year--;
        previousMonth=month;day={year:year,month:month,day:dateDay};}
      if(!day)continue;
      var anchors=all(slides[di],'a'),anchor=null,id=null;
      for(var ai=0;ai<anchors.length;ai++){var href=attr(anchors[ai],'href'),found=href.match(/^\/match\/detail\/([0-9]{1,12})\/?$/);if(found){anchor=anchors[ai];id=found[1];break;}}
      if(!anchor)continue;var timeNode=first(anchor,'p'),time=timeNode?textOf(timeNode):'',tm=time.match(/^([0-9]{1,2}):([0-9]{2})$/);if(!tm)continue;
      var start=Date.UTC(day.year,day.month-1,day.day,parseInt(tm[1],10)-9,parseInt(tm[2],10)),today=new Date(now+9*3600000);if(start<=now&&(day.year!==today.getUTCFullYear()||day.month!==today.getUTCMonth()+1||day.day!==today.getUTCDate()))continue;
      var list=first(anchor,null,'match'),sides=list?all(list,'li'):[];if(sides.length!==2)continue;
      var home=teamFromNode(sides[0]),away=teamFromNode(sides[1]),rank=-1,sameDay=day.year===today.getUTCFullYear()&&day.month===today.getUTCMonth()+1&&day.day===today.getUTCDate();
      for(var fi=0;fi<favorites.length;fi++)if(home.id===favorites[fi]||away.id===favorites[fi]){rank=fi;break;}
      if(rank>=0||sameDay)matches.push({id:id,home:home,away:away,status:'Scheduled',sets:[0,0],points:[null,null,null,null,null],active:0,time:time,start:start,rank:rank>=0?rank:99});
    }
  }
  if(!foundSchedule)throw new Error('Upcoming schedule structure');
  matches.sort(function(a,b){return a.start-b.start||a.rank-b.rank;});return returnAll?matches:matches[0]||null;
}
function teamFromNode(n){var b=first(n,'b'),name=b?textOf(b):textOf(n),img=first(n,'img'),src=attr(img,'src'),match=src.match(/\/team\/([^/]+)\//);return {id:match?match[1]:name,name:name};}
module.exports.SVParser={parseHTML:parseHTML,textOf:textOf,all:all,first:first,children:children,hasClass:hasClass,attr:attr,parseDetail:parseDetail,parseUpcoming:parseUpcoming};
