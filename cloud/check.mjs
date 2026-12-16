// Node 24, to run against a disposable local D1 database.
import assert from 'node:assert/strict'
import {randomBytes,createHash} from 'node:crypto'
import {createBattle,tick,input,frame,awards} from './rules.mjs'
const url=process.argv[2]
if(!/^http:\/\/127\.0\.0\.1:\d+$/.test(url))throw Error('Pass a local test Worker URL')
const keys=[],sockets=[]
async function api(user,path,data,status=200){
 const res=await fetch(url+'/'+path,{method:data==='delete'?'DELETE':data?'POST':'GET',
   body:data&&data!=='delete'?JSON.stringify(data):undefined,headers:{'Content-Type':'application/json',...(user?{Authorization:'Bearer '+user.token}:{})}})
 const obj=await res.json()
 assert.equal(res.status,status,path+' '+(obj.error||'unexpected status'))
 return obj
}
const hash=x=>createHash('sha256').update(x).digest('hex')
const save=(base)=>{let blob=randomBytes(128).toString('base64');return{base,blob,digest:hash(blob)}}
const wait=n=>new Promise(r=>setTimeout(r,n))
function connect(entry){
 const socket=new WebSocket(url.replace(/^http/,'ws')+'/play/'+entry.code,['rift-v1','seat-'+entry.ticket]);sockets.push(socket)
 let s;socket.onmessage=e=>{s=JSON.parse(e.data)}
 return {socket,read:()=>s,send:o=>socket.send(JSON.stringify(o)),async until(fn){
 const start=Date.now();while(!s||!fn(s)){if(Date.now()-start>9000)throw Error('wait: '+entry.mode);await wait(30)}
 return s}}
}
function simulate(mode,seed){
 const b=createBattle(mode,['a','b'],seed)
 let k=0
 for(;!b.result&&k<3100;k++){
  for(const p of b.seats) {
   const foe=(mode==='duel'?b.seats:b.mobs).filter(q=>q!==p&&q.hp>0).sort((a,c)=>Math.hypot(p.x-a.x,p.y-a.y)-Math.hypot(p.x-c.x,p.y-c.y))[0]
   if(!foe)continue
   const dx=foe.x-p.x,dy=foe.y-p.y,len=Math.hypot(dx,dy)||1
   const scale=mode==='duel'&&p.id==='b'?0.08:len>95?1:len<55?-0.45:0
   input(b,p.id,{op:'input',seq:k+1,x:scale*dx/len,y:scale*dy/len,burst:len<111&&!(mode==='duel'&&p.id==='b'),dash:false})
  }
  tick(b)
  assert.ok(b.seats.every(p=>p.hp>=0&&p.x>=0&&p.x<=720&&p.y>=0&&p.y<=480))
 }
 assert.ok(b.result)
 assert.equal(awards(b).length,2)
 return b
}
for(const mode of ['duo','duel','raid']){
 const sessions=Array.from({length:20},(_,i)=>simulate(mode,i))
 console.log(mode,'20 simulations',sessions.filter(s=>['win','p1'].includes(s.result)).length,'wins, seconds',sessions[0].t/1000)
}
let proof=createBattle('duel',['a','b'],0)
input(proof,'a',{op:'input',seq:1,x:1,y:0,dash:true})
const dash=proof.seats[0].dash
assert.equal(input(proof,'a',{op:'input',seq:1,x:-1,y:0,dash:true}),false)
assert.equal(input(proof,'a',{op:'input',seq:2,x:80,y:0}),false)
for(let i=0;i<14;i++)tick(proof)
assert.equal(proof.seats[0].dash,dash);assert.equal(proof.seats[0].dx,0)
try{
 for(let i=0;i<4;i++)keys.push(await api(null,'v1/enroll',{},201))
 const [a,b,c,d]=keys
 await api(null,'v2/save',null,401)
 const item=save(0)
 await api(a,'v2/save',item)
 assert.equal((await api(a,'v2/save')).blob,item.blob)
 await api(b,'v2/save',null,404)
 const pair={proof:randomBytes(32).toString('hex'),sealed:randomBytes(128).toString('base64')}
 await api(a,'v2/pair',pair)
 const child=await api(null,'v2/pair/claim',{proof:pair.proof})
 assert.equal(child.sealed,pair.sealed)
 assert.equal(child.id,a.id)
 await api(null,'v2/pair/claim',{proof:pair.proof},404)
 assert.equal((await api(child,'v2/save')).blob,item.blob)
 const writes=await Promise.all([a,child].map(user=>fetch(url+'/v2/save',{method:'POST',headers:{'Content-Type':'application/json',Authorization:'Bearer '+user.token},body:JSON.stringify(save(1))})))
 assert.deepEqual(writes.map(r=>r.status).sort(),[200,409])
 await api(child,'v1/me','delete',403);await api(a,'v2/revoke',{});await api(child,'v2/head',null,401)
 console.log('sync passed: protected read, atomic 409, one-use pairing, revocation')
 const g=await api(a,'v1/guild/create',{})
 await api(b,'v1/guild/join',{code:g.guild.invite})
 await api(b,'v1/guild/rotate',{},403)
 const rotated=await api(a,'v1/guild/rotate',{})
 await api(c,'v1/guild/join',{code:g.guild.invite},404)
 await api(c,'v1/guild/join',{code:rotated.guild.invite})
 for(const strategy of ['duo','duel','raid','orbit']){
   const orbit=strategy==='orbit'
   const mode=orbit?'raid':strategy
   const roster=mode==='raid'?keys:[a,b]
   const room=await api(a,'v1/rooms/create',{mode}),players=[connect(room)]
   for(const member of roster.slice(1))players.push(connect(await api(member,'v1/rooms/join',{code:room.code})))
   const ready=s=>s.players.length===roster.length&&s.players.every(p=>p.online)
   await players[0].until(ready)
   players[0].send({op:'start'})
   const state=await players[0].until(s=>s.active)
   const origin=state.actors[0][1]
   for(let i=0;i<12;i++){
     players[0].send({op:'input',x:1,y:0,dash:i===2,seq:i+1})
     players[1].send({op:'input',x:-1,y:0,seq:i+1})
     await wait(105)
   }
   const l=players[1].read()
   assert.ok(l.actors[0][1]>origin+65&&l.t>=800)
   if(mode==='duo'){
     const mob=l.actors.find(t=>t[5]>=10)
     assert.ok(mob)
     players[1].socket.close()
     await players[0].until(s=>s.players[1].online===false)
     players[1]=connect(await api(b,'v1/rooms/join',{code:room.code}))
     await players[1].until(s=>s.active&&s.t>=l.t)
   }
   console.log('shared arena',mode,'seats',l.players.length,'delta',l.actors[0][1]-origin)
   const startTime=Date.now()
   let turn=24
   while(!players[0].read().result&&Date.now()-startTime<150000){
     for(let i=0;i<players.length;i++){
       const game=players[i].read()
       if(!game?.actors || game.result)continue
       const actor=game.actors.find(x=>x[0]===roster[i].id)
       const range=q=>Math.hypot(actor[1]-q[1],actor[2]-q[2])
       const enemy=game.actors.filter(q=>q[3]>0&&q[0]!==actor[0]&&(mode==='duel'||q[5]>=10)).sort((a,b)=>range(a)-range(b))[0]
       if(!enemy)continue
       const dist=range(enemy)||1
       const drive=orbit?Math.max(-1,Math.min(1,(dist-145)/45)):dist>85?1:dist<55?-0.45:0.13
       const side=orbit?0.81:0,dx=(enemy[1]-actor[1])/dist,dy=(enemy[2]-actor[2])/dist
       const cap=Math.max(1,Math.hypot(drive,side))
       players[i].send({op:'input',seq:turn,x:(dx*drive-dy*side)/cap,y:(dy*drive+dx*side)/cap,burst:dist<114 && !(mode==='duel'&&i===1)})
     }
     turn++
     await wait(95)
   }
   const final=await Promise.all(players.map(p=>p.until(s=>s.result)))
   assert.equal(new Set(final.map(x=>x.result)).size,1)
   assert.equal(new Set(final.map(x=>JSON.stringify(x.actors))).size,1)
   assert.equal(final[0].awards.length,players.length)
   if(mode==='duo')assert.equal(final[0].wave,3)
   if(mode==='raid')assert.ok(final[0].world.hp<5000)
   assert.equal(new Set(final.map(x=>JSON.stringify(x.awards))).size,1)
   console.log('finished',strategy,final[0].result,final[0].t,'awards',final[0].awards.length)
   for(const p of players)p.socket.close()
 }
 for(const mode of ['duo','duel','raid','guild']){
   const b=await api(a,'v1/board/'+mode)
   assert.ok(b.rows.some(row=>row.id===(mode==='guild'?rotated.guild.id:a.id)))
 }
 console.log('four ladders verified')
}finally{
 for(const s of sockets)s.close()
 for(const p of keys)await api(p,'v1/me','delete')
}