import * as T from './three.module.min.js'
import {bodies, SATURN} from './inner.js'

// Main ring boundaries in km from Saturn's center, PDS Ring-Moon Systems Node.
const inner=74491, outer=136770
const division=(117500+122050)/2
const radius=bodies[SATURN].radius
const profile=`
  uniform sampler2D bands;
  uniform vec3 pole;
  // Map the radial 2K strip to C, B, the Cassini Division, and A.
  vec4 sampleRing(float r){
    float x;
    if(r<91975.) x=mix(170.,610.,(r-74491.)/(91975.-74491.));
    else if(r<117500.) x=mix(610.,1377.,(r-91975.)/(117500.-91975.));
    else if(r<122050.) x=mix(1377.,1500.,(r-117500.)/(122050.-117500.));
    else x=mix(1500.,1927.,(r-122050.)/(136770.-122050.));
    return texture2D(bands,vec2(x/2048.,.5));
  }
`

// Project the ring opacity along parallel rays onto the globe.
export const ringShadow=profile+`
  float shadow(vec3 N, vec3 sun){
    float elevation=dot(sun,pole);
    if(abs(elevation)<.0001) return 1.;
    vec3 surfacePoint=N*${radius}.;
    float t=-dot(surfacePoint,pole)/elevation;
    float r=length(surfacePoint+t*sun);
    if(t<=0. || r<${inner}. || r>${outer}.) return 1.;
    return 1.-.74*sampleRing(r).a;
  }
`

export function createRings(loader,sun,redraw) {
  const pole=new T.Vector3()
  const bands=loader.load('/textures/2k_saturn_ring_alpha.png',redraw)
  const uniforms={pole:{value:pole}, bands:{value:bands}}
  const material=new T.ShaderMaterial({
    uniforms:{...uniforms,sun:{value:sun}},
    transparent:true, depthWrite:false, side:T.DoubleSide, forceSinglePass:true,
    vertexShader:`
      varying vec3 relative;
      void main(){
        relative=mat3(modelMatrix)*position;
        gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);
      }`,
    fragmentShader:profile+`
      uniform vec3 sun;
      varying vec3 relative;
      void main(){
        vec4 band=sampleRing(length(relative));
        // In Saturn's shadow, the line to the Sun intersects the planet.
        float light=dot(relative,sun)>0. ? 1. :
          smoothstep(${radius-600}.,${radius+600}.,length(cross(relative,sun)));
        float face=gl_FrontFacing ? 1. : -1.;
        float lit=smoothstep(-.06,.06,face*dot(sun,pole));
        vec3 ice=pow(band.rgb,vec3(.79))*vec3(1.54,1.49,1.38);
        ice*=mix(.16,mix(.58,1.,lit),light);
        gl_FragColor=vec4(ice,band.a);
      }`
  })
  const mesh=new T.Mesh(new T.RingGeometry(inner,outer,384),material)
  function align(center,attitude) {
    mesh.position.copy(center)
    mesh.quaternion.copy(attitude)
    pole.set(0,0,1).applyQuaternion(attitude)
  }
  function locate(position) {
    const offset=position.clone().sub(mesh.position)
    const height=offset.dot(pole)
    const r=Math.sqrt(Math.max(0,offset.lengthSq()-height*height))
    const distance=Math.hypot(height,Math.max(0,inner-r,r-outer))
    const zone=r<inner?'主环内侧':r<91975?'C 环':r<117500?'B 环':
      r<122050?'卡西尼环缝':r<=outer?'A 环':'主环外侧'
    return {height,distance,zone}
  }
  return {mesh,uniforms,pole,align,locate}
}

// A guided camera path, not a spacecraft trajectory. At t=.5 the eye
// crosses Saturn's equatorial plane in the middle of the Cassini Division.
export function ringPass(pole,sun,distance,t) {
  const u=Math.sin(Math.PI*(t-.5))
  const side=sun.dot(pole)<0?-1:1
  const radial=sun.clone().projectOnPlane(pole).normalize()
    .applyAxisAngle(pole,.75+.46*(u+1))
  const tangent=new T.Vector3().crossVectors(pole,radial)
  const tilt=.39
  const h=-side*u*(4200+(distance*Math.sin(tilt)-4200)*u*u)
  const r=division+(distance*Math.cos(tilt)-division)*u**4-14000*u*(1-u*u)
  const eye=radial.multiplyScalar(r).addScaledVector(pole,h)
  // Look along the bands during the pass, then return to a centered view.
  const look=tangent.multiplyScalar(79000*(1-u*u)**2)
    .addScaledVector(pole,-side*25000*(1-u*u)**3)
  return {eye,look,height:h}
}
