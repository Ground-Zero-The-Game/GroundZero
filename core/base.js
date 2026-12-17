'use strict';
const $=id=>document.getElementById(id);
const R=(a,b)=>a+Math.random()*(b-a), clamp=(v,a,b)=>Math.max(a,Math.min(b,v)), pick=a=>a[Math.floor(Math.random()*a.length)];
const dist=(a,b)=>Math.hypot(a.x-b.x,a.z-b.z);
const DAYLEN=360,HALF=230,CELL=46,ROAD=12,RNG=20,BG=20;

/* ================= settings ================= */
const SET={shadows:true,hires:true,post:true,detail:false,minimap:true,voice:true,autoView:true,follow:true,fp:true,fcol:0x6fd36a,q:'auto',cap:60,bgPause:true,sens:1,vol:1};let HUMLOD=1;
try{Object.assign(SET,JSON.parse(localStorage.getItem('holdout.set')||'{}'))}catch(e){}
const saveSet=()=>{try{localStorage.setItem('holdout.set',JSON.stringify(SET))}catch(e){}};

/* ================= data ================= */
const RES=['food','water','scrap','ammo','meds'];
const RI={food:{n:'Food',c:0xd8b25a,css:'#d8b25a',w:1},water:{n:'Water',c:0x4aa3d8,css:'#5ab4e8',w:1},scrap:{n:'Scrap',c:0x9a948a,css:'#b8b2a6',w:1},ammo:{n:'Ammo',c:0xe47e4c,css:'#e47e4c',w:.05},meds:{n:'Meds',c:0xeeeeee,css:'#f0f0f0',w:.5}};
const Z=()=>({food:0,water:0,scrap:0,ammo:0,meds:0});
const wt=v=>v.food+v.water+v.scrap+v.ammo*.05+v.meds*.5;
const FT={
 storage:{n:'Storage',cost:15,work:20,col:0x7a6a4e,d:'+80 of every resource, +800 ammo'},
 beds:{n:'Bunkhouse',cost:12,work:20,col:0x6a5a7a,d:'+6 beds. Rested people work faster and stay happier'},
 garden:{n:'Garden',cost:18,work:25,col:0x5f8a3a,slots:3,job:'farm',d:'Up to 3 farmers, about 5 food a day each. Uses water'},
 well:{n:'Water collector',cost:14,work:20,col:0x3a7aa0,slots:2,job:'water',d:'4 water a day on its own, +8 per worker'},
 workshop:{n:'Workshop',cost:25,work:35,col:0x8a5a3a,slots:2,job:'craft',d:'Crafters turn scrap into ammo, or scrap and water into meds'},
 infirmary:{n:'Infirmary',cost:28,work:35,col:0xc8c8c8,slots:1,job:'medic',d:'A medic heals everyone in the base fast, using meds'},
 tower:{n:'Watchtower',cost:20,work:30,col:0x5a5a5a,d:'Guards here shoot farther. +6 morale'},
 blacksmith:{n:'Blacksmith',cost:30,work:40,col:0x9a4a2a,d:'Forges wall reinforcements: +30% wall health. Later: tools and melee weapons'},
 barracks:{n:'Barracks',cost:26,work:35,col:0x5a6a3a,d:'+10 beds for fighters, with a rifle rack and a training yard'}
};
const JOBS={idle:'Idle',follow:'Follow you',guard:'Guard',farm:'Farmer',water:'Water worker',craft:'Crafter',medic:'Medic',build:'Builder',scav:'Scavenger',haul:'Hauler'};
const STATION={farm:'garden',water:'well',craft:'workshop',medic:'infirmary'};
const TRAITS={'Packmule':'Carries 50% more','Sharpshooter':'Much better aim','Green thumb':'Farms 40% faster','Tinkerer':'Crafts 40% faster','Light eater':'Eats 40% less','Insomniac':'Needs less sleep','Tough':'+40 health','Quick':'Moves 15% faster','Hoarder':'Brings home 30% more loot'};
const SITE={
 living:{n:'Living room',col:0xb8a27a,s:{scrap:[1,4],food:[0,2],ammo:[0,10]}},
 kitchen:{n:'Kitchen',col:0xd8b25a,s:{food:[4,10],water:[3,8]}},
 bedroom:{n:'Bedroom',col:0x9a7ab0,s:{scrap:[1,3],ammo:[0,25],meds:[0,1],food:[0,1]}},
 bath:{n:'Bathroom',col:0xf0f0f0,s:{meds:[1,4],water:[1,3]}},
 garage:{n:'Garage',col:0x9a948a,s:{scrap:[6,14],ammo:[0,15]}},
 grocery:{n:'Grocery floor',col:0xd8b25a,s:{food:[20,40],water:[12,25]}},
 pharmacy:{n:'Pharmacy counter',col:0xf0f0f0,s:{meds:[8,16],water:[2,6]}},
 gunshop:{n:'Gun counter',col:0xe47e4c,s:{ammo:[100,200],scrap:[2,6]}},
 hardware:{n:'Hardware aisles',col:0x9a948a,s:{scrap:[35,70]}},
 warehouse:{n:'Warehouse floor',col:0x8a7a5a,s:{scrap:[20,35],food:[10,22],water:[10,22]}},
 stockroom:{n:'Stockroom',col:0x7a6a4e,s:{}},
 office:{n:'Office',col:0x6a7a8a,s:{scrap:[2,5],meds:[0,2],ammo:[0,10]}},
 dining:{n:'Dining room',col:0xa88a6a,s:{food:[0,3],scrap:[0,2]}},
 hall:{n:'Hallway',col:0x8a8478,s:{scrap:[0,1],ammo:[0,6]}}
};
const BK={house:{n:'House',w:14},grocery:{n:'Grocery',w:1.4},pharmacy:{n:'Pharmacy',w:1},gunshop:{n:'Gun shop',w:.8},hardware:{n:'Hardware store',w:1.2},warehouse:{n:'Warehouse',w:0},apartment:{n:'Apartment block',w:0}};
const TEAMS=['alpha','bravo','charlie','delta'];
const S={time:.3,day:1,mode:'tps',fp:true,menu:true,speed:1,pausedU:false,clock:0,hordeDay:0,spT:0,facT:0,kills:0,flash:0,lockFail:false,pathBudget:0,
 viewL:0,today:{looted:0,hauled:0,grown:0,water:0,crafted:0,eaten:0,drunk:0},yday:null,search:null,sleepFF:false};
