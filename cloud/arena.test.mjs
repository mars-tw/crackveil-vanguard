// Run with node --test cloud/arena.test.mjs. No network or persistent IDs.
import test from 'node:test'
import assert from 'node:assert/strict'
import {createBattle,input,tick,frame,awards} from './rules.mjs'
import {BattleRoom} from './worker.mjs'
const step=(b,n)=>{for(let i=0;i<n;i++)tick(b)}
const tap=(b,p,kv={})=>input(b,p.id,{op:'input',seq:p.seq+1,x:0,y:0,...kv})
function duel(){
 const battle=createBattle('duel',['a','b'],42)
 const [p,q]=battle.seats
 q.x=p.x+100
 return [battle,p,q]
}
test('a single ready pulse wins priority at every auto-fire phase',()=>{
 for(let phase=0;phase<14;phase++){
  const [b,p,q]=duel()
  q.next=99999
  step(b,phase)
  const at=b.t
  assert.equal(tap(b,p,{burst:true}),true)
  assert.equal(p.burst,at+5000)
  step(b,3)
  assert.equal(b.events.length,0)
  tap(b,p,{burst:true})
  step(b,1)
  assert.equal(b.events.filter(x=>x[4]==='burst').length,1)
  assert.equal(p.burst,at+5000)
  assert.equal(p.surge,false)
  if(phase>0&&phase<=4)assert.equal(q.hp,96)
 }
})
test('mutual KO and dodges do not depend on host seat',()=>{
 for(const swapped of [false,true]){
  const [b,p,q]=duel()
  if(swapped)b.seats.reverse()
  p.hp=q.hp=23
  tap(b,p,{burst:true});tap(b,q,{burst:true});step(b,4)
  assert.equal(b.result,'tie')
  assert.equal(p.damage,23);assert.equal(q.damage,23)
  const [arena,a,c]=duel()
  if(swapped)arena.seats.reverse()
  tap(arena,a,{burst:true});tap(arena,c,{dash:true,x:1})
  step(arena,4);assert.equal(c.hp,120)
 }
})
test('old cooldown flags and neutral heartbeats never earn a whole match',()=>{
 const [b,p,q]=duel()
 q.x=630
 tap(b,p,{dash:true}); tap(b,q,{burst:true})
 for(let i=0;i<65;i++){tap(b,p);tap(b,q);step(b,2)}
 assert.ok(p.active<=1000&&q.active<=1000)
 b.result='tie'
 assert.deepEqual(awards(b),[])
})
test('dead teammate rescue rewards proximity, cannot stack, can be interrupted',()=>{
 function round(near,helpers,leave){
  const b=createBattle('raid',['p','a','b','c'],1)
  const [p,...crew]=b.seats
  Object.assign(p,{hp:0,respawn:5000,x:130,y:360})
  for(const [i,h] of crew.entries())Object.assign(h,{x:i<helpers?130+near:500,y:360,inv:99999})
  b.mobs[0].hp=50000
  while(p.hp===0&&b.t<5200){
   if(leave&&b.t===leave)for(const ally of crew)ally.x=510
   tick(b)
  }
  assert.equal(p.hp,80)
  assert.equal(frame(b).actors[0][13],0)
  return b.t
 }
 assert.equal(round(93,3),5000)
 assert.equal(round(92,1),2500)
 assert.equal(round(20,3),2500)
 assert.equal(round(20,2,900),4100)
})
test('abandoned tickets release lobby space but do not remove a live fighter',()=>{
 const room=Object.create(BattleRoom.prototype)
 room.r={players:['owner','pending','member','gone'],tickets:{pending:{until:199}},missing:{member:500,gone:200}}
 room.connected=id=>id==='owner'
 room.pruneLobby(200)
 assert.deepEqual(room.r.players,['owner','member'])
 room.r.battle={}
 room.pruneLobby(600)
 assert.deepEqual(room.r.players,['owner','member'])
})
