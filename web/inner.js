import * as T from './three.module.min.js'

// Flight keys are stable: Earth, Moon, Mars, Venus, Mercury, Sun, Jupiter, Saturn.
export const bodies = [
  {id:'earth', name:'地球', radius:6371, texture:'earth_daymap'},
  {id:'moon', name:'月球', radius:1737.4},
  {id:'mars', name:'火星', radius:3389.5, texture:'mars'},
  {id:'venus', name:'金星', radius:6051.8, texture:'venus_atmosphere'},
  {id:'mercury', name:'水星', radius:2439.7, texture:'mercury'},
  {id:'sun', name:'太阳', radius:695700, texture:'sun'},
  {id:'jupiter', name:'木星', radius:69911, texture:'jupiter'},
  {id:'saturn', name:'土星', radius:58232, texture:'saturn'}
]
export const SUN = 5
export const JUPITER = 6
export const SATURN = 7
export const PLANETS = [2,3,4,JUPITER,SATURN]

// Hermite position using km and km/s. Rotation is IAU body frame -> J2000.
export function planetAt(cache, id, unix) {
  const rows=cache.bodies[id].rows
  if(unix<cache.start || unix>cache.end) throw new RangeError('Outside planetary ephemeris')
  const index=(unix-cache.start)/cache.step
  const i=Math.min(Math.floor(index),rows.length-2)
  const a=rows[i], b=rows[i+1], t=index-i, v=1-t
  const xyz=[0,1,2].map(k=>
    (1+2*t)*v*v*a[k]+t*t*(1+2*v)*b[k]+cache.step*t*v*(v*a[k+3]-t*b[k+3]))
  const attitude=new T.Quaternion().fromArray(a,6).slerp(new T.Quaternion().fromArray(b,6),t)
  return {position:new T.Vector3(...xyz), attitude}
}

// A screen-facing, additive corona. It has no effect on the physical radius.
export function corona() {
  const radius=bodies[SUN].radius
  const material=new T.ShaderMaterial({
    transparent:true, depthWrite:false, blending:T.AdditiveBlending,
    vertexShader:`
      varying vec2 xy;
      void main(){
        xy=(uv-.5)*6.;
        vec4 center=modelViewMatrix*vec4(0.,0.,0.,1.);
        gl_Position=projectionMatrix*(center+vec4(position.xy,0.,0.));
      }`,
    fragmentShader:`
      varying vec2 xy;
      void main(){
        float r=length(xy), d=max(0.,r-1.);
        float ray=sin(atan(xy.y,xy.x)*23.+sin(xy.x*11.))*0.05;
        float glow=(.75*exp(-d*7.)+(.32+ray)*exp(-d*1.6))*(1.-smoothstep(2.,3.,r));
        gl_FragColor=vec4(1.,.49,.12,glow);
      }`
  })
  return new T.Mesh(new T.PlaneGeometry(radius*6,radius*6),material)
}