const FAC={
 you:{name:'Your colony',col:0x6fd36a,css:'#6fd36a'},
 wardens:{name:'Wardens',col:0x4a7fe0,rep:10,need:40,home:{x:-165,z:-165},cost:'',css:'#7aa7f0'},
 scrappers:{name:'Scrappers',col:0xe0902e,rep:0,need:25,home:{x:165,z:-160},cost:'4 scrap',css:'#f0aa5a'},
 reavers:{name:'Reavers',col:0xc8352d,rep:-50,need:55,home:{x:160,z:165},cost:'',css:'#ef6a5f'},
 drifters:{name:'Drifters',col:0x8f8f86,rep:5,need:0,cost:'2 food',css:'#bdbdb4'}
};
const FL=['wardens','scrappers','reavers','drifters'];
const REL={'reavers|wardens':-80,'reavers|scrappers':-40,'scrappers|wardens':20};
const frel=(a,b)=>REL[[a,b].sort().join('|')]||0;
// distinctive first names: none doubles as a common word, so spoken orders stay unambiguous
const NAMES='Zed Mara Jonah Rosa Dex Lena Tobi Wren Nadia Juno Remy Hank Faye Gus Cass Nico Tova Odie Vic Yara Eli Abe Bram Cleo Dov Esme Finn Gail Hugo Jax Mina Ned Quin Rhea Sid Uma Vee Ozzy Lev Pia Raul Suki Theo Ugo Wanda Xavi Yuri Zoya Arlo Bex Cyrus Dara Enzo Fern Gia Hollis Igor Jada Kofi Luca Milo Noor Otto Petra Rafe Sven Tali Vito Wyatt Yusuf Zane Anya Boris Carlos Dmitri Edie Flynn Greta Hector Ines Jonas Kenji Lars Maeve Nils Olga Pablo Rocco Sasha Tomas Ursa Vera Willa Ximena Yosef Zelda'.split(' ');
const BNAMES=['Home Base','FOB Alpha','FOB Bravo','FOB Charlie','FOB Delta'];

