import {MODES,DAY_HP,period,createBattle,omen,settle,awards} from './rules.mjs'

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
async function route(req,env) {
  const path=new URL(req.url).pathname
  const verb=req.method
  if(path==='/health' && verb==='GET')return json({game:'crackveil-vanguard',protocol:1,version:'R98'})
  const ip=req.headers.get('cf-connecting-ip')||'local'
  if(env.GATE && !(await env.GATE.limit({key:ip})).success)return fail('slow_down',429)
  if(path.startsWith('/play/') && verb==='GET' && req.headers.get('Upgrade')?.toLowerCase()==='websocket'){
    const room=path.slice(6)
    if(!valid(room))return fail('room')
    return env.ROOMS.get(env.ROOMS.idFromName(room)).fetch(req)
  }
  if(!path.startsWith('/v1/'))return fail('missing',404)
  let body={}
  if(verb==='POST'){
    if(!req.headers.get('Content-Type')?.startsWith('application/json'))return fail('format',415)
    const size=Number(req.headers.get('content-length'))
    if(!Number.isSafeInteger(size)||size<2||size>1536)return fail('size',413)
    try{body=await req.json()}catch{return fail('json')}
    if(!body || Array.isArray(body)||typeof body!=='object')return fail('format')
  }
  if(verb==='POST' && path==='/v1/enroll'){
    if(env.JOIN && !(await env.JOIN.limit({key:ip})).success)return fail('slow_down',429)
    const token=hex(32),id=hex(6)
    await db(env,'INSERT INTO pilots (id,auth_hash,created,last_seen) VALUES (?,?,?,?)',id,await digest(token),now(),now()).run()
    return json({id,token},201)
  }
  const auth=req.headers.get('Authorization')||''
  if(!/^Bearer [a-f0-9]{64}$/.test(auth))return fail('auth',401)
  const pilot=await db(env,'SELECT id,guild,last_seen FROM pilots WHERE auth_hash=?',await digest(auth.slice(7))).first()
  if(!pilot)return fail('auth',401)
  const id=pilot.id
  if(path==='/v1/me' && verb==='DELETE'){
    await db(env,'DELETE FROM pilots WHERE id=?',id).run()
    return json({deleted:true})
  }
  if(now()-pilot.last_seen > 86400000)await db(env,'UPDATE pilots SET last_seen=? WHERE id=?',now(),id).run()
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
    const wake=r.battle&&!r.battle.result ? (r.revealAt||r.deadline) : r.expire
    await this.store.transaction(async tx=>{
      await tx.put('room',r)
      await tx.setAlarm(Math.min(wake,r.expire))
    })
  }
  connected(id){
    return this.ctx.getWebSockets(id).some(s=>s.readyState===1)
  }
  async fetch(req){
    return this.locked(async()=>{
      if(this.r && this.r.expire<=now())await this.closeRoom()
      if(req.method==='POST'){
        const {create,id,mode,name}=await req.json()
        if(create && this.r)return fail('collision',409)
        if(!create && !this.r)return fail('no_room',404)
        if(create)this.r={name,mode,battleId:hex(16),players:[],tickets:{},expire:now()+180000,moves:{}}
        const r=this.r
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
      await this.save()
      this.push()
      return new Response(null,{status:101,webSocket:client,headers:{'Sec-WebSocket-Protocol':'rift-v1'}})
    })
  }
  push(){
    const r=this.r
    if(!r)return
    const b=r.battle
    const data={code:r.name,mode:r.mode,active:!!b,ends:r.deadline||r.expire,time:now(),
      players:r.players.map(id=>({id,online:this.connected(id),ready:Object.hasOwn(r.moves,id)})),
      turn:b?.turn||0,phase:b?.phase||0,team:b?.team,boss:b?.boss,sign:b?omen(b):-1,
      seats:b?.seats||[],log:b?.log||'',result:b?.result||'',awards:r.settled||[],world:r.world}
    const wire=JSON.stringify(data)
    for(const ws of this.ctx.getWebSockets())if(ws.readyState===1)try{ws.send(wire)}catch{}
  }
  async webSocketMessage(ws,raw){
    return this.locked(async()=>{
      if(!this.r||ws.readyState!==1)return
      const r=this.r,{id}=ws.deserializeAttachment()
      if(typeof raw!=='string'||raw.length>160)return ws.close(1008,'invalid')
      if(r.expire<=now())return this.closeRoom()
      const bucket=ws.deserializeAttachment()
      if(!bucket.at || now()-bucket.at>=1000){bucket.at=now();bucket.count=0}
      if(++bucket.count>12)return ws.close(1008,'rate')
      ws.serializeAttachment(bucket)
      let msg
      try{msg=JSON.parse(raw)}catch{return ws.close(1008,'format')}
      if(!r.players.includes(id))return ws.close(1008,'seat')
      if(msg?.op==='start' && !r.battle && id===r.players[0] && r.players.length>=2 && r.players.every(p=>this.connected(p))){
        r.battle=createBattle(r.mode,r.players,crypto.getRandomValues(new Uint32Array(1))[0]%30000)
        r.expire=now()+240000
        r.turnStart=now()
        r.deadline=r.turnStart+9500
        if(r.mode==='raid')r.world=await this.readWorld()
      } else if(msg?.op==='move' && r.battle && !r.battle.result && msg.turn===r.battle.turn &&
          [0,1,2].includes(msg.pick)&&!Object.hasOwn(r.moves,id)){
        if(now()>=r.deadline)return this.advance()
        r.moves[id]=msg.pick
        if(Object.keys(r.moves).length===r.players.length){
          // A simultaneous fast double-tap belongs to the same decision.
          const reveal=r.turnStart+900
          if(now()>=reveal)return this.advance()
          r.revealAt=reveal
        }
      } else if(msg?.op==='leave'&&!r.battle){
        r.players=r.players.filter(p=>p!==id)
        delete r.tickets[id]
        ws.close(1000,'left')
        if(!r.players.length)return this.closeRoom()
      } else return
      await this.save()
      this.push()
    })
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
  async advance(){
    const r=this.r
    settle(r.battle,r.moves)
    r.moves={}
    r.turnStart=now()
    delete r.revealAt
    r.deadline=r.turnStart+8500
    if(r.battle.result){
      r.ended=now()
      await this.store.put('room',r)
      await this.store.setAlarm(now()+5000)
      return this.finish()
    }
    if(r.mode==='raid')r.world=await this.readWorld()
    await this.save()
    this.push()
  }
  async alarm(){
    return this.locked(async()=>{
      const r=this.r
      if(!r || r.expire<=now())return this.closeRoom()
      if(r.battle?.result && !r.settled)return this.finish()
      if(r.battle&&!r.battle.result&&(r.revealAt||r.deadline)<=now())return this.advance()
      await this.save()
    })
  }
  async closeRoom(){
    for(const s of this.ctx.getWebSockets())try{s.close(1000,'expired')}catch{}
    this.r=undefined
    await this.store.deleteAlarm()
    await this.store.deleteAll()
  }
  webSocketClose(ws,code,reason){try{ws.close(code===1000?1000:4000,'closed')}catch{};this.push()}
  webSocketError(ws){try{ws.close(4000,'lost')}catch{};this.push()}
}
