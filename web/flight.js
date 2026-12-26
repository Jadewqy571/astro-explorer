import {bodies as catalog, SUN, SATURN} from './inner.js'
import * as T from './three.module.min.js'

const $ = id => document.getElementById(id)
const vec = () => new T.Vector3()
const keys = new Set(['KeyW','KeyS','KeyA','KeyD','Space','KeyQ','ShiftLeft','ShiftRight'])
const factors = [.1,.25,.5,1,1.5,2,3,4]
const limit = 2000000000 // km from Earth
const maxRate = 100000000 // time-compressed virtual flight, km/s

// For hands-off cruise, steer to the near corner of a safety box around
// the first intervening sphere. The camera stays locked on the destination.
function routeAround(pos,centers,safeRadius,lock,heading) {
  heading.subVectors(centers[lock],pos)
  let nearest=heading.length(), obstacle=-1
  heading.normalize()
  const lateral=vec()
  for(const [i,center] of centers.entries()) {
    if(i===lock) continue
    const offset=center.clone().sub(pos)
    const along=offset.dot(heading)
    if(along<=0 || along>=nearest) continue
    const away=offset.negate().addScaledVector(heading,along)
    if(away.length()>=safeRadius[i]*1.8) continue
    obstacle=i
    nearest=along
    lateral.copy(away)
  }
  if(obstacle<0) return -1
  const miss=lateral.length(), buffer=safeRadius[obstacle]*1.8
  // On an exact centerline either side is valid. Pick a stable tangent.
  if(miss<1e-5) {
    lateral.set(0,0,1)
    if(Math.abs(heading.z)>.9) lateral.set(1,0,0)
    lateral.cross(heading)
  }
  heading.multiplyScalar(Math.max(-.3*buffer,nearest-buffer))
    .addScaledVector(lateral.normalize(),buffer-miss).normalize()
  return obstacle
}

