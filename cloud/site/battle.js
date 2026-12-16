const $=q=>document.querySelector(q)
const main=$('#play'), notice=$('#notice'), back=$('#back')
const title={duo:'雙人遠征',duel:'真人對戰',raid:'世界王團戰',guild:'公會週榜'}
const spec={duo:['dungeon','合作守三波'],duel:['tower','七回合對決'],raid:['boss','全服累計傷害']}
const spells=['星火','潮盾','雷印']
const modes=['duo','duel','raid'], key='crackveil.pilot.v1', previous='crackveil.room.v1'
let token='', me, busy=false, ws, link='', r, sent=-1, view='', deadline=0, serial=0
const read=k=>{try{return localStorage.getItem(k)||''}catch{return ''}}
const save=(k,v)=>{try{if(v)localStorage.setItem(k,v);else localStorage.removeItem(k);return true}catch{return false}}
const txt=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))
const button=(action,label,style='')=>'<button type="button" class="'+style+'" data-op="'+action+'">'+label+'</button>'
const banner=(img,heading,sub,over='')=>'<section class="hero"><img alt="" src="banner_'+img+'.webp"><b>'+over+'</b><h1>'+heading+'</h1><p>'+sub+'</p></section>'
function show(where,html) {
 view=where
 main.className=where==='battle'?'arena':''
 main.innerHTML=html
 back.hidden=['home','start'].includes(view)
 back.textContent=where==='battle'?'離開房間':'返回'
 $('#privacy').hidden=where==='battle'||where==='room'
}
function flash(s=''){notice.textContent=s}
function entry(){
 show('start',banner('world_boss','一起迎戰裂隙巨龍','雙人遠征、好友對戰，或號召隊友一起挑戰世界王。','連線戰場')+
 '<div class="cards">'+modes.map(k=>'<div class="card panel"><img alt="" src="icon_'+spec[k][0]+'.webp">'+title[k]+'<small>'+(k==='raid'?'2–4 人':'2 人')+'</small></div>').join('')+'</div>'+
 button('login',token?'使用這台裝置的代號進入':'建立匿名代號並進入','primary')+
 '<p>進入後只需輸入房號就能一起玩。每位玩家使用相同招式，卡片與廣告不影響勝負。</p><small>Cloudflare 儲存隨機代號、公會及戰績。榜上只顯示代號和成績。登入金鑰留在本機，清除網站資料可能失去帳號。可在「資料與隱私」刪除。</small>')
}
async function request(path,body,verb){
 const res=await fetch('/v1/'+path,{method:verb||(body?'POST':'GET'),
  headers:{'Content-Type':'application/json',...(token?{Authorization:'Bearer '+token}:{})},
  body:body?JSON.stringify(body):undefined,signal:AbortSignal.timeout(15000)})
 const value=await res.json()
 if(!res.ok){
  if(res.status===401){token='';me=null;save(key,'');save(previous,'');entry()}
  throw Error(({auth:'登入代號已失效，請重建。',full:'房間已滿或已開戰。',no_room:'房間已結束或房號錯誤。',in_guild:'請先離開現在的公會。',leader_only:'只有會長能更新邀請碼。',no_guild:'邀請碼失效，或公會已滿。',slow_down:'操作太頻繁，請稍後再試。'})[value.error]||'操作未完成，請重新確認。')
 }
 return value
}
async function home(){
 me=await request('me')
 const b=me.boss, code=read(previous)
 show('home',banner('world_boss','裂界巨龍 · 第 '+b.tier+' 階','今天還剩 '+b.hp+' / '+b.max+' 生命。各隊完成團戰後，傷害會合併。','今日世界王')+
 '<progress max="'+b.max+'" value="'+b.hp+'" aria-label="世界王生命"></progress>'+
 (code?button('reconnect','重新連回 '+txt(code),'primary'):'')+
 '<h2>開一間房，邀朋友加入</h2><div class="cards">'+modes.map(m=>button('new-'+m,'<img alt="" src="icon_'+spec[m][0]+'.webp">'+title[m]+'<small>'+spec[m][1]+'</small>','card')).join('')+'</div>'+
 button('join','輸入 8 碼房號','primary')+
 '<div class="pair">'+button('guild','公會')+button('rank-duo','週排行榜')+'</div>'+
 '<div class="panel stack"><strong>你的代號　'+txt(me.id)+'</strong>'+me.scores.map(x=>'<div class="stat">'+title[x.mode]+'<span>'+x.games+' 場　'+x.points+' 分</span></div>').join('')+
 '<small>房號只提供給一起玩的朋友。至少兩名玩家各出招三回合才會列入戰績。</small></div>')
}
function explain(){
 show('privacy','<h1>資料與隱私</h1><p>這是《裂隙先鋒》的獨立連線模式。玩家代號隨機產生。瀏覽器與 App 各自保管自己的登入金鑰，無法用房號找回帳號。</p>'+
 '<p>線上對局、分數、玩家與公會代號由 Cloudflare 處理。網路服務會處理 IP 位址以提供連線及限制異常請求。對局紀錄保留 30 天，90 天未使用的帳號自動清除。房間結束後短暫保留供重連。</p>'+
 '<p>玩家代號、排行與分數會顯示給其他玩家。刪除代號同時刪除個人戰績、公會會員資格及私人進度摘要，已合計的世界王傷害會保留。瀏覽器不讀取你的單機遊戲。</p>'+
 '<p>客服　<a href="mailto:a820628a@gmail.com">a820628a@gmail.com</a></p>'+
 (token?button('erase','刪除我的連線代號與資料','danger'):''))
}
const form=action=>'<form class="stack" data-submit="'+action+'"><input required aria-label="8 碼代碼" type="text" maxlength="11" placeholder="輸入 8 碼" autocomplete="off" autocapitalize="characters" spellcheck="false"><button class="primary">加入</button></form>'
async function guild(){
 me=await request('me')
 const g=me.guild
 show('guild','<h1>公會</h1>'+(!g?'<p>加入公會後，世界王傷害會同時計入公會週榜。每個公會最多 30 人。</p>'+button('createGuild','成立公會','primary')+'<h2>已有邀請碼</h2>'+form('joinGuild'):
 '<p>公會 '+txt(g.id)+'　'+me.roster.length+' / 30</p><div class="panel line"><strong class="code">'+txt(g.invite)+'</strong>'+button('invite','複製邀請碼')+'</div>'+
 (me.roster[0]===me.id?button('rotate','換新邀請碼'):'')+me.roster.map((v,i)=>'<div class="stat"><span>'+(i?'隊員':'會長')+'</span><strong>'+txt(v)+(v===me.id?' · 你':'')+'</strong></div>').join('')+
 '<small>會長離開時，最早加入的成員接任。</small>'+button('leaveGuild','退出公會','danger')))
}
async function rank(mode){
 const data=await request('board/'+mode)
 show('rank','<h1>本週排行榜</h1><div class="pair">'+[...modes,'guild'].map(m=>button('rank-'+m,title[m],m===mode?'active':'')).join('')+'</div><p>'+txt(data.week)+' 起 · 台灣時間每週一重置</p>'+
 (data.rows.length?data.rows.map((v,i)=>'<div class="stat"><b class="'+(v.id===me.id||v.id===me.guild?.id?'me':'')+'">'+(i+1)+'　'+txt(v.id)+'</b><span>'+v.points+(mode==='raid'||mode==='guild'?' 傷害':' 分')+'</span></div>').join(''):'<p>這週還沒有人上榜。邀朋友來玩第一場吧。</p>'))
}
function disconnect(leave){
 ++serial
 if(ws){
  if(leave && ws.readyState===1 && !r?.active)ws.send('{"op":"leave"}')
  ws.close();ws=null
 }
 if(leave)save(previous,'')
 r=null;sent=-1
}
async function enter(room){
 disconnect(false)
 link=room.code
 save(previous,link)
 show('room','<p>正在進入房間…</p>')
 const nonce=serial
 ws=new WebSocket(location.origin.replace(/^http/,'ws')+'/play/'+link,['rift-v1','seat-'+room.ticket])
 ws.onmessage=e=>{
  if(nonce!==serial)return
  const next=JSON.parse(e.data)
  if(next.code!==link)return
  r=next;deadline=performance.now()+Math.max(0,r.ends-r.time)
  flash();paint()
 }
 ws.onclose=()=>{if(nonce===serial&&!r?.result)show('lost','<p>房間連線中斷。若房間仍在，可以重連。</p>'+button('reconnect','重連 '+txt(link),'primary'))}
}
function paint(){
 if(!r)return
 const p=r.players, own=p.findIndex(x=>x.id===me.id), duel=r.mode==='duel', raid=r.mode==='raid'
 const img=duel?'tower':raid?'world_boss':'dungeon'
 if(!r.active){
  const ready=p.length>=2&&p.every(s=>s.online)
  show('room',banner(img,title[r.mode],duel?'同時選招，先把對手生命降到零。':'隊伍要配合防護和強攻，守住生命。',raid?'2–4 人':'2 人')+
    '<div class="panel line"><strong class="code">'+txt(link)+'</strong>'+button('copy','複製房號')+'</div>'+
    p.map((s,i)=>'<div class="stat"><span>'+(i?'隊員':'房主')+' · '+txt(s.id)+(i===own?'（你）':'')+'</span><strong>'+(s.online?'就緒':'連線中')+'</strong></div>').join('')+
    (own===0 && ready?button('start','開始戰鬥','primary'):'<p>等待'+(own===0?'朋友輸入房號':'房主開始戰鬥')+'…</p>')+
    '<small>當回合先選定的招式會鎖定。至少兩人各出招 3 回合才有成績。</small>')
  return
 }
 const s=r.seats, who=i=>i===own?'你':duel?'對手':'隊友 '+(i+1)
 if(r.result){
  save(previous,'')
  const win=duel?(r.result==='tie'?'平手':r.result==='p'+(own+1)?'你勝出了':'對手勝出'):r.result==='win'?(raid?'團戰完成':'守住三波'):'隊伍暫時撤退'
  show('result',banner(img,win,title[r.mode]+' · 第 '+r.turn+' 回合')+
    (r.awards.length?r.awards.map(a=>'<div class="stat">'+txt(a.id)+(a.id===me.id?'（你）':'')+'<strong>+'+a.points+(raid?' 傷害':' 分')+'</strong></div>').join(''):'<p>有效出招次數不足，這場不計分。</p>')+
    button('rank-'+r.mode,'查看週榜','primary')+button('again','再開一間房'))
  return
 }
 const locked=sent===r.turn||p[own].ready
 let log=({draw:'同招，雙方蓄力',p1:'房主勝出這一回合',p2:'隊員勝出這一回合',guard:'護住隊伍，累積能量',combo:'合擊！防護和強攻同時生效',burst:'全隊強攻',hurt:'未防護，隊伍失去 3 點生命',next:'守住一波，回復 2 點生命'})[r.log]||''
 show('battle',banner(img,title[r.mode],duel?'擊敗對手，或在第七回合保有更多生命。':raid?'全服共享世界王。打滿九回合累積傷害。':'防護蓄力，搭配隊友強攻觸發合擊。')+
 '<div class="stat"><strong>第 '+r.turn+' 回合</strong><b id="timer"></b></div>'+
 (!duel?'<div class="panel stack"><div class="stat"><span>隊伍生命 '+r.team+' / 10</span><strong>'+(raid?'第 '+r.world.tier+' 階 · '+r.world.hp+' HP':'第 '+r.phase+' 波 · '+r.boss+' HP')+'</strong></div><progress value="'+r.team+'" max="10"></progress><p>敵方 '+spells[r.sign]+'　<b class="me">'+spells[(r.sign+1)%3]+' 強攻</b> · '+spells[r.sign]+' 防護</p></div>':'<p>同招蓄力。勝出時消耗蓄力，增加傷害。</p>')+
 s.map((a,i)=>'<div class="stat"><b>'+who(i)+' '+(duel?'HP '+a.hp:'')+'</b><small>上回 '+(spells[a.last]||'—')+'　蓄力 '+a.charge+'</small><span>'+(p[i].online?p[i].ready?'已選':'思考中':'離線')+'</span></div>').join('')+
 '<strong role="status">'+(locked?'已鎖定，等待揭曉':log||'請選擇本回合的招式')+'</strong><div class="moves">'+spells.map((n,i)=>'<button class="'+['fire','water','storm'][i]+'" data-op="pick-'+i+'" '+(locked?'disabled':'')+'>'+n+'<small>克 '+spells[(i+2)%3]+'</small></button>').join('')+'</div>')
 tick()
}
function tick(){const node=$('#timer');if(node)node.textContent='剩 '+Math.ceil(Math.max(0,deadline-performance.now())/1000)+' 秒'}
setInterval(tick,250)
async function use(action,code=''){
 if(busy)return
 flash()
 busy=true
 try{
  if(action==='login'){
   if(!token){token=(await request('enroll',{})).token;if(!save(key,token))flash('此瀏覽器無法保存代號，請勿關閉分頁。')}
   await home()
  }else if(action==='back'){
   disconnect(!r?.active || !!r.result)
   if(me)await home();else entry()
  }else if(action==='privacy')explain()
  else if(action==='erase'&&confirm('刪除你的線上代號、公會資格及個人戰績？無法復原。')){
   await request('me',null,'DELETE');disconnect(true);save(key,'');token='';me=null;entry()
  }else if(action==='join')show('join','<h1>加入房間</h1>'+form('room'))
  else if(action==='room'||action==='reconnect'){
   await enter(await request('rooms/join',{code:code||read(previous)}))
  }else if(action==='again'||action.startsWith('new-')){
   await enter(await request('rooms/create',{mode:action==='again'?r.mode:action.slice(4)}))
  }else if(action==='start')ws.send('{"op":"start"}')
  else if(action.startsWith('pick-')&&r?.active&&r.turn!==sent){
   ws.send(JSON.stringify({op:'move',turn:r.turn,pick:Number(action.slice(5))}));sent=r.turn;paint()
  }else if(action==='copy'||action==='invite'){
   await navigator.clipboard.writeText(action==='copy'?link:me.guild.invite);flash('已複製')
  }else if(action==='guild')await guild()
  else if(action==='createGuild'||action==='joinGuild'||(action==='rotate'&&confirm('換新邀請碼會使舊碼失效。確定更新？'))||(action==='leaveGuild'&&confirm('確定退出這個公會？'))){
   await request('guild/'+({createGuild:'create',joinGuild:'join',rotate:'rotate',leaveGuild:'leave'})[action],{code});await guild()
  }else if(action.startsWith('rank-'))await rank(action.slice(5))
 }catch(e){
  if(action==='reconnect'&&e.message.includes('房間已結束')){save(previous,'');if(me)await home()}
  flash(e.message.includes('。')?e.message:'目前無法完成，請檢查連線或重試。')
 }finally{busy=false}
}
back.onclick=()=>use('back')
$('#privacy').onclick=()=>use('privacy')
$('#brand').onclick=e=>{e.preventDefault();use('back')}
main.addEventListener('click',e=>{const b=e.target.closest('button[data-op]');if(b&&!b.disabled)use(b.dataset.op)})
main.addEventListener('submit',e=>{e.preventDefault();const value=e.target.querySelector('input').value.replace(/[\s-]/g,'').toUpperCase();if(!/^[A-HJ-NP-Z2-9]{8}$/.test(value))return flash('請輸入正確的 8 碼。');use(e.target.dataset.submit,value)})
token=read(key)
entry()
