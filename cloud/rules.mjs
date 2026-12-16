// Distances are in arena units. Only this module owns hits, clocks, and score.
export const MODES = {duo:2, duel:2, raid:4}
export const DAY_HP=5000, STEP=50, WIDTH=720, HEIGHT=480
export function period(timestamp){
  const d=new Date(timestamp+8*3600000),day=d.toISOString().slice(0,10)
  d.setUTCDate(d.getUTCDate()-(d.getUTCDay()+6)%7)
  return {day,week:d.toISOString().slice(0,10)}
}
const RESCUE_RANGE=92
// The cast belongs to the accepted command, even during auto-fire windup.
const BURST_DELAY=180, BURST_COOLDOWN=5000
const clamp=(x,a,b)=>Math.max(a,Math.min(b,x))
const distance=(a,b)=>Math.hypot(a.x-b.x,a.y-b.y)
const nearest=(actor,list)=>list.reduce((best,p)=>p.hp>0&&p!==actor&&(!best||distance(actor,p)<distance(actor,best))?p:best,null)
const unit=(x,y)=>{const len=Math.hypot(x,y)||1;return [x/len,y/len]}
function entity(id,x,y,hp,kind){
  return {id,x,y,hp,max:hp,kind,dx:0,dy:0,face:1,swing:0,fire:0,next:0,inv:0,hurt:0,dead:0}
}
export function createBattle(mode,ids,seed){
  if(!Object.hasOwn(MODES,mode)||ids.length<2||ids.length>MODES[mode]||new Set(ids).size!==ids.length)throw Error('roster')
  const b={mode,seed,t:0,limit:mode==='duel'?90000:mode==='raid'?120000:150000,
    wave:0,nextWave:0,result:'',mobs:[],shots:[],zones:[],counter:0,events:[],
    seats:ids.map((id,i)=>({...entity(id,mode==='duel'?(i?590:130):200+i*90,mode==='duel'?240:330,120,i),
      seq:0,until:0,engagedUntil:0,ax:0,ay:0,dash:0,burst:0,dashEnd:0,damage:0,kills:0,active:0,respawn:0}))}
  if(mode!=='duel')wave(b)
  return b
}
function wave(b) {
  b.wave++
  b.nextWave=0
  const raid=b.mode==='raid',boss=raid||b.wave===3
  const count=raid?1:3+b.wave
  for(let i=0;i<count;i++){
    const elite=boss&&i===0
    const kind=elite?16:[10,11,12][(i+b.wave+b.seed)%3]
    const x=elite?360:70+((i*155+b.seed*23)%580)
    const hp=elite?(raid?b.seats.length*480:215):[38,27,56][kind-10]+(b.wave-1)*7
    const m=entity('e'+(++b.counter),x,60+i%2*65,hp,kind)
    m.next=b.t+900+i*180
    m.slam=b.t+1800
    b.mobs.push(m)
  }
}
// Inputs are time-limited intents. Coordinates, hits and balances are never accepted.
export function input(b,id,msg){
  const p=b.seats.find(p=>p.id===id)
  if(!p||b.result||p.hp<=0||msg.op!=='input'||!Number.isSafeInteger(msg.seq)||msg.seq<=p.seq||
     !Number.isFinite(msg.x)||!Number.isFinite(msg.y)||Math.abs(msg.x)>1.001||Math.abs(msg.y)>1.001)return false
  p.seq=msg.seq
  const scale=Math.max(1,Math.hypot(msg.x,msg.y))
  p.ax=msg.x/scale;p.ay=msg.y/scale;p.until=b.t+450
  const dash=msg.dash===true&&b.t>=p.dash
  const burst=msg.burst===true&&b.t>=p.burst
  // A neutral heartbeat cannot keep earning activity once the player stops.
  if(dash||burst||Math.hypot(p.ax,p.ay)>=0.05)p.engagedUntil=b.t+1000
  if(dash){
    const [x,y]=Math.hypot(p.ax,p.ay)>0.05?unit(p.ax,p.ay):[p.face,0]
    p.dashX=x;p.dashY=y;p.dashEnd=b.t+180;p.inv=b.t+280;p.dash=b.t+2600
  }
  if(burst){
    // Manual input takes priority. Replace the windup, never spawn both attacks.
    p.burst=b.t+BURST_COOLDOWN;p.fire=b.t+BURST_DELAY;p.surge=true;p.swing=b.t+500;p.next=b.t+500
  }
  return true
}
function move(p,x,y,speed){
  p.dx=x*speed;p.dy=y*speed
  p.x=clamp(p.x+p.dx*STEP/1000,21,WIDTH-21)
  p.y=clamp(p.y+p.dy*STEP/1000,32,HEIGHT-20)
  if(Math.abs(x)>0.05)p.face=Math.sign(x)
}
function hit(b,src,p,n){
  if(!p||p.hp<=0||p.inv>b.t)return
  const amount=Math.min(n,p.hp)
  p.hp-=amount;p.hurt=b.t+170
  if(src&&src.kind<4)src.damage+=amount
  if(!p.hp){
    p.dead=b.t;p.fire=0;p.surge=false;p.dx=p.dy=0;p.until=p.engagedUntil=0
    if(src&&src.kind<4)src.kills++
    if(p.kind<4&&b.mode!=='duel'){p.respawn=b.t+5000;p.ax=p.ay=0}
  }
}
function advancePlayer(b,p,foes,pulses){
  if(!p.hp){
    // A teammate who stays nearby halves the remaining wait. Helpers do not stack.
    if(p.respawn&&b.mode!=='duel'&&b.seats.some(q=>q.hp>0&&distance(q,p)<=RESCUE_RANGE)){
      p.respawn=Math.max(b.t,p.respawn-STEP)
    }
    if(p.respawn&&b.t>=p.respawn){
      p.hp=80;p.respawn=p.dead=0;p.inv=b.t+1500;p.x=300+p.kind*40;p.y=380;p.next=b.t+500
    }
    return
  }
  if(p.engagedUntil>=b.t)p.active+=STEP
  if(p.until<b.t)p.ax=p.ay=0
  if(p.dashEnd>b.t)move(p,p.dashX,p.dashY,520)
  else move(p,p.ax,p.ay,148)
  const target=nearest(p,foes)
  if(p.fire&&b.t>=p.fire){
    if(p.surge){
      pulses.push(p)
      b.events.push([p.x,p.y,128,b.t+350,'burst'])
      p.surge=false
    }else{
      const [x,y]=unit(p.tx-p.x,p.ty-p.y)
      b.shots.push({x:p.x,y:p.y,dx:x*350,dy:y*350,owner:p.id,expires:b.t+950})
    }
    p.fire=0
  }
  if(target&&b.t>=p.next&&!p.fire&&distance(p,target)<300){
    p.face=target.x<p.x?-1:1;p.tx=target.x;p.ty=target.y
    p.fire=b.t+175;p.next=b.t+700;p.swing=b.t+480
  }
}
function advanceMob(b,m){
  if(m.hp<=0)return
  const target=nearest(m,b.seats)
  if(!target)return
  const big=m.kind===16, d=distance(m,target), reach=big?73:44
  if(big&&b.t>=m.slam){
    for(const player of b.seats.filter(x=>x.hp>0)){
      b.zones.push({x:player.x,y:player.y,r:66,at:b.t+1150,id:m.id})
    }
    m.slam=b.t+(m.hp<m.max*0.45?2300:3400)
  }
  if(m.fire){
    if(b.t>=m.fire){
      for(const p of b.seats)if(distance(p,m)<=reach+7)hit(b,m,p,big?11:6)
      m.fire=0
    }
    return
  }
  if(m.swing>b.t)return
  const [x,y]=unit(target.x-m.x,target.y-m.y)
  move(m,x,y,d>reach-6?({10:62,11:104,12:47,16:55})[m.kind]:0)
  if(d<=reach&&b.t>=m.next){
    m.fire=b.t+200;m.swing=b.t+550;m.next=b.t+(big?1150:970)
  }
}
export function tick(b){
  if(b.result)return
  b.t+=STEP
  const duel=b.mode==='duel',raid=b.mode==='raid'
  b.events=b.events.filter(e=>e[3]>b.t)
  b.mobs=b.mobs.filter(m=>m.hp||b.t-m.dead<750)
  if(b.nextWave&&b.t>=b.nextWave)wave(b)
  // Resolve all casts after movement so a simultaneous KO cannot favor the host.
  const pulses=[]
  for(const p of b.seats)advancePlayer(b,p,duel?b.seats:b.mobs,pulses)
  for(const p of pulses)for(const f of duel?b.seats:b.mobs){
    if(f!==p&&distance(p,f)<=128)hit(b,p,f,duel?24:37)
  }
  for(const m of b.mobs)advanceMob(b,m)
  b.shots=b.shots.filter(s=>{
    s.x+=s.dx*STEP/1000;s.y+=s.dy*STEP/1000
    const src=b.seats.find(p=>p.id===s.owner)
    const p=(duel?b.seats:b.mobs).find(f=>f!==src&&f.hp&&distance(s,f)<(f.kind===16?36:22))
    if(p){hit(b,src,p,duel?9:14);return false}
    return b.t<s.expires && s.x>0&&s.x<WIDTH&&s.y>0&&s.y<HEIGHT
  })
  const hitByZone=new Set()
  b.zones=b.zones.filter(z=>{
    if(!b.mobs.some(m=>m.id===z.id&&m.hp))return false
    if(b.t<z.at)return true
    for(const p of b.seats)if(!hitByZone.has(p.id)&&distance(z,p)<=z.r){hitByZone.add(p.id);hit(b,null,p,14)}
    b.events.push([z.x,z.y,z.r,b.t+330,'slam'])
    return false
  })
  const live=b.seats.filter(p=>p.hp>0)
  if(duel){
    if(live.length<2||b.t>=b.limit)b.result=b.seats[0].hp===b.seats[1].hp?'tie':b.seats[0].hp>b.seats[1].hp?'p1':'p2'
  }else if(!b.mobs.some(m=>m.hp)){
    if(raid||b.wave===3)b.result='win'
    else if(!b.nextWave){
      b.nextWave=b.t+1250
      for(const p of live)p.hp=Math.min(p.max,p.hp+28)
    }
  }else if(!live.length||b.t>=b.limit)b.result='lost'
}
export function awards(b){
  if(!b.result||b.seats.filter(p=>p.active>=4000).length<2)return []
  return b.seats.flatMap((p,i)=>{
    if(p.active<4000)return []
    const won=Number(b.result==='win'||b.result==='p'+(i+1))
    const points=b.mode==='duel'?(won?30:b.result==='tie'?12:3):b.mode==='raid'?Math.min(2000,p.damage):p.kills*3+Math.floor(p.damage/10)+won*25
    return [{id:p.id,points,won}]
  })
}
export function frame(b){
  const actor=p=>[p.id,Math.round(p.x),Math.round(p.y),p.hp,p.max,p.kind,p.face,
    !p.hp?4:p.swing>b.t?2:p.hurt>b.t?3:Math.abs(p.dx)+Math.abs(p.dy)>2?1:0,
    p.inv>b.t?1:0,Math.max(0,p.dash-b.t||0),Math.max(0,p.burst-b.t||0),p.damage||0,p.seq||0,Math.max(0,p.respawn-b.t||0)]
  return {t:b.t,wave:b.wave,left:b.limit-b.t,actors:b.seats.concat(b.mobs).map(actor),
    shots:b.shots.map(s=>[Math.round(s.x),Math.round(s.y)]),zones:b.zones.map(z=>[z.x,z.y,z.r,z.at-b.t]),fx:b.events,
    result:b.result}
}
