import {MODES,DAY_HP,period,createBattle,input,tick,frame,awards,STEP} from './rules.mjs'

const hex = n=>Array.from(crypto.getRandomValues(new Uint8Array(n)),x=>x.toString(16).padStart(2,'0')).join('')
const code = ()=>Array.from(crypto.getRandomValues(new Uint8Array(8)),x=>'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'[x%32]).join('')
const valid = x=>typeof x==='string' && /^[A-HJ-NP-Z2-9]{8}$/.test(x)
const json = (v,status=200)=>Response.json(v,{status,headers:{'Cache-Control':'no-store'}})
const fail = (error,status=400)=>json({error},status)
const db = (env,sql,...args)=>env.DB.prepare(sql).bind(...args)
const digest = async key=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(key))),n=>n.toString(16).padStart(2,'0')).join('')
const now = ()=>Date.now()
const SITE='https://mars-tw.github.io'
async function profile(env,user) {
  const {day,week}=period(now())
  const [p,stats,raids]=await env.DB.batch([
    db(env,'SELECT id,guild,progress FROM pilots WHERE id=?',user),
    db(env,'SELECT mode,COUNT(*) games,SUM(won) wins,SUM(points) points FROM scores WHERE pilot=? AND week=? GROUP BY mode',user,week),
    db(env,'SELECT damage FROM bosses WHERE day=?',day)])
  const row=p.results[0]
  if(!row)return fail('unknown',401)
  const damage=raids.results[0]?.damage??0
  const team=row.guild?await db(env,'SELECT id FROM pilots WHERE guild=? ORDER BY joined,id',row.guild).all():null
  const guild=row.guild?await db(env,'SELECT id,invite FROM guilds WHERE id=?',row.guild).first():null
  return json({id:user,week,day,guild,roster:team?.results.map(p=>p.id)??[],scores:stats.results,
    boss:{tier:1+Math.floor(damage/DAY_HP),hp:DAY_HP-damage%DAY_HP,max:DAY_HP},
    progress:row.progress?JSON.parse(row.progress):null})
}
async function board(env,mode) {
  if(mode!=='guild' && !Object.hasOwn(MODES,mode))return fail('mode')
  const {week}=period(now())
  const data=mode==='guild' ?
    await db(env,'SELECT guild id, SUM(points) points, COUNT(DISTINCT pilot) players FROM scores WHERE week=? AND guild IS NOT NULL AND mode=\'raid\' GROUP BY guild ORDER BY points DESC,id LIMIT 20',week).all():
    await db(env,'SELECT pilot id, SUM(points) points,SUM(won) wins,COUNT(*) games FROM scores WHERE week=? AND mode=? GROUP BY pilot ORDER BY points DESC,wins DESC,id LIMIT 20',week,mode).all()
  return json({mode,week,rows:data.results})
}
const savePattern=/^[a-f0-9]{64}$/
const packed=value=>typeof value==='string'&&value.length>=88&&value.length%4===0&&/^[a-zA-Z0-9+/]+={0,2}$/.test(value)
async function getHead(env,id){
  const row=await db(env,'SELECT rev,saved,digest FROM snapshots WHERE pilot=? ORDER BY rev DESC LIMIT 1',id).first()
  return row||{rev:0,saved:0,digest:''}
}
async function pairDevice(env,body){
  if(typeof body.proof!=='string'||!savePattern.test(body.proof))return fail('expired',404)
  const proof=await digest(body.proof),at=now(),token=hex(32)
  const [insert,used]=await env.DB.batch([
    db(env,'INSERT INTO devices SELECT ?,pilot,? FROM pairing WHERE proof=? AND expires>? AND (SELECT count(*) FROM devices WHERE pilot=pairing.pilot)<8',await digest(token),at,proof,at),
    db(env,'DELETE FROM pairing WHERE proof=? AND expires>? RETURNING pilot,sealed',proof,at)])
  if(!used.results.length)return fail('expired',404)
  if(!insert.meta.changes)return fail('device_limit',409)
  const {pilot,sealed}=used.results[0]
  return json({id:pilot,token,sealed})
}
async function vault(env,pilot,path,verb,body){
  const id=pilot.id
  if(verb==='GET'&&path==='/v2/head')return json(await getHead(env,id))
  if(verb==='GET'&&path==='/v2/save'){
    const row=await db(env,'SELECT rev,blob,digest,saved FROM snapshots WHERE pilot=? ORDER BY rev DESC LIMIT 1',id).first()
    return row?json(row):fail('no_save',404)
  }
  if(verb==='POST'&&path==='/v2/save'){
    if(!Number.isSafeInteger(body.base)||body.base<0||typeof body.blob!=='string'||body.blob.length>1400000||
       !packed(body.blob)||typeof body.digest!=='string'||!savePattern.test(body.digest))return fail('format')
    if(await digest(body.blob)!==body.digest)return fail('checksum')
    const version=body.base+1,time=now()
    const [result]=await env.DB.batch([
      db(env,'INSERT INTO snapshots SELECT ?,?,?,?,? WHERE COALESCE((SELECT MAX(rev) FROM snapshots WHERE pilot=?),0)=?',id,version,time,body.blob,body.digest,id,body.base),
      db(env,'DELETE FROM snapshots WHERE pilot=? AND rev<=(SELECT MAX(rev)-3 FROM snapshots WHERE pilot=?)',id,id)])
    if(!result.meta.changes){
      const remote=await getHead(env,id)
      return remote.digest===body.digest?json(remote):json({...remote,error:'conflict'},409)
    }
    return json({rev:version,saved:time,digest:body.digest})
  }
  if(verb==='POST'&&path==='/v2/pair'){
    if(typeof body.proof!=='string'||!savePattern.test(body.proof)||!packed(body.sealed)||body.sealed.length>400)return fail('format')
    if(!(await getHead(env,id)).rev)return fail('no_save',409)
    const expires=now()+600000
    await db(env,'INSERT OR REPLACE INTO pairing(proof,pilot,sealed,expires) VALUES(?,?,?,?)',await digest(body.proof),id,body.sealed,expires).run()
    return json({expires})
  }
  if(verb==='DELETE'&&path==='/v2/pair'){
    await db(env,'DELETE FROM pairing WHERE pilot=?',id).run()
    return json({ok:true})
  }
  if(verb==='POST'&&path==='/v2/revoke'){
    if(!pilot.primary_device)return fail('owner_only',403)
    await env.DB.batch([db(env,'DELETE FROM devices WHERE pilot=?',id),db(env,'DELETE FROM pairing WHERE pilot=?',id)])
    return json({ok:true})
  }
  return fail('missing',404)
}
async function route(req,env) {
  const path=new URL(req.url).pathname
  const verb=req.method
  if(path==='/health' && verb==='GET')return json({game:'crackveil-vanguard',protocol:2,version:'R100'})
  const ip=req.headers.get('cf-connecting-ip')||'local'
  if(env.GATE && !(await env.GATE.limit({key:ip})).success)return fail('slow_down',429)
  if(path.startsWith('/play/') && verb==='GET' && req.headers.get('Upgrade')?.toLowerCase()==='websocket'){
    const room=path.slice(6)
    if(!valid(room))return fail('room')
    return env.ROOMS.get(env.ROOMS.idFromName(room)).fetch(req)
  }
  if(!path.startsWith('/v1/') && !path.startsWith('/v2/'))return fail('missing',404)
  let body={}
  if(verb==='POST'){
    if(!req.headers.get('Content-Type')?.startsWith('application/json'))return fail('format',415)
    const size=Number(req.headers.get('content-length'))
    if(!Number.isSafeInteger(size)||size<2||size>(path==='/v2/save'?1410000:1536))return fail('size',413)
    try{body=await req.json()}catch{return fail('json')}
    if(!body || Array.isArray(body)||typeof body!=='object')return fail('format')
  }
  if(verb==='POST' && path==='/v1/enroll'){
    if(env.JOIN && !(await env.JOIN.limit({key:ip})).success)return fail('slow_down',429)
    const token=hex(32),id=hex(6)
    await db(env,'INSERT INTO pilots (id,auth_hash,created,last_seen) VALUES (?,?,?,?)',id,await digest(token),now(),now()).run()
    return json({id,token},201)
  }
  if(verb==='POST' && path==='/v2/pair/claim'){
    if(env.JOIN && !(await env.JOIN.limit({key:ip})).success)return fail('slow_down',429)
    return pairDevice(env,body)
  }
  const auth=req.headers.get('Authorization')||''
  if(!/^Bearer [a-f0-9]{64}$/.test(auth))return fail('auth',401)
  const hash=await digest(auth.slice(7))
  const pilot=await db(env,'SELECT id,guild,last_seen,1 primary_device FROM pilots WHERE auth_hash=? UNION ALL SELECT p.id,p.guild,p.last_seen,0 primary_device FROM pilots p JOIN devices d ON d.pilot=p.id WHERE d.auth_hash=?',hash,hash).first()
  if(!pilot)return fail('auth',401)
  const id=pilot.id
  if(path==='/v1/me' && verb==='DELETE'){
    if(!pilot.primary_device)return fail('owner_only',403)
    await db(env,'DELETE FROM pilots WHERE id=?',id).run()
    return json({deleted:true})
  }
  if(now()-pilot.last_seen > 86400000)await db(env,'UPDATE pilots SET last_seen=? WHERE id=?',now(),id).run()
  if(path.startsWith('/v2/'))return vault(env,pilot,path,verb,body)
  if(path==='/v1/me' && verb==='GET')return profile(env,id)
  if(path.startsWith('/v1/board/')&&verb==='GET')return board(env,path.slice(10))
  if(verb!=='POST')return fail('missing',404)
  if(path==='/v1/progress'){
    // A private personal snapshot. This table never contributes to ranking.
    const keys=['clears','beacons','draws','discoveries','bestKills']
    if(Object.keys(body).length!==keys.length || !keys.every(k=>Number.isSafeInteger(body[k])&&body[k]>=0&&body[k]<=10000000)
      ||body.clears>10 || body.beacons>7 || body.discoveries>5000)return fail('progress')
    await db(env,'UPDATE pilots SET progress=? WHERE id=?',JSON.stringify({...body,savedAt:now()}),id).run()
    return profile(env,id)
  }
  if(path==='/v1/guild/create'){
    if(pilot.guild)return fail('in_guild',409)
    const group=hex(5),invite=code(),time=now()
    const r=await env.DB.batch([
      db(env,'INSERT INTO guilds SELECT ?,?,? WHERE EXISTS(SELECT 1 FROM pilots WHERE id=? AND guild IS NULL)',group,invite,time,id),
      db(env,'UPDATE pilots SET guild=?,joined=? WHERE id=? AND guild IS NULL',group,time,id)])
    if(!r[1].meta.changes)return fail('in_guild',409)
    return profile(env,id)
  }
  if(path==='/v1/guild/join'){
    if(pilot.guild)return fail('in_guild',409)
    if(!valid(body.code))return fail('invite')
    const r=await db(env,'UPDATE pilots SET guild=(SELECT id FROM guilds WHERE invite=?),joined=? WHERE id=? AND guild IS NULL AND EXISTS(SELECT 1 FROM guilds WHERE invite=? AND (SELECT count(*) FROM pilots WHERE guild=guilds.id)<30)',body.code,now(),id,body.code).run()
    return r.meta.changes?profile(env,id):fail('no_guild',404)
  }
  if(path==='/v1/guild/leave'){
    await db(env,'UPDATE pilots SET guild=NULL,joined=NULL WHERE id=?',id).run()
    return profile(env,id)
  }
  if(path==='/v1/guild/rotate'){
    if(!pilot.guild)return fail('not_member',403)
    const r=await db(env,'UPDATE guilds SET invite=? WHERE id=? AND (SELECT id FROM pilots WHERE guild=? ORDER BY joined,id LIMIT 1)=?',code(),pilot.guild,pilot.guild,id).run()
    return r.meta.changes?profile(env,id):fail('leader_only',403)
  }
  if(path==='/v1/rooms/create'||path==='/v1/rooms/join'){
    const create=path.endsWith('create')
    if(create&&!Object.hasOwn(MODES,body.mode))return fail('mode')
    const name=create?code():body.code
    if(!valid(name))return fail('room')
    return env.ROOMS.get(env.ROOMS.idFromName(name)).fetch('https://internal/join',{method:'POST',
      body:JSON.stringify({id,create,mode:body.mode,name})})
  }
  return fail('missing',404)
}
export default {
  async fetch(req,env){
    const origin=req.headers.get('Origin')
    if(origin && origin!==new URL(req.url).origin && origin!==SITE && origin!=='https://localhost' && origin!=='capacitor://localhost')return fail('origin',403)
    let result
    try{result=req.method==='OPTIONS'?new Response(null,{status:204}):await route(req,env)}catch{return fail('unavailable',503)}
    if(!origin||result.status===101)return result
    const res=new Response(result.body,result)
    for(const [k,v] of Object.entries({'Access-Control-Allow-Origin':origin,'Access-Control-Allow-Headers':'Content-Type,Authorization','Access-Control-Allow-Methods':'GET,POST,DELETE,OPTIONS','Vary':'Origin'}))res.headers.set(k,v)
    return res
  },
  async scheduled(_event,env) {
    await env.DB.batch([
      db(env,'DELETE FROM pairing WHERE expires<=?',now()),
      db(env,'DELETE FROM scores WHERE ended < ?',now()-30*86400000),
      db(env,'DELETE FROM bosses WHERE day < ?',period(now()-30*86400000).day),
      db(env,'DELETE FROM pilots WHERE last_seen < ?',now()-90*86400000)])
  }
}

