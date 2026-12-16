const $=q=>document.querySelector(q)
const main=$('#play'), notice=$('#notice'), back=$('#back')
const title={duo:'雙人遠征',duel:'真人對戰',raid:'世界王團戰',guild:'公會週榜'}
const spec={duo:['dungeon','合作守三波'],duel:['tower','即時走位'],raid:['boss','全服累計傷害']}

const modes=['duo','duel','raid'], key='crackveil.pilot.v1', previous='crackveil.room.v1'
let token='', me, busy=false, ws, link='', r, view='', serial=0
const read=k=>{try{return localStorage.getItem(k)||''}catch{return ''}}
const save=(k,v)=>{try{if(v)localStorage.setItem(k,v);else localStorage.removeItem(k);return true}catch{return false}}
const txt=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]))
const button=(action,label,style='')=>'<button type="button" class="'+style+'" data-op="'+action+'">'+label+'</button>'
const banner=(img,heading,sub,over='')=>'<section class="hero"><img alt="" src="banner_'+img+'.webp"><b>'+over+'</b><h1>'+heading+'</h1><p>'+sub+'</p></section>'
function show(where,html) {
 if(where!=='battle'&&running)running()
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
 '<small>房號只提供給一起玩的朋友。至少兩位玩家各操作 4 秒才計分。</small></div>')
}
function explain(){
 show('privacy','<h1>資料與隱私</h1><p>這是《裂隙先鋒》的獨立連線模式。玩家代號隨機產生。瀏覽器與 App 各自保管自己的登入金鑰，無法用房號找回帳號。</p>'+
 '<p>線上對局、分數、玩家與公會代號由 Cloudflare 處理。網路服務會處理 IP 位址以提供連線及限制異常請求。對局紀錄保留 30 天，90 天未使用的帳號自動清除。房間結束後短暫保留供重連。</p>'+
 '<p>玩家代號、排行與分數會顯示給其他玩家。刪除代號同時刪除個人戰績、公會會員資格及個人進度及雲端存檔，已合計的世界王傷害會保留。瀏覽器不讀取你的單機遊戲。</p>'+
 '<p><a class="arena-link" href="/privacy.html">完整隱私政策</a>　<a class="arena-link" href="/support.html">遊戲支援</a></p><p>客服　<a href="mailto:a820628a@gmail.com">a820628a@gmail.com</a></p>'+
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
 if(running)running()
 if(leave)save(previous,'')
 r=null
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
  r=next
  flash();paint()
 }
 ws.onclose=e=>{if(nonce!==serial||r?.result)return
  if(e.code===4001){show('lost','<p>另一台裝置接手了這場戰鬥。</p>');return}
  show('lost','<p>房間連線中斷。若房間仍在，可以重連。</p>'+button('reconnect','重連 '+txt(link),'primary'))}
}
function paint(){
 if(!r)return
 const p=r.players, own=p.findIndex(x=>x.id===me.id), duel=r.mode==='duel', raid=r.mode==='raid'
 const img=duel?'tower':raid?'world_boss':'dungeon'
 if(!r.active){
  const ready=p.length>=2&&p.every(s=>s.online)
  show('room',banner(img,title[r.mode],duel?'走位避開投射物，進入近距離用震波。':'一起打怪、閃開紅圈。隊友倒下時，守在綠圈內能把復活時間從 5 秒縮到 2.5 秒。',raid?'2–4 人':'2 人')+
    '<div class="panel line"><strong class="code">'+txt(link)+'</strong>'+button('copy','複製房號')+'</div>'+
    p.map((s,i)=>'<div class="stat"><span>'+(i?'隊員':'房主')+' · '+txt(s.id)+(i===own?'（你）':'')+'</span><strong>'+(s.online?'就緒':'連線中')+'</strong></div>').join('')+
    (own===0 && ready?button('start','開始戰鬥','primary'):'<p>等待'+(own===0?'朋友輸入房號':'房主開始戰鬥')+'…</p>')+
    '<small>拖曳左側或用 WASD 移動。靠近自動攻擊，衝刺用 Shift、震波用空白鍵。至少兩人各操作 4 秒才計分。</small>')
  return
 }

 if(r.result){
  save(previous,'')
  const win=duel?(r.result==='tie'?'平手':r.result==='p'+(own+1)?'你勝出了':'對手勝出'):r.result==='win'?(raid?'團戰完成':'守住三波'):'隊伍暫時撤退'
  show('result',banner(img,win,title[r.mode]+' · '+Math.round(r.t/1000)+' 秒')+
    (r.awards.length?r.awards.map(a=>'<div class="stat">'+txt(a.id)+(a.id===me.id?'（你）':'')+'<strong>+'+a.points+(raid?' 傷害':' 分')+'</strong></div>').join(''):'<p>有效操作時間不足，這場不計分。</p>')+
    button('rank-'+r.mode,'查看週榜','primary')+button('again','再開一間房'))
  return
 }
 startArena()
}
let running=null
function startArena(){
  if(running)return
  show('battle','<div class="combatbar"><b id="wave"></b><strong id="hp"></strong><span id="clock"></span></div>'+
    '<canvas id="arena" aria-label="即時戰場，拖曳左側移動，接近敵人時自動攻擊"></canvas>'+
    '<div class="combat-controls"><div id="pad"><span>移動</span></div><small id="cue">靠近自動攻擊</small>'+
    '<button id="dash">衝刺</button><button id="burst">震波</button></div>')
  const canvas=$('#arena'),ctx=canvas.getContext('2d'),pad=$('#pad'),keys=new Set()
  const sprite=new Image(),floor=new Image(),screen=new AbortController(), signal=screen.signal
  sprite.src='r35_character_atlas.png'
  floor.src='tile_'+({duo:'grass',duel:'stone',raid:'basalt'})[r.mode]+'.png'
  let seq=r.actors.find(a=>a[0]===me.id)?.[12]||0,stick=null,drag=[0,0],last=0,fx={},anim=0,stamp=performance.now()
  let dash=false,burst=false,latest
  const keyMap=new Set(['KeyA','KeyD','KeyS','KeyW','Space','ShiftLeft','ShiftRight','ArrowLeft','ArrowUp','ArrowRight','ArrowDown'])
  function press(type){
    if(type==='dash')dash=true;else burst=true
    sendInput(performance.now())
  }
  function releaseStick(){stick=null;drag=[0,0];pad.className=''}
  function release(){keys.clear();releaseStick();dash=burst=false}
  function down(e){
   if(stick || e.currentTarget===canvas && e.clientX-canvas.getBoundingClientRect().left>canvas.clientWidth*.72)return
   e.preventDefault()
   stick={x:e.clientX,y:e.clientY,id:e.pointerId}
   e.currentTarget.setPointerCapture(e.pointerId)
   pad.className='held'
  }
  function move(e){
   if(e.pointerId!==stick?.id)return
   const x=e.clientX-stick.x,y=e.clientY-stick.y,len=Math.hypot(x,y)
   if(len>42){stick.x=e.clientX-42*x/len;stick.y=e.clientY-42*y/len}
   drag=len<4?[0,0]:[x/Math.max(len,42),y/Math.max(len,42)]
  }
  for(const el of [pad,canvas]){
   el.onpointerdown=down
   el.onpointermove=move
   el.onlostpointercapture=el.onpointerup=el.onpointercancel=e=>{if(stick?.id===e.pointerId)releaseStick()}
  }
  for(const k of ['burst','dash']){
    $('#'+k).onpointerdown=e=>{e.preventDefault();press(k)}
    $('#'+k).onclick=e=>{if(!e.detail)press(k)}
  }
  addEventListener('keydown',e=>{if(!keyMap.has(e.code))return;e.preventDefault();keys.add(e.code);if(!e.repeat&&e.code==='Space')press('burst');if(!e.repeat&&e.code.startsWith('Shift'))press('dash')},{signal})
  addEventListener('keyup',e=>keys.delete(e.code),{signal})
  addEventListener('blur',release,{signal})
  let previousInput=[0,0]
  function sendInput(time){
   if(ws?.readyState!==1||!r?.active||r.result||ws.bufferedAmount>4096)return
   const x=Number(keys.has('KeyD')||keys.has('ArrowRight'))-Number(keys.has('KeyA')||keys.has('ArrowLeft'))
   const y=Number(keys.has('KeyS')||keys.has('ArrowDown'))-Number(keys.has('KeyW')||keys.has('ArrowUp'))
   const dx=x||drag[0],dy=y||drag[1]
   const due=dash||burst||Math.hypot(dx-previousInput[0],dy-previousInput[1])>0.17?40:(dx||dy?85:235)
   if(time-last<due)return
   ws.send(JSON.stringify({op:'input',seq:++seq,x:dx,y:dy,dash,burst}))
   previousInput=[dx,dy];last=time
   dash=burst=false
  }
  const cycle=setInterval(()=>sendInput(performance.now()),40)
  function ring(x,y,rad,col,w=2,fill=false){
    ctx.beginPath();ctx.arc(x,y,rad,0,Math.PI*2)
    if(fill){ctx.fillStyle=col;ctx.fill()}else{ctx.lineWidth=w;ctx.strokeStyle=col;ctx.stroke()}
  }
  const clamp=(x,a,b)=>Math.max(a,Math.min(x,b))
  function draw(time){
    if(!r||r.result||!canvas.isConnected)return
    sendInput(time)
    const dt=Math.min(0.1,(time-stamp)/1000);stamp=time
    const w=canvas.clientWidth,h=canvas.clientHeight,dpr=Math.min(devicePixelRatio,2)
    if(canvas.width!==Math.round(w*dpr)||canvas.height!==Math.round(h*dpr)){
      canvas.width=Math.round(w*dpr);canvas.height=Math.round(h*dpr)
    }
    ctx.setTransform(dpr,0,0,dpr,0,0)
    ctx.fillStyle='#081226';ctx.fillRect(0,0,w,h)
    for(const a of r.actors){
      const v=fx[a[0]]??={x:a[1],y:a[2],pose:a[7],age:0}
      const f=1-Math.exp(-19*dt)
      v.x+=f*(a[1]-v.x);v.y+=f*(a[2]-v.y)
      if(v.pose!==a[7]){v.age=0;v.pose=a[7]}else v.age+=dt
    }
    const self=r.actors.find(a=>a[0]===me.id),c=fx[me.id]
    if(!c)return
    const z=clamp(Math.min(w/720,h/480),h<250?.63:.78,1.65)
    function center(n,world,view){const band=view/z/2;return band>world/2?world/2:clamp(n,band,world-band)}
    const ox=w/2-center(c.x,720,w)*z,oy=h/2-center(c.y,480,h)*z
    ctx.translate(ox,oy);ctx.scale(z,z)
    if(floor.naturalWidth)ctx.drawImage(floor,0,0,720,480)
    ctx.fillStyle='#0b142873';ctx.fillRect(0,0,720,480);ctx.strokeStyle='#99bcda';ctx.lineWidth=3;ctx.strokeRect(0,0,720,480)
    for(const [x,y,rad,t] of r.zones){
      ring(x,y,rad,'#ff3f4a77',2,true);ring(x,y,rad,'#ff8069');ring(x,y,rad*(1-t/1150),'#ffc675',3)
    }
    const actors=[...r.actors].sort((a,b)=>fx[a[0]].y-fx[b[0]].y)
    for(const a of actors){
      const v=fx[a[0]],mine=a[0]===me.id,enemy=a[5]>=10||r.mode==='duel'&&!mine
      const color=mine?'#ffdd6c':enemy?'#ff716d':'#65ffe5'
      const side=a[5]===16?120:65
      const i=a[5]*27+[0,4,12,18,21][a[7]]
      const next=Math.floor(v.age*[4,10,a[5]===0?18:12,12,10][a[7]])
      const count=[4,8,6,3,6][a[7]],n=i+(a[7]<2?next%count:Math.min(next,count-1))
      const {x,y}=v
      if(a[3]>0&& !mine && (x*z+ox<4||x*z+ox>w-4||y*z+oy<4||y*z+oy>h-4)){
        ring((clamp(x*z+ox,8,w-8)-ox)/z,(clamp(y*z+oy,8,h-8)-oy)/z,6,color,1,true)
      }
      ctx.save();ctx.translate(x,y)
      ring(0,0,side*.22,'#0008',1,true)
      if(a[5]<4)ring(0,0,19,color,3)
      if(a[13]>0){
        ring(0,0,92,'#42ffce22',1,true);ring(0,0,92,'#65ffe5',2)
        ctx.textAlign='center';ctx.font='bold 16px sans-serif'
        ctx.fillStyle='#00101c';ctx.fillRect(-37,22,74,24)
        ctx.fillStyle='#7effdf';ctx.fillText('復甦 '+Math.ceil(a[13]/1000)+' 秒',0,40)
      }
      if(a[8])ring(0,0,25,'#83eaff',3)
      ctx.scale(a[6],1)
      if(sprite.naturalWidth)ctx.drawImage(sprite,(n%16)*128,Math.floor(n/16)*128,128,128,-side/2,-side*.76,side,side)
      ctx.restore()
      if(a[3]){
        ctx.fillStyle='#121323';ctx.fillRect(x-22,y-side*.76-4,44,6)
        ctx.fillStyle=color;ctx.fillRect(x-22,y-side*.76-4,44*a[3]/a[4],6)
      }
    }
    for(const [x,y] of r.shots){ring(x,y,7,'#ff8f5988',1,true);ring(x,y,4,'#ffe8a0',1,true)}
    for(const [x,y,rad,t,kind] of r.fx)ring(x,y,rad,kind==='burst'?'#61ffde':'#ff7847',5)
    if(latest!==r.t){
      latest=r.t
      $('#wave').textContent=r.mode==='duo'?'第 '+r.wave+' / 3 波':r.mode==='raid'?'王 '+(r.actors.find(a=>a[5]===16)?.[3]??0):'對手 '+r.actors.find(a=>a[0]!==me.id)[3]
      $('#hp').textContent='生命 '+self[3]
      $('#clock').textContent=Math.ceil(r.left/1000)+' 秒'
      $('#dash').textContent=self[9]?(self[9]/1000).toFixed(1):'衝刺'
      $('#burst').textContent=self[10]?(self[10]/1000).toFixed(1):'震波'
      const down=r.actors.find(a=>a[5]<4&&a[13]>0&&a!==self)
      $('#cue').textContent=self[13]?'復甦 '+Math.ceil(self[13]/1000):down?(Math.hypot(self[1]-down[1],self[2]-down[2])<=92?'救援中':'靠近救援'):'傷害 '+self[11]
    }
    anim=requestAnimationFrame(draw)
  }
  anim=requestAnimationFrame(draw)
  running=()=>{clearInterval(cycle);cancelAnimationFrame(anim);screen.abort();running=null}
}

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
  else if(action==='copy'||action==='invite'){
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
