const names = {"27919": "参宿四", "25273": "参宿五", "25865": "参宿三", "26246": "参宿二", "26662": "参宿一", "24378": "参宿七", "27298": "参宿六", "53905": "天枢", "53754": "天璇", "57828": "天玑", "59592": "天权", "62757": "玉衡", "65173": "开阳", "67088": "摇光", "90979": "织女星", "97338": "牛郎星", "101767": "天津四", "32263": "天狼星", "11734": "北极星", "37173": "南河三", "37718": "北河三", "24549": "五车二", "21368": "毕宿五", "744": "王良一", "3172": "王良四", "4417": "策", "6672": "阁道三", "8867": "阁道二"}
const paths = [[[27919,25273,25865,24378,27298,26662,27919],[25865,26246,26662]],[[53905,53754,57828,59592,53905],[59592,62757,65173,67088]],[[90979,97338,101767,90979]],[[32263,37173,27919,32263]],[[32263,37173,37718,24549,21368,24378,32263]],[[744,3172,4417,6672,8867]]]
const $ = selector => document.querySelector(selector)
const sky = $('#sky'), ctx = sky.getContext('2d'), rad = Math.PI / 180
const input = $('form input'), results = $('#results')
const groups = ['猎户座','北斗七星','夏季大三角','冬季大三角','冬季六边形','仙后座']
let stars, byId, selected, ra, dec, fov, scale, group, frame, drag
let points = [], visible = new Map()
const clamp = (x,min,max) => Math.min(max,Math.max(min,x))

