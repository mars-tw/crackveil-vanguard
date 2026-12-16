// The client sends a move, never damage, rewards or a final score.
export const MODES = {duo:2, duel:2, raid:4}
export const DAY_HP = 5000
export function period(timestamp) {
  const d = new Date(timestamp + 8*3600000)
  const day = d.toISOString().slice(0,10)
  d.setUTCDate(d.getUTCDate() - (d.getUTCDay()+6)%7)
  return {day,week:d.toISOString().slice(0,10)}
}
export function createBattle(mode,players,seed) {
  if (!Object.hasOwn(MODES,mode) || players.length<2 || players.length>MODES[mode] ||
      new Set(players).size!==players.length) throw Error('invalid roster')
  return {mode,seed,turn:1,phase:1,team:10,boss:16,log:'',result:'',
    seats:players.map(id=>({id,charge:0,score:0,hp:9,played:0,last:-1}))}
}
// 0 spark beats 2 storm, 1 tide beats 0 spark, 2 storm beats 1 tide.
export function omen(b) {return (b.seed+Math.floor(b.turn/2)+b.turn+b.phase)%3}
export function settle(b,moves) {
  if (b.result) return
  const sign=omen(b), n=b.seats.length
  for (const p of b.seats) {
    const m=moves[p.id]
    p.last=Number.isInteger(m)&&m>=0&&m<3 ? m : -1
    if(p.last>=0)p.played++
  }
  if(b.mode==='duel') {
    const [a,c]=b.seats
    if(a.last === c.last) {
      if(a.last!==-1)for(const p of b.seats)p.charge=Math.min(2,p.charge+1)
      b.log='draw'
    } else {
      const first=c.last===-1 || (a.last>=0 && (a.last-c.last+3)%3===1)
      const [winner,loser]=first?[a,c]:[c,a]
      const power=2+winner.charge
      loser.hp=Math.max(0,loser.hp-power)
      winner.score+=power
      winner.charge=0
      b.log=first?'p1':'p2'
    }
    if (a.hp===0 || c.hp===0 || b.turn>=7) b.result=a.hp===c.hp?'tie':a.hp>c.hp?'p1':'p2'
  } else {
    let total=0, shields=0, strikes=0
    for(const p of b.seats){
      if(p.last===-1)continue
      const type=(p.last-sign+3)%3
      if(type===1)strikes++
      if(type===0)shields++
      const damage=(type===1?5:type===0?2:1)+p.charge
      p.charge=type===0 ? 2 : 0
      p.score+=damage
      total+=damage
    }
    if(shields && strikes){
      total+=2
      for(const p of b.seats)if(p.last>=0)p.score++
      b.log='combo'
    } else b.log=shields?'guard':strikes===n?'burst':'hurt'
    const loss=shields?0:strikes===n?1:3
    b.team=Math.max(0,b.team-loss)
    if(b.mode==='raid'){
      b.phase=1+Math.floor(b.turn/3)
      if(b.team===0 || b.turn>=9)b.result=b.team?'win':'lost'
    }else{
      b.boss=Math.max(0,b.boss-total)
      if(!b.team)b.result='lost'
      else if(!b.boss){
        if(b.phase===3)b.result='win'
        else {b.phase++;b.boss=[0,16,19,24][b.phase];b.team=Math.min(10,b.team+2);b.log='next'}
      }
      if(b.turn>=12&&!b.result)b.result='lost'
    }
  }
  if (!b.result)b.turn++
}
export function awards(b) {
  if(!b.result || b.seats.filter(s=>s.played>=3).length<2) return []
  return b.seats.flatMap((s,i)=>{
    if(s.played<3)return []
    const won=Number(b.result==='win'||b.result==='p'+(i+1))
    const points=b.mode==='duel'? (won?30:b.result==='tie'?12:3):
      b.mode==='raid'?s.score*2:s.score+won*25
    return [{id:s.id,points,won}]
  })
}