/* ================= three ================= */
const LIN=c=>new THREE.Color(c).convertSRGBToLinear();
const ren=new THREE.WebGLRenderer({antialias:false,powerPreference:'high-performance'});
ren.shadowMap.type=THREE.PCFSoftShadowMap;ren.outputEncoding=THREE.sRGBEncoding;ren.toneMapping=THREE.ACESFilmicToneMapping;ren.toneMappingExposure=1.25;
$('game').appendChild(ren.domElement);const cvs=ren.domElement;ren.info.autoReset=false;
const VIG=document.createElement('div');VIG.style.cssText='position:absolute;inset:0;pointer-events:none;background:radial-gradient(ellipse at center,rgba(0,0,0,0) 52%,rgba(12,8,4,.55) 100%)';$('game').appendChild(VIG);
const scene=new THREE.Scene();scene.fog=new THREE.FogExp2(0x55524a,.005);scene.background=new THREE.Color(0x55524a);
const cam=new THREE.PerspectiveCamera(65,innerWidth/innerHeight,.1,900);
const SKYU={uSun:{value:new THREE.Vector3(0,1,0)},uZen:{value:new THREE.Color()},uHor:{value:new THREE.Color()},uSunC:{value:new THREE.Color()},uNight:{value:0},uT:{value:0},uDay:{value:1},uCov:{value:.45}};
const SKY=new THREE.Mesh(new THREE.SphereGeometry(700,32,16),new THREE.ShaderMaterial({side:THREE.BackSide,depthWrite:false,uniforms:SKYU,
 vertexShader:'varying vec3 vD;void main(){vD=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
 fragmentShader:`uniform vec3 uSun,uZen,uHor,uSunC;uniform float uNight,uT,uDay,uCov;varying vec3 vD;
float h21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float vn(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h21(i),h21(i+vec2(1.,0.)),f.x),mix(h21(i+vec2(0.,1.)),h21(i+vec2(1.,1.)),f.x),f.y);}
float fb(vec2 p){float s=0.,a=.5;for(int i=0;i<5;i++){s+=vn(p)*a;p=p*2.03+vec2(1.7,9.2);a*=.5;}return s;}
void main(){vec3 d=normalize(vD);float y=d.y;
 vec3 c=mix(uHor,uZen,pow(clamp(y,0.,1.),.5));
 float mu=max(dot(d,uSun),0.);
 c+=uSunC*(pow(mu,8.)*.22+pow(mu,90.)*.5)*uDay;
 float cov=0.;
 if(y>0.){vec2 uv=d.xz/(y+.08)*.9+vec2(uT*.003,uT*.001);
  float n=fb(uv*1.3);cov=smoothstep(.62-uCov*.25,.86-uCov*.2,n)*smoothstep(0.,.18,y);
  float sh=fb(uv*1.3+uSun.xz*.06);float lit=clamp(.55+(n-sh)*4.,0.,1.);
  vec3 cs=uZen*.5+uHor*.45,cl=uSunC*(.45+.65*uDay)+uHor*.3;
  vec3 cc=mix(cs,cl,lit)*(1.-.75*uNight)+uHor*.1;
  c=mix(c,cc,cov*.92);}
 c+=uSunC*smoothstep(.99955,.9998,mu)*40.*uDay*(1.-cov);
 if(uNight>0.){vec3 q=floor(d*420.);float st=step(.9975,fract(sin(dot(q,vec3(12.9898,78.233,37.719)))*43758.5453));c+=vec3(.9,.95,1.)*st*uNight*uNight*uNight*smoothstep(.05,.3,y)*(1.-cov)*1.5;}
 c=mix(c,uHor,smoothstep(.02,-.08,y));
 gl_FragColor=vec4(c,1.);
 #include <tonemapping_fragment>
 #include <encodings_fragment>
}`}));SKY.renderOrder=-10;SKY.frustumCulled=false;scene.add(SKY);
const ZC2=new THREE.Color(),ZNd=new THREE.Color(0x4a7ab8),ZNk=new THREE.Color(0x4a4a78),ZNn=new THREE.Color(0x02040a),SUNC=LIN(0xfff0dc),SUNK=LIN(0xff8038),MOONC=LIN(0x7f93c8);
const HSKY=LIN(0xa8c0e0),HSKN=LIN(0x34446a),HGND=LIN(0x6a5a48),HGNN=LIN(0x141418);
const hemi=new THREE.HemisphereLight(LIN(0xbcd0e0),LIN(0x5a4a36),.6);scene.add(hemi);
const sun=new THREE.DirectionalLight(LIN(0xffe2b8),2.2);sun.shadow.mapSize.set(2048,2048);
sun.shadow.bias=-.0005;sun.shadow.normalBias=.04;Object.assign(sun.shadow.camera,{left:-70,right:70,top:70,bottom:-70,near:1,far:300});scene.add(sun,sun.target);
const flash=new THREE.SpotLight(0xfff1d0,0,45,.55,.6,1);scene.add(flash,flash.target);