export function createFlight(camera, canvas, centers, radii, draw, orbitHere, locateRing) {
  const safeRadius=radii.map((r,i)=>r+(i===SUN?10000:25))
  const nearby=()=>centers.findIndex((c,i)=>pos.distanceTo(c)<=radii[i]*(i===SATURN?6:5))
  const arrivalText=i=>'已抵达'+catalog[i].name+' · R 环绕 · W 靠近'
  const held = new Set()
  const pos = camera.position
  let active=false, yaw, pitch, speed=3, frame, last, lock=-1, warning=''
  const captured = ()=>document.pointerLockElement===canvas
  const axis = (a,b)=>Number(held.has(a))-Number(held.has(b))
  const boost = ()=>held.has('ShiftLeft') || held.has('ShiftRight')
  const velocity=vec(), baseFov=camera.fov
  const pilot=$('pilot'), hud=$('flightHud')
  const guides=catalog.map(({id,name},i)=>{
    const node=$(id+'Guide') || document.createElement('div')
    if(!node.id) {
      node.id=id+'Guide'
      node.className='beacon'
      const arrow=document.createElement('i')
      arrow.textContent='↑'
      node.append(arrow,(i+1)+' '+name)
      hud.append(node)
    }
    return node
  })
  const targets=catalog.map(({id,name},i)=>{
    const button=document.createElement('button')
    button.id='aim'+id[0].toUpperCase()+id.slice(1)
    const range=document.createElement('small')
    button.append((i+1)+'　'+name,range)
    button.onclick=()=>resume(i)
    $('pilotDestinations').append(button)
    return range
  })
  let cruise=false, obstacle=-1, roll=0, fade, wheel=0, previousWheel=0
  $('steady').checked=matchMedia('(prefers-reduced-motion: reduce)').matches
  function hints() {
    clearTimeout(fade)
    $('instructions').classList.remove('dim')
    fade=setTimeout(()=>$('instructions').classList.add('dim'),6500)
  }
  function guide(center,i) {
    const node=guides[i], local=camera.worldToLocal(center.clone())
    const ndc=center.clone().project(camera)
    const edge=local.z>=0 || Math.abs(ndc.x)>.84 || Math.abs(ndc.y)>.72
    let x=ndc.x*innerWidth/2, y=-ndc.y*innerHeight/2
    const arrow=node.firstElementChild
    arrow.hidden=!edge
    if(edge) {
      x=local.x
      y=-local.y
      if(Math.hypot(x,y)<.001) x=1
      const k=Math.max(Math.abs(x)/Math.max(1,innerWidth/2-58),Math.abs(y)/Math.max(1,innerHeight/2-112))
      x/=k
      y/=k
      arrow.style.transform='rotate('+(Math.atan2(y,x)+Math.PI/2)+'rad)'
    } else y-=32
    node.style.left=innerWidth/2+x+'px'
    node.style.top=innerHeight/2+y+'px'
  }
  const format = value=>Math.round(value).toLocaleString('en-US')

  function orient(direction) {
    yaw=Math.atan2(direction.y,direction.x)
    pitch=Math.atan2(direction.z,Math.hypot(direction.x,direction.y))
  }
  function update() {
    if(lock>=0) orient(centers[lock].clone().sub(pos))
    const c=Math.cos(pitch)
    camera.lookAt(vec().set(c*Math.cos(yaw),c*Math.sin(yaw),Math.sin(pitch)).add(pos))
    camera.rotateZ(roll)
    camera.updateMatrixWorld()
    const distances=centers.map((c,i)=>pos.distanceTo(c)-radii[i])
    const nearest=distances.indexOf(Math.min(...distances))
    const focus=lock>=0?lock:nearest
    const shown=focus<2 && nearest<2 ? [0,1] : [...new Set([focus,nearest])]
    guides.forEach((node,i)=>{
      node.hidden=!shown.includes(i)
      if(!node.hidden) guide(centers[i],i)
    })
    const ring=locateRing(pos)
    const side=ring.height>0?'北侧':'南侧'
    $('ringRange').textContent=ring.distance>60000?'':ring.zone+' · '+
      (Math.abs(ring.height)<.5?'环面附近':'环面'+side+' '+format(Math.abs(ring.height))+' km')
    const actual=velocity.length()
    $('speed').textContent=format(actual)+' km/s'
    $('speedFill').style.transform='scaleX('+Math.log1p(actual)/Math.log1p(maxRate)+')'
    $('multiplier').textContent=(cruise?'巡航':'自动调速')+' ×'+factors[speed]*(boost()?3:1)
    $('flightRange').textContent=shown.map(i=>catalog[i].name+' '+format(distances[i])+' km').join('　')
    const detour=cruise && lock>=0 && obstacle>=0?'绕行'+catalog[obstacle].name+' · ':''
    $('flightState').textContent=warning || detour+(lock>=0?'锁定'+catalog[lock].name:'自由飞行')
    $('mouseHelp').textContent=captured()?'鼠标转向 · Esc 释放':'点击星空接管鼠标 · 也可按住左键拖动'
  }
  function stop() {
    held.clear()
    cruise=false
    obstacle=-1
    velocity.setScalar(0)
    roll=0
    camera.fov=baseFov
    camera.updateProjectionMatrix()
    cancelAnimationFrame(frame)
    frame=null
    if(active) draw()
  }
  function leave() {
    if(!active) return
    active=false
    hud.classList.remove('quiet')
    if(pilot.open) pilot.close()
    stop()
    if(captured()) document.exitPointerLock()
    $('orbit').classList.remove('flying')
    $('flight').textContent='自由飞行 ↗'
    draw()
  }
  function capture() {
    // Pointer lock can be unavailable. Dragging remains usable.
    try { canvas.requestPointerLock?.()?.catch(()=>{}) } catch {}
  }
  function enter() {
    active=true
    hints()
    lock=-1
    warning=''
    orient(camera.getWorldDirection(vec()))
    $('orbit').classList.add('flying')
    $('flight').textContent='返回环绕'
    $('flight').blur()
    draw()
    capture()
  }
  function turn(dx,dy) {
    if(!dx && !dy) return
    lock=-1
    warning=''
    const sensitivity=Number($('sensitivity').value)*.000021
    yaw-=dx*sensitivity
    pitch=T.MathUtils.clamp(pitch-dy*sensitivity,-Math.PI/2+.001,Math.PI/2-.001)
    draw()
  }
  function schedule() {
    if(frame || !active) return
    last=performance.now()
    frame=requestAnimationFrame(tick)
  }
  function tick(now) {
    frame=null
    if(!active) return
    const dt=T.MathUtils.clamp((now-last)/1000,0,.08)
    last=now
    const forward=cruise?1:axis('KeyW','KeyS')
    const strafe=axis('KeyD','KeyA')
    const desired=camera.getWorldDirection(vec()).multiplyScalar(forward)
      .addScaledVector(vec().setFromMatrixColumn(camera.matrixWorld,0),strafe)
      .addScaledVector(vec().setFromMatrixColumn(camera.matrixWorld,1),axis('Space','KeyQ'))
    const guided=cruise && lock>=0 && !strafe && !axis('Space','KeyQ')
    obstacle=guided?routeAround(pos,centers,safeRadius,lock,desired):-1
    const moving=desired.lengthSq()>0
    const clearance=Math.min(...centers.map((c,i)=>pos.distanceTo(c)-safeRadius[i]))
    // Keep the original response near Earth and the Moon. Beyond this region,
    // allow much faster transit but reduce speed again on approach.
    const approach=cruise && lock>=2 ? (lock===SATURN?5.7:3.6)*radii[lock] : 0
    const remaining=approach ? pos.distanceTo(centers[lock])-approach : Infinity
    if(remaining<=0) {
      warning=arrivalText(lock)
      return stop()
    }
    // Slow a manual pass near the ring plane without making it a solid wall.
    const ringGap=guided?Infinity:locateRing(pos).distance+1200
    const gap=Math.max(0,Math.min(clearance,remaining,ringGap))
    const rate=Math.min(maxRate,(70+gap*.85+Math.max(0,gap-500000)*.95)*factors[speed]*(boost()?3:1))
    // Exponential response keeps acceleration consistent at different refresh rates.
    const response=1-Math.exp(-dt/(moving ? .14 : .045))
    if(guided) {
      // Smooth the speed independently so a boosted turn cannot cut the corner.
      const speedNow=T.MathUtils.lerp(velocity.length(),rate,response)
      velocity.copy(desired).multiplyScalar(speedNow)
    } else velocity.lerp(desired.normalize().multiplyScalar(rate),response)
    velocity.clampLength(0,Math.min(rate*1.12,maxRate))
    if(!moving && velocity.length()<.5) velocity.setScalar(0)
    if(velocity.lengthSq()) {
      const move=velocity.clone().normalize()
      warning=''
      let step=velocity.length()*dt
      // Intersect the entire movement segment, including boosted low-FPS frames.
      for(const [i,center] of centers.entries()) {
        const offset=center.clone().sub(pos)
        const along=offset.dot(move)
        const arrival=approach && i===lock
        const radius=arrival?approach:safeRadius[i]
        const disc=radius**2-offset.cross(move).lengthSq()
        if(along>0 && disc>=0 && along-Math.sqrt(disc)<=step) {
          step=Math.max(0,along-Math.sqrt(disc))
          warning=arrival?arrivalText(i):'已到安全高度 · 后退或转向'
        }
      }
      pos.addScaledVector(move,step)
      if(pos.length()>limit) {
        pos.setLength(limit)
        warning='已到探索边界 · 按 1 对准地球'
      }
      if(warning) return stop()
    }
    const motion=$('steady').checked?0:Math.min(1,velocity.length()/30000)
    const blend=1-Math.exp(-dt*8)
    camera.fov+=(baseFov+4*motion-camera.fov)*blend
    roll+=(-strafe*motion*.04-roll)*blend
    if(!moving && !velocity.lengthSq() && Math.abs(camera.fov-baseFov)<.01 && Math.abs(roll)<.0001) {
      camera.fov=baseFov
      roll=0
    } else frame=requestAnimationFrame(tick)
    camera.updateProjectionMatrix()
    draw()
  }
  function aim(i) {
    lock=i
    obstacle=-1
    warning=''
    draw()
  }
  window.addEventListener('keydown',e=>{
    if(!active || pilot.open || e.metaKey || e.altKey || e.ctrlKey) return
    if(e.repeat) {
      if(keys.has(e.code) || e.code==='Tab') e.preventDefault()
      return
    }
    hints()
    if(e.code==='Tab') {
      hud.classList.remove('quiet')
      e.preventDefault()
      stop()
      if(captured()) document.exitPointerLock()
      targets.forEach((range,i)=>{
        range.textContent=format(pos.distanceTo(centers[i])-radii[i])+' km'
      })
      const local=nearby()
      $('orbitHere').hidden=local<0
      if(local>=0) {
        $('orbitHere').textContent='R　环绕'+catalog[local].name
        $('orbitHere').onclick=()=>orbitHere(local)
      }
      pilot.showModal()
      return
    }
    if(e.code==='KeyH') return hud.classList.toggle('quiet')
    if(e.code==='KeyR') {
      const local=nearby()
      if(local>=0) return orbitHere(local)
      warning='距离太远 · 先对准天体并按 C 巡航'
      return draw()
    }
    if(e.code==='KeyX') {
      hud.classList.remove('quiet')
      warning='已刹车'
      return stop()
    }
    if(e.code==='KeyC') {
      cruise=!cruise
      warning=''
      schedule()
      draw()
      return
    }
    if(e.code==='Escape') {
      hud.classList.remove('quiet')
      stop()
      if(captured()) document.exitPointerLock()
      return
    }
    if(keys.has(e.code)) {
      e.preventDefault()
      if(e.code==='KeyS') cruise=false
      held.add(e.code)
      schedule()
      draw()
    } else if(e.code==='KeyF') {
      const forward=camera.getWorldDirection(vec())
      const score=centers.map(c=>c.clone().sub(pos).normalize().dot(forward))
      aim(lock>=0?-1:score.indexOf(Math.max(...score)))
    } else if(/^Digit[1-8]$/.test(e.code)) aim(Number(e.code.slice(-1))-1)
  })
  window.addEventListener('keyup',e=>{
    if(active && held.delete(e.code)) {
      schedule()
      draw()
    }
  })
  function resume(i) {
    pilot.close()
    if(i!==undefined) aim(i)
    capture()
    hints()
  }
  $('resume').onclick=()=>resume()
  window.addEventListener('blur',stop)
  document.addEventListener('visibilitychange',()=>{if(document.hidden) stop()})
  document.addEventListener('pointerlockchange',()=>{if(active) { hud.classList.remove('quiet'); captured()?draw():stop() }})
  canvas.addEventListener('mousemove',e=>{
    if(active && (captured() || (e.buttons&1))) turn(e.movementX,e.movementY)
  })
  canvas.addEventListener('click',()=>{if(active && !captured()) capture()})
  function adjust(delta) {
    const now=performance.now()
    if(now-previousWheel>200 || wheel*delta<0) wheel=0
    previousWheel=now
    wheel+=delta
    if(Math.abs(wheel)<35) return
    speed=T.MathUtils.clamp(speed-Math.sign(wheel),0,factors.length-1)
    wheel=0
    hints()
    draw()
  }
  return {get active(){return active}, enter, leave, update, adjust}
}
