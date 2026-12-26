import {bodies as catalog, SUN, JUPITER, SATURN, PLANETS, planetAt, corona} from './inner.js'
import {createRings, ringPass, ringShadow} from './saturn.js'
import {createFlight} from './flight.js'
import * as T from './three.module.min.js'

const $ = id => document.getElementById(id)
const V = (...xyz) => new T.Vector3(...xyz)
const north = V(0,0,1)
const canvas = $('space')
const radii = catalog.map(b=>b.radius)
const names = catalog.map(b=>b.name)
const titles = catalog.map(b=>b.name+'　'+b.id[0].toUpperCase()+b.id.slice(1))

export async function create(stars) {
  const [initial,cache,giants] = await Promise.all(['/snapshot.json','/inner.json','/giants.json'].map(async url=>{
    const response=await fetch(url)
    if(!response.ok) throw new Error('Missing '+url)
    return response.json()
  }))
  let data = initial
  const centers = catalog.map(()=>V())
  const sunlight = catalog.map(()=>V())
  // The scene stays at one instant regardless of the displayed time zone.
  const clock = $('snapshotTime')
  let beijing = false
  const zoneOffset=()=>beijing ? 8*3600 : 0
  function displayTime() {
    const date = new Date((data.unix + zoneOffset())*1000)
    clock.textContent = date.toISOString().slice(0,16).replace('T',' ') + (beijing ? ' 北京时间' : ' UTC')
  }
  clock.onclick = () => {
    beijing = !beijing
    displayTime()
  }
  const scene = new T.Scene()
  const camera = new T.PerspectiveCamera(50,1,10,5000000000)
  camera.up.copy(north)
  const renderer = new T.WebGLRenderer({canvas,alpha:true,antialias:true})
  renderer.setPixelRatio(Math.min(1.5,devicePixelRatio))
  const loader = new T.TextureLoader()
  const rings=createRings(loader,sunlight[SATURN],draw)
  scene.add(rings.mesh)
  const maps = catalog.map(b=>b.texture?'/textures/2k_'+b.texture+'.jpg':'/moon.jpg')
  const bodies = radii.map((radius,i)=>{
    const shader = new T.ShaderMaterial({
      uniforms:{surface:{value:null},ready:{value:false},sun:{value:sunlight[i]},
        ...(i===SATURN?rings.uniforms:{})},
      vertexShader:`
        varying vec2 st;
        varying vec3 n,p,eyeNormal;
        void main(){
          st=uv;
          n=mat3(modelMatrix)*normal;
          // Three.js subtracts the camera translation in double precision on the CPU.
          vec4 pos=modelViewMatrix*vec4(position,1.);
          eyeNormal=normalMatrix*normal;
          p=pos.xyz;
          gl_Position=projectionMatrix*pos;
        }`,
      fragmentShader:`
        ${i===SATURN?ringShadow:''}
        uniform sampler2D surface;
        uniform bool ready;
        uniform vec3 sun;
        varying vec2 st;
        varying vec3 n,p,eyeNormal;
        void main(){
          vec3 N=normalize(n);
          float day=max(0.,dot(N,sun));
          vec3 albedo=ready?texture2D(surface,st).rgb:vec3(.52);
          float edge=1.-clamp(dot(normalize(eyeNormal),normalize(-p)),0.,1.);
          vec3 rgb=albedo*(.105+${i>=JUPITER?'.91':'1.11'}*sqrt(day));
          ${i===0?'rgb+=vec3(.22,.59,.99)*pow(edge,3.)*(.36+day);':''}
          ${i===2?'rgb+=vec3(.8,.34,.15)*pow(edge,5.)*(.09+day*.5);':''}
          ${i===3?'rgb+=vec3(.9,.65,.38)*pow(edge,3.)*(.15+day*.5);':''}
          ${i===JUPITER?'rgb+=vec3(.28,.27,.23)*pow(edge,3.)*(.15+day);':''}
          ${i===SATURN?'rgb=rgb*shadow(N,sun)+vec3(.52,.38,.20)*pow(edge,4.)*(.1+day);':''}
          ${i===SUN?'rgb=(albedo*1.14+vec3(.16,.065,.02))*(1.-.34*edge);':''}
          gl_FragColor=vec4(rgb,1.);
        }`
    })
    const body = new T.Mesh(new T.SphereGeometry(radius,128,80),shader)
    scene.add(body)
    return body
  })

  const halo=corona()
  scene.add(halo)
  const requested=new Set()
  function loadSurface(i) {
    if(requested.has(i)) return
    requested.add(i)
    loader.load(maps[i],texture=>{
      texture.wrapS=T.RepeatWrapping
      const uniforms=bodies[i].material.uniforms
      uniforms.surface.value=texture
      uniforms.ready.value=true
      // Reuse the loaded image rather than fetching the 2K map again for the menu.
      destinations[i].button.querySelector('i').append(texture.image)
      draw()
    },undefined,()=>{ maps[i]=null; draw() })
  }

  // Equatorial sites in IAU_MOON, east-positive, 2 m above the mean sphere.
  const observerRadius=radii[1]+.002
  const horizonDip=T.MathUtils.radToDeg(Math.acos(radii[1]/observerRadius))
  function updateLunarSite() {
    const lon=T.MathUtils.degToRad(Number($('lunarSite').value))
    const attitude=new T.Quaternion().fromArray(data.moon).normalize()
    const up=V(Math.cos(lon),Math.sin(lon),0).applyQuaternion(attitude)
    const toEarth=centers[1].clone().negate().addScaledVector(up,-observerRadius)
    const angularRadius=T.MathUtils.radToDeg(Math.asin(radii[0]/toEarth.length()))
    const altitude=T.MathUtils.radToDeg(Math.asin(T.MathUtils.clamp(toEarth.normalize().dot(up),-1,1)))
    $('earthAltitude').textContent=altitude.toFixed(2)+'°'
    // Local azimuth increases eastward from lunar north. At zenith or
    // nadir the horizontal projection vanishes, so there is no bearing.
    const east=V(-Math.sin(lon),Math.cos(lon),0).applyQuaternion(attitude)
    const localNorth=V().crossVectors(up,east)
    const e=toEarth.dot(east), n=toEarth.dot(localNorth)
    const bearing=T.MathUtils.radToDeg(Math.atan2(e,n))
    const degrees=Math.round((bearing+360)*100)%36000/100
    $('earthAzimuth').textContent=Math.hypot(e,n)<1e-10?'未定义':degrees.toFixed(2)+'°'
    // Use unrounded limb clearances above the tangent to the lunar sphere.
    const upper=altitude+horizonDip+angularRadius
    const lower=altitude+horizonDip-angularRadius
    $('earthVisibility').textContent=upper<=0?'完全遮挡':lower>=0?'完整可见':'部分可见'
    $('earthLimbs').textContent='上缘 '+upper.toFixed(2)+'° · 下缘 '+lower.toFixed(2)+'°'
  }
  $('lunarSite').onchange=updateLunarSite

  function applyTime(sample) {
    data=sample
    centers[1].fromArray(data.moon_earth)
    updateLunarSite()
    displayTime()

    // Geocentric frame: the phase angle is measured at the Moon.
    const sun = V(...data.earth_sun).negate()
    centers[SUN].copy(sun)
    halo.position.copy(sun)
    for(const i of PLANETS) {
      const state=planetAt(i>=JUPITER?giants:cache,catalog[i].id,data.unix)
      centers[i].copy(state.position).add(sun)
      bodies[i].quaternion.copy(state.attitude)
    }
    rings.align(centers[SATURN],bodies[SATURN].quaternion)
    centers.forEach((center,i)=>sunlight[i].copy(sun).sub(center).normalize())
    const moonToEarth = centers[1].clone().negate().normalize()
    const cosPhase = T.MathUtils.clamp(sunlight[1].dot(moonToEarth),-1,1)
    $('moonLight').textContent = '地心所见　月盘照亮 '+((1+cosPhase)*50).toFixed(1)+'%'
    bodies.forEach((body,i)=>{
      if(!PLANETS.includes(i)) body.quaternion.identity()
      body.position.copy(centers[i])
      // SphereGeometry: equator at u=.5 faces +X, east is -Z.
      const days = data.unix/86400-10957.5
      if(i===1) body.quaternion.fromArray(data.moon)
      if(i===0) body.rotateZ(2*Math.PI*(.779057273264+1.0027378119113546*days))
      body.rotateX(Math.PI/2)
    })
  }
  applyTime(initial)

  const geometry = new T.BufferGeometry()
  const xyz=[], brightness=[]
  for(const star of stars) {
    if(star.mag>7) continue
    xyz.push(...star.vec.map(x=>x*4200000000))
    brightness.push(Math.max(.13,Math.min(1,(7.5-star.mag)/6)))
  }
  geometry.setAttribute('position',new T.Float32BufferAttribute(xyz,3))
  geometry.setAttribute('light',new T.Float32BufferAttribute(brightness,1))
  const sky = new T.Points(geometry,new T.ShaderMaterial({
    vertexShader:`attribute float light; varying float intensity;
      void main(){
        intensity=light;
        gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);
        gl_PointSize=1.+light*light*3.;
      }`,
    fragmentShader:`varying float intensity;
      void main(){
        float r=length(gl_PointCoord-.5);
        gl_FragColor=vec4(.84,.91,1.,intensity*(1.-smoothstep(.18,.5,r)));
      }`,transparent:true,depthWrite:false
  }))
  sky.renderOrder=-1
  scene.add(sky)

  let target=0, distance, lon, lat, drag, animation, tour, active=false
  const focus=V()
  const marker=$('marker')
  const direction=()=>V(Math.cos(lat)*Math.cos(lon),Math.cos(lat)*Math.sin(lon),Math.sin(lat))
  const compact=matchMedia('(max-width: 1150px)')
  const menu=$('destinations')
  const destinations=catalog.map(({id,name},i)=>{
    const button=document.createElement('button')
    button.id='visit-'+id
    const icon=document.createElement('i')
    const label=document.createElement('span')
    const range=document.createElement('small')
    icon.style.backgroundColor=['#579ed9','#acaeaf','#ed8656','#f6c475','#b8a592','#ffab38','#ce966e','#e0be88'][i]
    label.textContent=name
    button.append(icon,label,range)
    button.onclick=()=>{ if(compact.matches) menu.open=false; fly(i) }
    menu.append(button)
    return {button,range}
  })
  menu.open=!compact.matches
  compact.addEventListener('change',()=>{ menu.open=!compact.matches })
  function orbitHere(i) {
    // Preserve the direction of arrival, including the visible hemisphere.
    const offset=camera.position.clone().sub(centers[i])
    target=i
    focus.copy(centers[i])
    lon=Math.atan2(offset.y,offset.x)
    lat=Math.atan2(offset.z,Math.hypot(offset.x,offset.y))
    distance=Math.max(offset.length(),radii[i]*1.08)
    flight.leave()
  }
  const flight=createFlight(camera,canvas,centers,radii,draw,orbitHere,rings.locate)
  $('flight').onclick=()=>{
    if(flight.active) return flight.leave()
    pause()
    if(animation) reset()
    if(tour) closeTour()
    drag=null
    flight.enter()
  }
  function draw() {
    if(!active) return
    if(flight.active) flight.update()
    else if(tour) {
      const pass=route(tour.t)
      camera.position.copy(focus).add(pass.eye)
      camera.lookAt(pass.look.add(focus))
      const altitude=Math.abs(pass.height)
      $('ringHeight').textContent='距环面 '+Math.round(altitude).toLocaleString()+' km'
      $('ringPhase').textContent=altitude<1?'卡西尼环缝':tour.t<.5?'飞向卡西尼环缝':'已穿过环面'
      $('ringProgress').value=Math.round(tour.t*1000)
    } else {
      camera.position.copy(focus).addScaledVector(direction(),distance)
      camera.lookAt(focus)
    }
    // Use a distance-dependent near plane for the very large depth range.
    let nearest=Infinity
    centers.forEach((center,i)=>{
      const d=center.distanceTo(camera.position)
      nearest=Math.min(nearest,d-radii[i])
      if(d<radii[i]*1500 || i===SUN) loadSurface(i)
    })
    // A low pass over the rings can be much closer than the cloud tops.
    const ringDistance=rings.locate(camera.position).distance
    camera.near=Math.max(10,Math.min(nearest,ringDistance)*.08)
    camera.updateProjectionMatrix()
    sky.position.copy(camera.position)
    renderer.render(scene,camera)
    if(flight.active || tour) return
    destinations.forEach(({button,range},i)=>{
      const current=i===target
      button.classList.toggle('active',current)
      const km=centers[i].distanceTo(centers[target])
      range.textContent=current?'当前':km<1e6?Math.round(km).toLocaleString()+' km':(km/1e8).toFixed(3)+' 亿 km'
    })
    $('separation').textContent = target<2?'地月 '+Math.round(centers[1].length()).toLocaleString()+' km':
      '距地心 '+(centers[target].length()/1e8).toFixed(3)+' 亿 km'
    $('orbitLabel').textContent=(target<2?'地月系统':target>=JUPITER?'外太阳系':'内太阳系')+'　/　DE440s'
    $('ringStart').hidden=target!==SATURN
    $('moonLight').hidden=$('lunarReading').hidden=target>=2
    const other=target<2?1-target:0
    const pos=centers[other].clone().project(camera)
    const ray=centers[other].clone().sub(camera.position).normalize()
    const blocked=ray.dot(direction()) < -Math.sqrt(1-(radii[target]/distance)**2)
    marker.hidden=target>=2 || !!animation || blocked || pos.z>1 || Math.abs(pos.x)>.91 || Math.abs(pos.y)>.74
    marker.style.left=(pos.x+1)*50+'%'
    marker.style.top=(1-pos.y)*50+'%'
    marker.textContent=names[other]+' ↗'
    $('orbitInfo').querySelector('strong').textContent=animation?'飞往'+names[target]:titles[target]
    $('orbitInfo').querySelector('span').textContent=animation?'航行中…':
      '距表面 '+Math.round(distance-radii[target]).toLocaleString()+' km'+(maps[target]?'':' · 纯色示意')
    // Full geometric disk diameters, including bodies outside the viewport.
    const details=target<2?[0,1]:[target]
    $('diameters').textContent=animation?'':'视直径　'+details.map(i=>{
      const center=centers[i]
      const ratio=radii[i]/camera.position.distanceTo(center)
      const degrees=T.MathUtils.radToDeg(2*Math.asin(ratio))
      return names[i]+' '+degrees.toFixed(3)+'°'
    }).join(' · ')
    const detail=$('solarDetail')
    detail.hidden=target<2
    detail.textContent='半径 '+radii[target].toLocaleString()+' km'+(target===SUN?'　·　自发光示意':
      '　·　距太阳 '+Math.round(centers[target].distanceTo(centers[SUN])).toLocaleString()+' km')
    if(target===SATURN) {
      const tilt=T.MathUtils.radToDeg(Math.asin(T.MathUtils.clamp(direction().dot(rings.pole),-1,1)))
      detail.textContent+='\n视点相对环面 '+(Math.abs(tilt)<.05?0:tilt).toFixed(1)+'°'
    }
    $('earth').classList.toggle('active',target===0)
    $('moon').classList.toggle('active',target===1)
  }
  const viewingDistance=i=>radii[i]*(i===SATURN?
    Math.max(5.7,6.9/camera.aspect):Math.max(3.6,3.4/camera.aspect))
  const route=t=>ringPass(rings.pole,sunlight[SATURN],viewingDistance(SATURN),t)
  function preset(i) {
    if(i>=2) {
      // View the day side at an oblique angle so the terminator is visible.
      const back=i===SATURN?route(0).eye.normalize():
        i===SUN?centers[SUN].clone().normalize().negate():sunlight[i].clone().applyAxisAngle(north,.74)
      return [Math.atan2(back.y,back.x),Math.asin(back.z),viewingDistance(i)]
    }
    const back=centers[1].clone().normalize().multiplyScalar(i?1:-1)
    const side=V().crossVectors(north,back).normalize()
    const angle=Math.min(.47,camera.aspect*.34)
    back.addScaledVector(side,Math.sign(side.dot(sunlight[i]))*Math.tan(angle)).normalize()
    return [Math.atan2(back.y,back.x),Math.asin(back.z),viewingDistance(i)]
  }
  function reset() {
    cancelAnimationFrame(animation)
    animation=null
    focus.copy(centers[target])
    ;[lon,lat,distance]=preset(target)
    draw()
  }
  function pauseTour() {
    cancelAnimationFrame(tour.frame)
    tour.frame=null
    $('ringPause').textContent='继续'
  }
  function closeTour() {
    pauseTour()
    tour=null
    $('orbit').classList.remove('touring')
    $('flight').textContent='自由飞行 ↗'
  }
  function finishTour() {
    // Keep the current viewpoint, including the side of the ring plane.
    const offset=camera.position.clone().sub(focus)
    lon=Math.atan2(offset.y,offset.x)
    lat=Math.atan2(offset.z,Math.hypot(offset.x,offset.y))
    distance=offset.length()
    closeTour()
    draw()
  }
  function playTour() {
    let last=performance.now()
    function frame(now) {
      tour.t=Math.min(1,tour.t+T.MathUtils.clamp(now-last,0,150)/16000)
      last=now
      draw()
      if(tour.t===1) return finishTour()
      tour.frame=requestAnimationFrame(frame)
    }
    $('ringPause').textContent='暂停'
    tour.frame=requestAnimationFrame(frame)
  }
  $('ringStart').onclick=()=>{
    if(target!==SATURN || flight.active || tour) return
    pause()
    drag=null
    tour={t:0,frame:null}
    $('orbit').classList.add('touring')
    $('flight').textContent='接管飞行 ↗'
    draw()
    playTour()
  }
  $('ringPause').onclick=()=>tour.frame?pauseTour():playTour()
  $('ringEnd').onclick=finishTour
  $('ringProgress').oninput=()=>{
    pauseTour()
    tour.t=Number($('ringProgress').value)/1000
    draw()
  }
  window.addEventListener('keydown',event=>{
    if(tour && event.key==='Escape') finishTour()
  })
  // Interpolate between adjacent hourly samples, never beyond the last one.
  function interpolate(track, unix) {
    const index=Math.floor((unix-track[0].unix)/3600)
    const a=track[index], b=track[index+1]
    if(!a || (unix!==a.unix && !b)) throw new RangeError('Outside ephemeris')
    if(unix===a.unix) return a
    const t=(unix-a.unix)/3600
    const position=key=>a[key].map((value,k)=>T.MathUtils.lerp(value,b[key][k],t))
    const moon=new T.Quaternion().fromArray(a.moon)
    moon.slerp(new T.Quaternion().fromArray(b.moon),t)
    return {unix, moon:moon.toArray(), earth_sun:position('earth_sun'), moon_earth:position('moon_earth')}
  }

  const play=$('playTime')
  let playback=null
  function pause() {
    if(!playback) return
    playback.abort()
    playback=null
    play.textContent='▶ 播放'
    play.setAttribute('aria-pressed','false')
  }
  async function startPlayback() {
    if(animation) reset()
    $('timeError').textContent=''
    const session=new AbortController()
    playback=session
    play.textContent='Ⅱ 暂停'
    play.setAttribute('aria-pressed','true')
    try {
      while(!session.signal.aborted) {
        const hour=Math.floor(data.unix/3600)*3600
        const response=await fetch('/track/'+hour,{signal:session.signal})
        if(!response.ok) throw new Error('Track unavailable')
        const track=await response.json()
        const end=track.at(-1).unix
        let last=performance.now()
        while(data.unix<end) {
          const now=await new Promise(requestAnimationFrame)
          if(session.signal.aborted) return
          if(now-last<1000/24) continue
          const elapsed=Math.min(now-last,250)
          last=now
          const unix=Math.min(end,data.unix+elapsed*3.6*Number($('rate').value))
          applyTime(interpolate(track,unix))
          focus.copy(centers[target])
          draw()
        }
        if(session.signal.aborted) return
        if(track.length<49) {
          $('timeError').textContent='已到星历边界'
          break
        }
      }
    } catch {
      if(!session.signal.aborted) $('timeError').textContent='读取失败，请重试'
    } finally {
      if(playback===session) pause()
    }
  }
  play.onclick=()=>playback ? pause() : startPlayback()
  document.addEventListener('visibilitychange',()=>{
    if(!document.hidden) return
    pause()
    if(tour) pauseTour()
  })

  async function changeTime(unix) {
    pause()
    $('timeError').textContent=''
    const buttons = [$('flight'), $('ringStart'), play, $('prevDay'), $('nextDay'), $('initialTime'), $('chooseTime')]
    buttons.forEach(button=>button.disabled=true)
    try {
      let sample=initial
      if(unix!==initial.unix) {
        const hour=Math.floor(unix/3600)*3600
        const response=await fetch((hour===unix?'/epoch/':'/track/')+hour)
        if(!response.ok) {
          $('timeError').textContent=response.status===404?'已到星历边界':'读取失败，请重试'
          return
        }
        const result=await response.json()
        if(hour!==unix && unix>result.at(-1).unix) {
          $('timeError').textContent='已到星历边界'
          return
        }
        sample=hour===unix ? result : interpolate(result,unix)
      }
      applyTime(sample)
      reset()
    } catch {
      $('timeError').textContent='读取失败，请重试'
    } finally {
      buttons.forEach(button=>button.disabled=false)
    }
  }
  $('prevDay').onclick=()=>changeTime(data.unix-86400)
  $('nextDay').onclick=()=>changeTime(data.unix+86400)
  $('initialTime').onclick=()=>changeTime(initial.unix)
  const picker=$('epochPicker'), dateField=$('epochDate'), hourField=$('epochHour')
  for(let h=0;h<24;h++) hourField.add(new Option(String(h).padStart(2,'0')+':00',h))
  $('chooseTime').onclick=()=>{
    pause()
    const local=new Date((data.unix+zoneOffset())*1000)
    $('epochTitle').textContent='观测时间 · '+(beijing?'北京时间':'UTC')
    const boundaryHour=beijing?'08:00':'00:00'
    $('epochRange').textContent='2026-01-01 '+boundaryHour+' 至 2028-01-01 '+boundaryHour
    dateField.value=local.toISOString().slice(0,10)
    hourField.value=local.getUTCHours()
    picker.showModal()
  }
  $('cancelTime').onclick=()=>picker.close()
  $('jumpTime').onclick=()=>{
    if(!dateField.reportValidity()) return
    // A date input's numeric value is midnight UTC, independent of the browser zone.
    const unix=dateField.valueAsNumber/1000+Number(hourField.value)*3600-zoneOffset()
    picker.close()
    changeTime(unix)
  }
  function fly(i) {
    pause()
    if(animation) reset()
    if(i>=2 || target>=2) {
      target=i
      reset()
      return
    }
    if(i===target) return reset()
    const from=target
    target=i
    const [a,b,d]=preset(i)
    // Orbit onto the departure side before translating the focus between bodies.
    const [exitLon,exitLat]=preset(from)
    const start=performance.now(), initial=[lon,lat,distance]
    const angle=x=>Math.atan2(Math.sin(x),Math.cos(x))
    function tick(now) {
      const t=T.MathUtils.clamp((now-start)/2000,0,1)
      if(t===1) return reset()
      const turn=T.MathUtils.smoothstep(t,0,.24)
      const u=T.MathUtils.smoothstep(t,.24,1)
      lon=initial[0]+angle(exitLon-initial[0])*turn+angle(a-exitLon)*u
      lat=T.MathUtils.lerp(T.MathUtils.lerp(initial[1],exitLat,turn),b,u)
      distance=T.MathUtils.lerp(initial[2],d,u)+Math.sin(Math.PI*u)*130000
      focus.lerpVectors(centers[from],centers[i],u)
      animation=requestAnimationFrame(tick)
      draw()
    }
    tick(start)
  }
  function zoom(factor) {
    if(animation || tour) return
    distance=T.MathUtils.clamp(distance*factor,radii[target]*1.08,Math.max(150000,radii[target]*40))
    draw()
  }
  canvas.onwheel=e=>flight.active ? flight.adjust(e.deltaY) : zoom(Math.exp(T.MathUtils.clamp(e.deltaY,-180,180)*.0015))
  canvas.onpointerdown=e=>{
    if(flight.active || animation || tour || e.button || drag) return
    canvas.setPointerCapture(e.pointerId)
    drag={id:e.pointerId,x:e.clientX,y:e.clientY,lon,lat}
  }
  canvas.onlostpointercapture=()=>drag=null
  canvas.onpointermove=e=>{
    if(drag?.id!==e.pointerId || animation) return
    const dx=e.clientX-drag.x,dy=e.clientY-drag.y
    if(!drag.moved && Math.hypot(dx,dy)<4) return
    drag.moved=true
    lon=drag.lon-dx*.005
    lat=T.MathUtils.clamp(drag.lat+dy*.005,-1.55,1.55)
    draw()
  }
  canvas.onpointerup=e=>{
    if(drag?.id!==e.pointerId || drag.moved) return
    const ray=new T.Raycaster()
    ray.setFromCamera({x:2*e.clientX/innerWidth-1,y:1-2*e.clientY/innerHeight},camera)
    const hit=ray.intersectObjects(bodies)[0]
    if(hit && hit.object!==bodies[target]) fly(bodies.indexOf(hit.object))
  }
  $('near').onclick=()=>zoom(.8)
  $('far').onclick=()=>zoom(1.25)
  $('home').onclick=reset
  $('earth').onclick=()=>fly(0)
  $('moon').onclick=()=>fly(1)
  marker.onclick=()=>fly(1-target)
  function resize() {
    if(!active) return
    // Keep a whole disk in view on rotation without undoing a manual zoom.
    const fit=!flight.active && !animation && distance===viewingDistance(target)
    renderer.setSize(innerWidth,innerHeight)
    camera.aspect=innerWidth/innerHeight
    if(fit) distance=viewingDistance(target)
    camera.updateProjectionMatrix()
    if(distance) draw()
  }
  window.addEventListener('resize',resize)
  return enabled=>{
    active=enabled
    if(!enabled) {
      if(tour) closeTour()
      flight.leave()
      pause()
      drag=null
      if(animation) reset()
      return
    }
    resize()
    if(!distance) {
      reset()
      const end=distance, start=performance.now()
      function approach(now) {
        const t=T.MathUtils.smoothstep(now-start,0,950)
        if(t===1) return reset()
        distance=T.MathUtils.lerp(95000,end,t)
        animation=requestAnimationFrame(approach)
        draw()
      }
      if(!matchMedia('(prefers-reduced-motion: reduce)').matches) approach(start)
    }
  }
}
