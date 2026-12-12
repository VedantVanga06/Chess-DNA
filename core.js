const draws = new Set(['agreed','repetition','stalemate','insufficient','50move','timevsinsufficient','draw']);
const losses = new Set(['checkmated','timeout','resigned','lose','abandoned','kingofthehill','threecheck','bughousepartnerlose']);
const clean = value => typeof value === 'string' ? value.trim() : '';
const rate = (a,b) => b ? Math.round(100*a/b) : 0;
function pgnHeader(pgn, key) {return typeof pgn==='string' ? (pgn.match(new RegExp('^\\['+key+' "([^"\\n]+)"\\]','m'))?.[1] || '') : '';}
function opening(g) {
  const named = clean(g.opening?.name) || clean(g.opening) || pgnHeader(g.pgn,'Opening');
  if(named) return named;
  const ecoUrl=clean(g.eco)||pgnHeader(g.pgn,'ECOUrl');
  if(ecoUrl) return ecoUrl.split('/').filter(Boolean).pop().replace(/-/g,' ');
  return pgnHeader(g.pgn,'ECO') || 'Unknown';
}
export function normalizeGames(raw, username) {
  const user=clean(username).toLowerCase(); if(!user) throw new Error('Enter the player username.');
  if(!Array.isArray(raw)) throw new Error('Expected an array of games or an archive with a games array.');
  const games=[], seen=new Set();
  for(const g of raw){
    if(!g || typeof g!=='object' || (g.rules && g.rules!=='chess') || (g.variant && g.variant!=='standard'))continue;
    const white=g.white||g.players?.white, black=g.black||g.players?.black;
    const name=p=>clean(p?.username||p?.user?.name||p?.user?.id).toLowerCase();
    const color=name(white)===user?'white':name(black)===user?'black':null; if(!color)continue;
    const p=color==='white'?white:black; let result;
    if(g.players){ if(g.winner==='white'||g.winner==='black') result=g.winner===color?'win':'loss'; else if(['draw','stalemate'].includes(g.status))result='draw'; }
    else if(p.result==='win')result='win';else if(draws.has(p.result))result='draw';else if(losses.has(p.result))result='loss';
    if(!result)continue;
    const id=clean(g.uuid||g.id||g.url); if(id&&seen.has(id))continue;if(id)seen.add(id);
    games.push({color,result,opening:opening(g),speed:clean(g.time_class||g.speed)||'unknown',date:Number(g.end_time ? g.end_time*1000 : g.createdAt)||0});
  }
  return games.sort((a,b)=>b.date-a.date).slice(0,150);
}
export function parseArchive(text){try{const data=JSON.parse(text);if(Array.isArray(data))return data;if(Array.isArray(data.games))return data.games;if(data.players||data.white)return [data];throw new Error('Not a game archive.');}catch(e){if(!text.trim().includes('\n'))throw new Error('Invalid game archive.');try{return text.trim().split(/\r?\n/).filter(s=>s.trim()).map(s=>JSON.parse(s));}catch{throw new Error('Invalid JSON or NDJSON archive.');}}}
function tally(list){const wins=list.filter(g=>g.result==='win').length,draws=list.filter(g=>g.result==='draw').length;return {games:list.length,wins,draws,losses:list.length-wins-draws,winRate:rate(wins,list.length)};}
function grouped(games,key){const map=new Map();for(const g of games){const k=g[key];if(!map.has(k))map.set(k,[]);map.get(k).push(g);}return [...map].map(([name,items])=>({name,...tally(items)})).sort((a,b)=>b.games-a.games||a.name.localeCompare(b.name));}
export function summarize(games){const openings=grouped(games,'opening');const eligible=openings.filter(x=>x.games>=3&&x.name!=='Unknown').sort((a,b)=>a.winRate-b.winRate||b.games-a.games);return {...tally(games),colors:grouped(games,'color'),speeds:grouped(games,'speed'),openings,focus:eligible[0]||null};}
export function demoGames(){return Array.from({length:18},(_,i)=>{const white=i%2===0;const win=i%4!==0;const player={username:'demo',result:win?'win':'resigned'},opponent={username:'opponent',result:win?'resigned':'win'};return {uuid:'demo-'+i,white:white?player:opponent,black:white?opponent:player,opening:['Italian Game','Caro-Kann Defense','London System'][i%3],time_class:i%2?'rapid':'blitz',end_time:1700000000+i*60,rules:'chess'};});}
