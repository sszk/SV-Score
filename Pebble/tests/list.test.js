const assert = require('assert');
const handlers = {}, sent = [], store = {};
const NativeDate = Date;
let now = NativeDate.UTC(2026, 11, 20, 14, 59, 59);
global.Date = class extends NativeDate { static now() { return now; } };
global.Pebble = { addEventListener: (name, fn) => { handlers[name] = fn; }, sendAppMessage: (message, ok) => { sent.push(message); if (ok) ok(); }, vibrate: () => {}, openURL: () => {} };
global.localStorage = { getItem: key => store[key] || null, setItem: (key, value) => { store[key] = value; } };
function dateLabel() { const j = new Date(Date.now() + 9 * 3600000); return (j.getUTCMonth() + 1) + '.' + ('0' + j.getUTCDate()).slice(-2); }
let currentCount = 0;
function dailySchedule() {
  let html = '';
  for (let i = 0; i < currentCount; i++) html += '<dl><dd><div class="time"><em>10:00</em></div><ul class="reset"><li><img src="/files/team/himeji/emblem.png"><b>姫路</b></li><li><img src="/files/team/gunma/emblem.png"><b>群馬</b></li></ul><a href="/match/detail/' + (51000 + i) + '/"></a></dd></dl>';
  return html || '<dl></dl>';
}
function homepage() { return '<div class="overview"><section><div class="schedule"><div class="swiper-slide"><em>' + dateLabel() + '</em></div></div></section></div>'; }
global.XMLHttpRequest = function () { this.open = (method, url) => { this.url = url; }; this.setRequestHeader = () => {}; this.send = () => setTimeout(() => { this.status = 200; this.responseText = this.url === 'https://www.svleague.jp/' ? homepage() : this.url.includes('/match/sv/men/') ? dailySchedule() : '<dl></dl>'; this.readyState = 4; this.onreadystatechange(); }, 0); };
require('../src/pkjs/index');
function requestList(requestID) {
  return new Promise(resolve => {
    const before = sent.length;
    handlers.appmessage({ payload: { TYPE: 4, REQUEST_ID: requestID } });
    setTimeout(() => resolve(sent.slice(before).filter(x => x.TYPE === 4 && x.REQUEST_ID === requestID)), 35);
  });
}
(async () => {
  for (const count of [0, 1, 5, 6, 48]) {
    currentCount = count; store['today-schedule'] = 'null';
    const messages = await requestList(200 + count);
    const rows = messages.flatMap(message => message.LIST ? message.LIST.split(';').filter(Boolean) : []);
    assert.strictEqual(rows.length, count, 'list should include ' + count + ' matches');
    assert.strictEqual(messages[messages.length - 1].LIST_END, true);
    assert(rows.every(row => row.includes('姫路~群馬')));
    if (count === 48) assert(messages.length > 1, 'long Japanese lists should be chunked by UTF-8 byte length');
  }
  currentCount = 1;
  const yesterday = new Date(Date.now() - 24 * 3600000 + 9 * 3600000);
  const day = yesterday.getUTCFullYear() + '-' + ('0' + (yesterday.getUTCMonth() + 1)).slice(-2) + '-' + ('0' + yesterday.getUTCDate()).slice(-2);
  store['today-schedule'] = JSON.stringify({ day, matches: [{ id: '49999', day, home: { id: 'himeji' }, away: { id: 'gunma' } }] });
  let messages = await requestList(301);
  assert(!messages.some(m => m.LIST && m.LIST.includes('49999')), 'yesterday cache must not enter today list');
  store['today-schedule'] = JSON.stringify({ version: 1, day: dateLabel(), matches: [{ id: '49998', day: dateLabel(), status: 'Finished', home: { id: 'himeji' }, away: { id: 'gunma' } }] });
  messages = await requestList(303);
  assert(!messages.some(m => m.LIST && m.LIST.includes('49998')), 'legacy cache entries already stamped with today must be discarded');
  now = NativeDate.UTC(2026, 11, 20, 15, 0, 1);
  currentCount = 0; store['today-schedule'] = 'null';
  messages = await requestList(302);
  assert.strictEqual(messages.length, 1, 'JST date boundary must return a valid empty list');
  assert.strictEqual(messages[0].LIST, '');
  handlers.ready();
  messages = await requestList(400);
  assert.strictEqual(messages.length, 1, 'list requests during initial schedule traffic should wait and complete');
  assert.strictEqual(messages[0].LIST_END, true);
  currentCount = 1;
  store.match = '49997';
  store.score = JSON.stringify({ id: '49997', day: dateLabel(), status: 'Finished', home: { id: 'himeji', name: '姫路' }, away: { id: 'gunma', name: '群馬' }, sets: [3, 1], points: [null, null, null, null, null], active: 0 });
  store['today-schedule'] = JSON.stringify({ version: 2, day: dateLabel(), matches: [] });
  handlers.ready();
  messages = await requestList(401);
  assert(!messages.some(m => m.LIST && m.LIST.includes('49997')), 'cached finished score without a verified match day must not return');
  console.log('Pebble list counts, chunking, UTF-8, stale cache, and JST boundary checks passed');
})().catch(error => { console.error(error); process.exitCode = 1; });
