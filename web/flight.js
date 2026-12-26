import * as T from './three.module.min.js'

const $ = id => document.getElementById(id)
const vec = () => new T.Vector3()
const keys = new Set(['KeyW','KeyS','KeyA','KeyD','Space','ControlLeft','ControlRight','ShiftLeft','ShiftRight'])
const speeds = [1,5,10,50,100,500,1000,2500,5000,10000]
const margin = 25 // km, outside the camera near plane
const limit = 1200000 // km from Earth

export function createFlight(camera, canvas, centers, radii, draw) {
  const held = new Set()
  const pos = camera.position
  let active=false, yaw, pitch, speed=6, frame, last, lock=-1, warning=''
  const captured = ()=>document.pointerLockElement===canvas
  const axis = (a,b)=>Number(held.has(a))-Number(held.has(b))
  const boost = ()=>held.has('ShiftLeft') || held.has('ShiftRight')
  const rate = ()=>speeds[speed]*(boost()?5:1)
  const format = value=>Math.round(value).toLocaleString('en-US')

  function orient(direction) {
    yaw=Math.atan2(direction.y,direction.x)
    pitch=Math.atan2(direction.z,Math.hypot(direction.x,direction.y))
  }
  function update() {
    if(lock>=0) orient(centers[lock].clone().sub(pos))
    const c=Math.cos(pitch)
    camera.lookAt(vec().set(c*Math.cos(yaw),c*Math.sin(yaw),Math.sin(pitch)).add(pos))
    $('speed').textContent=format(rate())+' km/s'
    $('flightRange').textContent=centers.map((center,i)=>
      (i?'月球 ':'地球 ')+format(pos.distanceTo(center)-radii[i])+' km').join('　')
    $('flightState').textContent=warning || (lock>=0?['锁定地球','锁定月球'][lock]:'自由飞行')
    $('mouseHelp').textContent=captured()?'鼠标转向 · Esc 释放':'点击星空接管鼠标 · 也可按住左键拖动'
  }
  function stop() {
    held.clear()
    cancelAnimationFrame(frame)
    frame=null
    if(active) draw()
  }
  function leave() {
    if(!active) return
    active=false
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
    yaw-=dx*.0025
    pitch=T.MathUtils.clamp(pitch-dy*.0025,-Math.PI/2+.001,Math.PI/2-.001)
    draw()
  }
  function tick(now) {
    frame=null
    if(!active || !held.size) return
    const dt=T.MathUtils.clamp((now-last)/1000,0,.05)
    last=now
    const up=Number(held.has('Space'))-Number(held.has('ControlLeft') || held.has('ControlRight'))
    const move=camera.getWorldDirection(vec()).multiplyScalar(axis('KeyW','KeyS'))
      .addScaledVector(vec().setFromMatrixColumn(camera.matrixWorld,0),axis('KeyD','KeyA'))
      .addScaledVector(vec().setFromMatrixColumn(camera.matrixWorld,1),up)
    if(move.lengthSq()) {
      move.normalize()
      warning=''
      let step=rate()*dt
      // Intersect the entire movement segment, including boosted low-FPS frames.
      for(const [i,center] of centers.entries()) {
        const offset=center.clone().sub(pos)
        const along=offset.dot(move)
        const disc=(radii[i]+margin)**2-offset.cross(move).lengthSq()
        if(along>0 && disc>=0 && along-Math.sqrt(disc)<=step) {
          step=Math.max(0,along-Math.sqrt(disc))
          warning='已到安全高度 · 后退或转向'
        }
      }
      pos.addScaledVector(move,step)
      if(pos.length()>limit) {
        pos.setLength(limit)
        warning='已到探索边界 · 按 1 对准地球'
      }
      draw()
    }
    frame=requestAnimationFrame(tick)
  }
  function aim(i) {
    lock=i
    warning=''
    draw()
  }
  window.addEventListener('keydown',e=>{
    if(!active || e.metaKey || e.altKey) return
    if(e.code==='Escape') {
      stop()
      if(captured()) document.exitPointerLock()
      return
    }
    if(keys.has(e.code)) {
      e.preventDefault()
      held.add(e.code)
      if(!frame) {
        last=performance.now()
        frame=requestAnimationFrame(tick)
      }
      if(!e.repeat) draw()
    } else if(!e.repeat && e.code==='KeyF') {
      const forward=camera.getWorldDirection(vec())
      const score=centers.map(c=>c.clone().sub(pos).normalize().dot(forward))
      aim(lock>=0?-1:Number(score[1]>score[0]))
    } else if(e.code==='Digit1' || e.code==='Digit2') aim(Number(e.code==='Digit2'))
  })
  window.addEventListener('keyup',e=>{
    if(active && held.delete(e.code)) {
      if(!held.size) stop()
      else draw()
    }
  })
  window.addEventListener('blur',stop)
  document.addEventListener('visibilitychange',()=>{if(document.hidden) stop()})
  document.addEventListener('pointerlockchange',()=>{if(active) captured()?draw():stop()})
  canvas.addEventListener('mousemove',e=>{
    if(active && (captured() || (e.buttons&1))) turn(e.movementX,e.movementY)
  })
  canvas.addEventListener('click',()=>{if(active && !captured()) capture()})
  function adjust(delta) {
    speed=T.MathUtils.clamp(speed-Math.sign(delta),0,speeds.length-1)
    draw()
  }
  return {get active(){return active}, enter, leave, update, adjust}
}