// One durable room per random invite. No chat, names or persistent device IDs
// are shared. Room tickets expire after one WebSocket handshake.
export class BattleRoom {
  constructor(ctx,env) {
    this.ctx=ctx
    this.env=env
    this.store=ctx.storage
    ctx.blockConcurrencyWhile(async()=>{this.r=await this.store.get('room')})
  }
  locked(task){return this.ctx.blockConcurrencyWhile(task)}
  async save(){
    const r=this.r
    const wake=r.battle&&!r.settled ? now()+10000 : r.expire
    await this.store.transaction(async tx=>{
      await tx.put('room',r)
      await tx.setAlarm(Math.min(wake,r.expire))
    })
  }
  connected(id){
    return this.ctx.getWebSockets(id).some(s=>s.readyState===1)
  }
  // Tickets that never became sockets must not block the whole lobby.
  // Never evict a combatant from a match that has already started.
  pruneLobby(at){
    const r=this.r
    if(!r||r.battle)return
    r.missing??={}
    r.players=r.players.filter(id=>{
      if(this.connected(id)){delete r.missing[id];return true}
      const deadline=r.tickets[id]?.until??r.missing[id]
      if(!deadline || deadline>at)return true
      delete r.tickets[id];delete r.missing[id]
      return false
    })
  }
  async fetch(req){
    return this.locked(async()=>{
      if(this.r && this.r.expire<=now())await this.closeRoom()
      if(req.method==='POST'){
        const {create,id,mode,name}=await req.json()
        if(create && this.r)return fail('collision',409)
        if(!create && !this.r)return fail('no_room',404)
        if(create)this.r={name,mode,battleId:hex(16),players:[],tickets:{},expire:now()+180000}
        const r=this.r
        this.pruneLobby(now())
        if(!r.players.includes(id)){
          if(r.battle || r.players.length>=MODES[r.mode])return fail('full',409)
          r.players.push(id)
        }
        const ticket=hex(24)
        r.tickets[id]={ticket,until:now()+30000}
        await this.save()
        return json({code:name,mode:r.mode,ticket})
      }
      if(!this.r)return fail('no_room',404)
      const r=this.r
      const list=(req.headers.get('sec-websocket-protocol')||'').split(',').map(v=>v.trim())
      const id=Object.keys(r.tickets).find(k=>r.tickets[k].until>now() && list.includes('seat-'+r.tickets[k].ticket))
      if(!id||!list.includes('rift-v1'))return fail('ticket',403)
      delete r.tickets[id]
      for(const old of this.ctx.getWebSockets(id)){try{old.close(4001,'replaced')}catch{}}
      const [client,server]=Object.values(new WebSocketPair())
      this.ctx.acceptWebSocket(server,[id])
      server.serializeAttachment({id})
      if(r.missing)delete r.missing[id]
      this.startClock()
      await this.save()
      this.push()
      return new Response(null,{status:101,webSocket:client,headers:{'Sec-WebSocket-Protocol':'rift-v1'}})
    })
  }
  push(){
    const r=this.r
    if(!r)return
    const b=r.battle
    const data={code:r.name,mode:r.mode,active:!!b,ends:r.expire,time:now(),v:2,
      players:r.players.map(id=>({id,online:this.connected(id)})),
      ...(b?frame(b):{result:''}),awards:r.settled||[],world:r.world}
    const wire=JSON.stringify(data)
    for(const s of this.ctx.getWebSockets())if(s.readyState===1)try{s.send(wire)}catch{}
  }
  startClock(){
    if(this.timer||!this.r?.battle||this.r.battle.result)return
    this.last=now()
    this.total=0
    this.timer=setInterval(()=>this.run(),STEP)
  }
  stopClock(){
    if(this.timer)clearInterval(this.timer)
    this.timer=null
  }
  async run(){
    if(this.stepping)return
    const r=this.r,b=r?.battle
    if(!b || b.result)return this.stopClock()
    if(!r.players.some(id=>this.connected(id))){
      this.stopClock()
      return
    }
    this.stepping=true
    try{
      const t=now()
      if(t>=r.expire)return await this.closeRoom()
      this.total+=Math.max(0,Math.min(300,t-this.last))
      this.last=t
      const prev=b.t
      while(this.total>=STEP&&!b.result){tick(b);this.total-=STEP}
      if(b.result){
        this.stopClock()
        r.ended=now()
        await this.save()
        await this.finish()
        return
      }
      if(Math.floor(prev/100)!==Math.floor(b.t/100))this.push()
      if(Math.floor(prev/2500)!==Math.floor(b.t/2500))await this.save()
    }finally{this.stepping=false}
  }
  async webSocketMessage(ws,raw){
    const r=this.r
    if(!r||ws.readyState!==1)return
    if(typeof raw!=='string'||raw.length>256)return ws.close(1008,'invalid')
    const bucket=ws.deserializeAttachment()
    if(!bucket.at||now()-bucket.at>1000){bucket.at=now();bucket.count=0}
    if(++bucket.count>32)return ws.close(1008,'rate')
    ws.serializeAttachment(bucket)
    const id=bucket.id
    if(!r.players.includes(id))return ws.close(1008,'seat')
    let msg
    try{msg=JSON.parse(raw)}catch{return ws.close(1008,'format')}
    if(msg?.op==='input'&&r.battle&&!r.battle.result){
      input(r.battle,id,msg)
      this.startClock()
      return
    }
    if(msg?.op==='start' && !r.battle && id===r.players[0] && r.players.length>=2 && r.players.every(p=>this.connected(p))){
      r.battle=createBattle(r.mode,r.players,crypto.getRandomValues(new Uint32Array(1))[0]%30000)
      r.expire=now()+210000
      if(r.mode==='raid')r.world=await this.readWorld()
      await this.save()
      this.push()
      this.startClock()
    }else if(msg?.op==='leave'&&!r.battle){
      r.players=r.players.filter(p=>p!==id)
      delete r.tickets[id]
      ws.close(1000,'left')
      if(!r.players.length)return this.closeRoom()
      await this.save()
      this.push()
    }
  }
  async readWorld(){
    const day=period(now()).day
    const damage=(await db(this.env,'SELECT damage FROM bosses WHERE day=?',day).first())?.damage||0
    return {tier:1+Math.floor(damage/DAY_HP),hp:DAY_HP-damage%DAY_HP,max:DAY_HP}
  }
  async finish(){
    const r=this.r,{week,day}=period(r.ended)
    const points=awards(r.battle)
    // Joining a guild later cannot transfer previous scores. Ignore missing pilots.
    if(points.length)await this.env.DB.batch(points.map(p=>db(this.env,
      'INSERT OR IGNORE INTO scores(battle,pilot,guild,mode,points,won,week,day,ended) SELECT ?,id,guild,?,?,?,?,?,? FROM pilots WHERE id=?',
      r.battleId,r.mode,p.points,p.won,week,day,r.ended,p.id)))
    if(r.mode==='raid')r.world=await this.readWorld()
    r.settled=points
    r.expire=now()+90000
    await this.save()
    this.push()
  }
  async alarm(){
    return this.locked(async()=>{
      const r=this.r
      if(!r || r.expire<=now())return this.closeRoom()
      if(r.battle?.result && !r.settled)return this.finish()
      if(r.battle&&!r.battle.result&&r.players.some(id=>this.connected(id)))this.startClock()
      await this.save()
    })
  }
  async closeRoom(){
    this.stopClock()
    for(const s of this.ctx.getWebSockets())try{s.close(1000,'expired')}catch{}
    this.r=undefined
    await this.store.deleteAlarm()
    await this.store.deleteAll()
  }
  async webSocketClose(ws,code){
    const id=ws.deserializeAttachment()?.id
    try{ws.close(code===1000?1000:4000,'closed')}catch{}
    const r=this.r
    if(!r||!r.players.includes(id)||this.connected(id))return
    if(!r.battle){
      r.missing??={}
      r.missing[id]=now()+30000
      await this.save()
    }else if(!r.battle.result){
      const p=r.battle.seats.find(a=>a.id===id)
      if(p){p.ax=p.ay=0;p.until=p.engagedUntil=0}
      await this.save()
    }
    this.push()
  }
  webSocketError(ws){try{ws.close(4000,'lost')}catch{};this.push()}
}
