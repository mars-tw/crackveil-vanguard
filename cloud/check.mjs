// Node 24. Creates throwaway anonymous pilots, then deletes only those pilots.
import assert from 'node:assert/strict'
import {writeFileSync,readFileSync,existsSync,unlinkSync} from 'node:fs'
const url=process.argv[2], file=process.argv[3]
if(!file || !/^https:\/\/crackveil-live\.[a-z0-9-]+\.workers\.dev$|^http:\/\/127\.0\.0\.1:\d+$/.test(url))throw Error('Use a test endpoint and a private temporary file')
if(url.startsWith('https:'))throw Error('Run the synthetic raid on an isolated local database')
const clients=[],open=new Set()
async function req(user,path,body,status=200) {
  const response=await fetch(url+'/v1/'+path,{method:body==='delete'?'DELETE':body?'POST':'GET',
    headers:{'Content-Type':'application/json',...(user?{Authorization:'Bearer '+user.token}:{})},
    body:body&&body!=='delete'?JSON.stringify(body):undefined,signal:AbortSignal.timeout(18000)})
  const result=await response.json()
  if(response.status!==status)throw Error([path,response.status,result.error||'unexpected'].join(' '))
  return result
}
function conn(entry){
 const socket=new WebSocket(url.replace(/^http/,'ws')+'/play/'+entry.code,['rift-v1','seat-'+entry.ticket])
 open.add(socket)
 let state,failed=false
 socket.onmessage=e=>{state=JSON.parse(e.data)}
 socket.onerror=()=>{failed=true}
 socket.onclose=()=>open.delete(socket)
 return {close(){socket.close()},send(obj){socket.send(JSON.stringify(obj))},
 async read(fn){let start=Date.now()
 while(!failed&&Date.now()-start<11500){
  if(state&&fn(state))return state
  await new Promise(r=>setTimeout(r,40))
 }
 throw Error((failed?'connection failed':'timeout')+' '+entry.mode+' '+JSON.stringify([state?.active,state?.turn,state?.result]))}}
}
async function session(mode,crew){
 const room=await req(crew[0],'rooms/create',{mode})
 const entries=[room]
 for(const player of crew.slice(1))entries.push(await req(player,'rooms/join',{code:room.code}))
 const group=entries.map(conn)
 const all=await group[0].read(s=>s.players.length===crew.length&&s.players.every(p=>p.online))
 assert.equal(all.active,false)
 if(mode==='duo'){
   await req(clients[2],'rooms/join',{code:room.code},409)
   group[1].close()
   await group[0].read(s=>s.players[1].online===false)
   group[1]=conn(await req(crew[1],'rooms/join',{code:room.code}))
   await group[0].read(s=>s.players[1].online)
 }
 group[0].send({op:'start'})
 let s=await group[0].read(s=>s.active)
 for(let turn=1;turn<=12&&!s.result;turn++){
   assert.equal(s.turn,turn)
   for(let i=0;i<group.length;i++){
     const pick=mode==='duel'?i%2:(s.sign+(i===0?0:1))%3
     group[i].send({op:'move',turn,pick})
     if(!i && turn===1){
       group[i].send({op:'move',turn,pick:(pick+1)%3})
       const opponent=await group[1].read(s=>s.players[0].ready)
       assert.equal(opponent.seats[0].last,-1)
       assert.equal('moves' in opponent,false)
     }
   }
   s=await group[0].read(s=>s.turn>turn||s.result)
 }
 assert.equal(s.result,mode==='duel'?'p2':'win')
 assert.equal(s.awards.length,crew.length)
 if(mode==='raid')assert.ok(s.world.hp<s.world.max||s.world.tier>1)
 for(const c of group)c.close()
 console.log(mode,'passed',crew.length,'pilots',s.turn,'turns',s.result)
}
async function cleanup(){
 if(!existsSync(file))return
 const pending=JSON.parse(readFileSync(file,'utf8'))
 for(const c of pending){
   try{await req(c,'me','delete')}catch(e){if(!e.message.includes('401'))throw e}
   await req(c,'me',null,401)
 }
 unlinkSync(file)
}
if(existsSync(file))throw Error('Choose an unused private temporary file')
try{
 await req(null,'me',null,401)
 for(let i=0;i<4;i++){clients.push(await req(null,'enroll',{},201));writeFileSync(file,JSON.stringify(clients),{mode:0o600})}
 const [a,b,c,d]=clients
 await req(a,'progress',{points:1000},400)
 await req(a,'progress',{clears:1,beacons:3,draws:4,discoveries:2,bestKills:39})
 assert.equal((await req(a,'me')).progress.draws,4)
 assert.equal((await req(b,'me')).progress,null)
 const club=await req(a,'guild/create',{})
 const joined=await req(b,'guild/join',{code:club.guild.invite})
 assert.equal(joined.roster.length,2)
 await req(b,'guild/rotate',{},403)
 const rotated=await req(a,'guild/rotate',{})
 await req(c,'guild/join',{code:club.guild.invite},404)
 await req(c,'guild/join',{code:rotated.guild.invite})
 await req(a,'guild/leave',{})
 assert.equal((await req(b,'me')).roster[0],b.id)
 await session('duo',[a,b]);await session('duel',[c,d]);await session('raid',clients)
 for(const mode of ['duo','duel','raid','guild']){
   const rank=await req(b,'board/'+mode)
   assert.ok(rank.rows.some(p=>p.id===(mode==='guild'?club.guild.id:mode==='duel'?d.id:b.id)))
   assert.ok(rank.rows.every(p=>!('invite' in p)&&!('token' in p)))
 }
 assert.ok((await req(b,'me')).scores.every(s=>s.games===1))
 console.log('PASS profile isolation, reconnect, sealed actions, four weekly boards, guild membership, leadership, and exactly one score')
}finally{
 for(const ws of open)ws.close()
 await cleanup()
 console.log('test accounts removed')
}