function vector(a,d) {
  return [Math.cos(d)*Math.cos(a), Math.cos(d)*Math.sin(a), Math.sin(d)]
}
function draw() {
  frame = null
  const w = innerWidth, h = innerHeight, ratio = Math.min(devicePixelRatio,2)
  if (sky.width !== Math.round(w*ratio) || sky.height !== Math.round(h*ratio)) {
    sky.width = Math.round(w*ratio)
    sky.height = Math.round(h*ratio)
    sky.style.width = w+'px'
    sky.style.height = h+'px'
  }
  ctx.setTransform(ratio,0,0,ratio,0,0)
  ctx.clearRect(0,0,w,h)
  scale = h/(2*Math.tan(fov*rad/2))
  const c = Math.cos(ra), s = Math.sin(ra), u = Math.sin(dec), v = Math.cos(dec)
  const cx = w*(w>850 && !$('aside').hidden ? .415 : .5)
  function project([x,y,z]) {
    const a = x*c+y*s, depth = a*v+z*u
    if (depth < .01) return
    return [cx+scale*(x*s-y*c)/depth,h*.47+scale*(a*u-z*v)/depth]
  }
  function line(coords,color) {
    ctx.beginPath()
    let connected = false
    for (const p of coords) {
      if (p) connected ? ctx.lineTo(...p) : ctx.moveTo(...p)
      connected = !!p
    }
    ctx.strokeStyle = color
    ctx.stroke()
  }
  if ($('#grid').classList.contains('active')) {
    for(let a=0;a<360;a+=15)
      line(Array.from({length:181},(_,i)=>project(vector(a*rad,(i-90)*rad))),'#99cfff22')
    for(let d=-80;d<=80;d+=10)
      line(Array.from({length:361},(_,i)=>project(vector(i*rad,d*rad))),'#99cfff22')
  }
  points = []
  visible.clear()
  for(const star of stars) {
    const p = project(star.vec)
    if (!p || p[0]<-25 || p[0]>w+25 || p[1]<-25 || p[1]>h+25) continue
    points.push([star,...p])
    visible.set(star.id,p)
  }
  if (group>=0 && $('#lines').classList.contains('active'))
    for(const path of paths[group]) line(path.map(id=>project(byId.get(id).vec)),'#81dbee85')
  for(const [star,x,y] of points) {
    const r = clamp(.47+Math.max(0,7-star.mag)**2*.048,.5,4)
    const color = star.ci>1.15 ? '#ffc48d' : star.ci>.55 ? '#fff1d5' : '#bcdcff'
    ctx.globalAlpha = clamp((8-star.mag)*.2,.13,1)
    if (star.mag<3.6) {
      const size = r*8
      const glow = ctx.createRadialGradient(x,y,0,x,y,size)
      glow.addColorStop(0,color)
      glow.addColorStop(.18,color+'50')
      glow.addColorStop(1,color+'00')
      ctx.fillStyle = glow
      ctx.fillRect(x-size,y-size,2*size,2*size)
      if(star.mag<1.7) {
        line([[x-r*4,y],[x+r*4,y]],color+'66')
        line([[x,y-r*4],[x,y+r*4]],color+'66')
      }
    }
    ctx.fillStyle = star.mag<2 ? '#fff' : color
    ctx.beginPath()
    ctx.arc(x,y,r,0,2*Math.PI)
    ctx.fill()
  }
  ctx.globalAlpha = 1
  ctx.font = '13px "Microsoft Yahei",sans-serif'
  if(reference && visible.has(reference.id)) {
    const start = visible.get(reference.id)
    if(selected && visible.has(selected.id)) {
      ctx.setLineDash([5,5])
      line([start,visible.get(selected.id)],'#ffda97aa')
      ctx.setLineDash([])
    }
    ctx.strokeStyle = '#ffda97'
    ctx.beginPath()
    ctx.arc(...start,10,0,2*Math.PI)
    ctx.stroke()
  }
  const placed = []
  for(const [star,x,y] of points.slice().reverse()) {
    if(star===selected) {
      ctx.strokeStyle = '#91f6ff'
      ctx.beginPath()
      ctx.arc(x,y,14,0,2*Math.PI)
      ctx.stroke()
    }
    if(!$('#labels').classList.contains('active') || (!names[star.id] && star!==selected)) continue
    if(placed.some(([a,b])=>Math.abs(a-x)<68 && Math.abs(b-y)<19)) continue
    ctx.fillStyle = star===selected?'#91f6ff':'#c4d7ec'
    ctx.fillText(names[star.id]||star.name,x+17,y-8)
    placed.push([x,y])
  }
  $('output').textContent = '视场 '+fov.toFixed(1)+'°　·　'+stars.length.toLocaleString()+' 颗恒星'
}
function refresh() {
  if(stars && !frame) frame = requestAnimationFrame(draw)
}
let reference = null
function updateAngle() {
  $('#fitPair').hidden = !reference || selected===reference
  $('#fitPair').textContent = '两星同屏'
  $('#measure').textContent = reference ? '清除测角起点' : '设为测角起点'
  const label = $('#angle')
  if(!reference) {
    label.textContent = ''
    return
  }
  const name = names[reference.id] || reference.name
  if(selected===reference) {
    label.textContent = '请点选或搜索另一颗星'
    return
  }
  // For unit directions the chord length is 2 sin(angle / 2).
  const chord = Math.hypot(...reference.vec.map((x,i)=>x-selected.vec[i]))
  const angle = 2*Math.asin(Math.min(1,chord/2))/rad
  label.textContent = '与'+name+'相距 '+angle.toFixed(3)+'°'
}
$('#fitPair').onclick=()=>{
  // The normalized sum bisects the shorter great-circle arc.
  const [x,y,z] = reference.vec.map((v,i)=>v+selected.vec[i])
  const a = Math.atan2(y,x), d = Math.atan2(z,Math.hypot(x,y))
  const compact = innerWidth<=850
  const cx = innerWidth*(compact ? .5 : .415), cy = innerHeight*.47
  const right = compact ? innerWidth : $('aside').getBoundingClientRect().left
  const horizontal = Math.min(cx-$('section').getBoundingClientRect().right,right-cx)-24
  const vertical = Math.min(cy-112,$('nav').getBoundingClientRect().top-cy)-24
  // Both projected offsets have the same magnitude and opposite signs.
  const [u,v,w] = reference.vec
  const depth = Math.hypot(x,y,z)/2
  const dx = u*Math.sin(a)-v*Math.cos(a)
  const dy = (u*Math.cos(a)+v*Math.sin(a))*Math.sin(d)-w*Math.cos(d)
  const tangent = Math.max(Math.abs(dx)/horizontal,Math.abs(dy)/vertical)*innerHeight/(2*depth)
  const required = 2*Math.atan(tangent)/rad
  if(depth<.01 || horizontal<=0 || vertical<=0 || required>115) {
    $('#fitPair').textContent = '当前视场无法同屏'
    return
  }
  ra = a
  dec = d
  fov = clamp(required*1.1,2,115)
  if(compact) $('aside').hidden = true
  refresh()
}
$('#measure').onclick=()=>{
  reference = reference ? null : selected
  updateAngle()
  refresh()
}
function show(star,center=false) {
  selected = star
  updateAngle()
  $('aside').hidden = false
  $('h2').textContent = names[star.id] || star.name
  $('#sub').textContent = (names[star.id]?star.name+' · ':'')+'HYG '+star.id
  const fields = {'视星等':star.mag.toFixed(2),'距离估计':star.distance_known?(star.distance_pc*3.26156).toFixed(1)+' 光年':'未知',
    '赤经':star.ra_hours.toFixed(4)+' h','赤纬':star.dec_degrees.toFixed(3)+'°'}
  $('dl').replaceChildren()
  for(const [key,value] of Object.entries(fields)) {
    const dt = document.createElement('dt'), dd = document.createElement('dd')
    dt.textContent = key
    dd.textContent = value
    $('dl').append(dt,dd)
  }
  if(center) {
    ra = star.ra_hours*15*rad
    dec = star.dec_degrees*rad
  }
  refresh()
}
function tour(i) {
  group = i
  Array.from($('nav').children).forEach((b,j)=>b.classList.toggle('active',i===j))
  const members = [...new Set(paths[i].flat())].map(id=>byId.get(id))
  const [x,y,z] = [0,1,2].map(k=>members.reduce((sum,m)=>sum+m.vec[k],0))
  ra = Math.atan2(y,x)
  dec = Math.atan2(z,Math.hypot(x,y))
  fov = Math.min(110,[34,43,62,55,79,36][i]*Math.max(1,innerHeight/innerWidth))
  show(members.reduce((a,b)=>a.mag<b.mag?a:b))
  if(innerWidth<=850) $('aside').hidden = true
}
function zoom(factor) {
  if(!stars) return
  fov = clamp(fov*factor,2,115)
  refresh()
}
sky.onwheel = e=>zoom(Math.exp(clamp(e.deltaY,-150,150)*.0015))
sky.onpointerdown = e=>{
  if(!scale || e.button!==0 || drag) return
  results.hidden = true
  sky.setPointerCapture(e.pointerId)
  drag = {id:e.pointerId,x:e.clientX,y:e.clientY,ra,dec}
}
sky.onpointermove = e=>{
  if(drag?.id!==e.pointerId) return
  const dx=e.clientX-drag.x, dy=e.clientY-drag.y
  if(!drag.moved && Math.hypot(dx,dy)<4) return
  drag.moved = true
  ra = drag.ra+dx/(scale*Math.max(.15,Math.cos(drag.dec)))
  dec = clamp(drag.dec+dy/scale,-Math.PI/2,Math.PI/2)
  refresh()
}
sky.onlostpointercapture = ()=>drag=null
sky.onpointerup = e=>{
  if(drag?.id!==e.pointerId) return
  if(!drag.moved) {
    let best=16, hit
    for(const [star,x,y] of points) {
      const d = Math.hypot(e.clientX-x,e.clientY-y)+Math.max(0,star.mag)
      if(d<best) {best=d;hit=star}
    }
    if(hit) show(hit)
  }
  drag=null
}
for(const id of ['lines','labels','grid']) $('#'+id).onclick=e=>{
  e.currentTarget.classList.toggle('active')
  refresh()
}
$('#plus').onclick=()=>zoom(.8)
$('#minus').onclick=()=>zoom(1.25)
$('#full').onclick=()=>document.fullscreenElement?document.exitFullscreen():document.documentElement.requestFullscreen()
$('#close').onclick=()=>{$('aside').hidden=true;selected=null;reference=null;refresh()}
$('#focus').onclick=()=>show(selected,true)
window.onresize=refresh
input.oninput=()=>{
  const q=input.value.trim().toLowerCase()
  results.replaceChildren()
  results.hidden=!q
  if(!q || !stars) return
  const matches=stars.filter(m=>m.key.includes(q)||String(m.id)===q).reverse()
  const exact = m => [String(m.id), "hyg "+m.id, m.name.toLowerCase(), names[m.id]].includes(q)
  matches.sort((a,b)=>Number(exact(b))-Number(exact(a)))
  for(const m of matches.slice(0,6)) {
    const button=document.createElement('button')
    button.textContent=(names[m.id]||m.name)+' · HYG '+m.id
    button.onclick=()=>{show(m,true);results.hidden=true;input.value=''}
    results.append(button)
  }
  if(!matches.length) results.textContent='未找到恒星，试试「天狼星」'
}
$('form').onsubmit=e=>{e.preventDefault();results.querySelector('button')?.click()}
input.onkeydown=e=>{if(e.key==='Escape') results.hidden=true}
async function init() {
  const catalog=await (await fetch('/stars.json')).json()
  stars=catalog.stars.sort((a,b)=>b.mag-a.mag)
  for(const m of stars) {
    m.vec=vector(m.ra_hours*15*rad,m.dec_degrees*rad)
    m.key=[names[m.id],m.name,'HYG '+m.id].join(' ').toLowerCase()
  }
  byId=new Map(stars.map(m=>[m.id,m]))
  groups.forEach((name,i)=>{
    const button=document.createElement('button')
    button.textContent=name
    button.onclick=()=>tour(i)
    $('nav').append(button)
  })
  tour(0)
  $("#mode").disabled=false
  $('#notice').hidden=true
  // A local preview can open a specific destination without starting motion.
  const id=location.hash.slice(1)
  if(/^(earth|moon|mars|venus|mercury|sun|jupiter|saturn)$/.test(id)) {
    await $('#mode').onclick()
    document.getElementById('visit-'+id)?.click()
  }
}
init().catch(e=>{$('#notice').textContent='星表加载失败，请通过 Web.cmd 启动';console.error(e)})

let orbit
$('#mode').onclick=async function(){
  const enabled=!document.body.classList.contains('space')
  this.disabled=true
  try {
    if(!orbit) {
      this.textContent='载入中…'
      orbit=await (await import('/orbit.js')).create(stars)
    }
    document.body.classList.toggle('space',enabled)
    results.hidden=true
    $("#notice").hidden=true
    orbit(enabled)
    this.textContent=enabled?'← 星空地图':'宇宙探索 ↗'
    if(!enabled) refresh()
  } catch(error) {
    console.error(error)
    document.body.classList.remove('space')
    this.textContent='重试探索'
    $('#notice').hidden=false
    $('#notice').textContent='无法加载三维视图，请检查 WebGL 2 和本地服务'
  } finally {
    this.disabled=false
  }
}
