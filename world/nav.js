'use strict';
/* ================= navigation: one grid per floor, joined at the stairs ================= */
const GS=1,GN=Math.ceil(HALF*2/GS),GN2=GN*GN,NG=new Uint8Array(NL*GN2).fill(1);
const cIdx=(x,z)=>clamp(Math.floor((x+HALF)/GS),0,GN-1)*GN+clamp(Math.floor((z+HALF)/GS),0,GN-1);
const cX=k=>-HALF+(Math.floor((k%GN2)/GN)+.5)*GS,cZ=k=>-HALF+((k%GN2)%GN+.5)*GS;
for(let i=0;i<GN;i++)for(let j=0;j<GN;j++)NG[i*GN+j]=solid(-HALF+(i+.5)*GS,-HALF+(j+.5)*GS,.4,0,0)?1:0;
for(const B of houses)for(let lv=1;lv<B.nf;lv++){const i0=Math.floor((B.x-B.hw+HALF)/GS),i1=Math.floor((B.x+B.hw+HALF)/GS),j0=Math.floor((B.z-B.hd+HALF)/GS),j1=Math.floor((B.z+B.hd+HALF)/GS);
 for(let i=i0;i<=i1;i++)for(let j=j0;j<=j1;j++)NG[lv*GN2+i*GN+j]=solid(-HALF+(i+.5)*GS,-HALF+(j+.5)*GS,.4,lv,0)?1:0}
function navPatch(x0,z0,x1,z1,lv){for(let i=Math.floor((x0+HALF)/GS)-1;i<=Math.floor((x1+HALF)/GS)+1;i++)for(let j=Math.floor((z0+HALF)/GS)-1;j<=Math.floor((z1+HALF)/GS)+1;j++)if(i>=0&&j>=0&&i<GN&&j<GN)NG[lv*GN2+i*GN+j]=solid(-HALF+(i+.5)*GS,-HALF+(j+.5)*GS,.4,lv,0)?1:0}
const PORT=new Map(),PST=new Map();let badStairs=0;
const stPt=(st,t)=>{const cxm=(st.x0+st.x1)/2,czm=(st.z0+st.z1)/2;return st.up==='N'?{x:cxm,z:st.z1-t*(st.z1-st.z0)}:st.up==='S'?{x:cxm,z:st.z0+t*(st.z1-st.z0)}:st.up==='E'?{x:st.x0+t*(st.x1-st.x0),z:czm}:{x:st.x1-t*(st.x1-st.x0),z:czm}};
for(const st of stairs){const p=stPt(st,.83),k=cIdx(p.x,p.z);if(!inR(st,cX(k),cZ(k))){badStairs++;continue}
 const lo=st.lv*GN2+k,hi=(st.lv+1)*GN2+k;NG[lo]=NG[hi]=0;PORT.set(lo,hi);PORT.set(hi,lo);PST.set(lo,st);PST.set(hi,st);
 const a=stPt(st,.95),b=stPt(st,.35);st.px=a.x;st.pz=a.z;st.bx=b.x;st.bz=b.z}
// every room must be reachable from the street: flood each building's floors from outside, and pull any
// room's search spot onto ground people can actually reach (or write the room off if there is none)
let movedSites=0,lostSites=0;
for(const B of houses){if(B.nf<2)continue;const x0=Math.floor(B.x-B.hw-2),x1=Math.ceil(B.x+B.hw+2),z0=Math.floor(B.z-B.hd-2),z1=Math.ceil(B.z+B.hd+2);
 const seen=new Set(),q=[],push=k=>{if(!NG[k]&&!seen.has(k)){seen.add(k);q.push(k)}};
 for(let x=x0;x<=x1;x++){push(cIdx(x+.5,z0+.5));push(cIdx(x+.5,z1+.5))}for(let z=z0;z<=z1;z++){push(cIdx(x0+.5,z+.5));push(cIdx(x1+.5,z+.5))}
 while(q.length){const cur=q.pop(),o=cur-cur%GN2,c=cur%GN2,ci=Math.floor(c/GN),cj=c%GN;
  for(const[di,dj]of[[1,0],[-1,0],[0,1],[0,-1]]){const ni=ci+di,nj=cj+dj,x=-HALF+(ni+.5)*GS,z=-HALF+(nj+.5)*GS;if(x<x0||x>x1||z<z0||z>z1)continue;push(o+ni*GN+nj)}
  const pk=PORT.get(cur);if(pk!==undefined)push(pk)}
 for(const s of B.rooms){if(seen.has(s.lv*GN2+cIdx(s.x,s.z)))continue;let best=null,bd=1e9;
  for(const k of seen){if(Math.floor(k/GN2)!==s.lv)continue;const x=cX(k),z=cZ(k);if(!s.rects.some(r=>inR(r,x,z)))continue;const d=Math.hypot(x-s.x,z-s.z);if(d<bd){bd=d;best=k}}
  if(best!==null){s.x=cX(best);s.z=cZ(best);movedSites++}else{s.stock=Z();lostSites++}}}
const gS=new Float32Array(NL*GN2),came=new Int32Array(NL*GN2),seen=new Uint32Array(NL*GN2),closed=new Uint32Array(NL*GN2);let gen=0;
function freeCell(lv,k){const o=lv*GN2;if(!NG[o+k])return o+k;const i0=Math.floor(k/GN),j0=k%GN;for(let r=1;r<8;r++)for(let di=-r;di<=r;di++)for(let dj=-r;dj<=r;dj++){const i=i0+di,j=j0+dj;if(i<0||j<0||i>=GN||j>=GN)continue;if(!NG[o+i*GN+j])return o+i*GN+j}return -1}
function gridLos(ax,az,bx,bz,lv=0){const o=lv*GN2,d=Math.hypot(bx-ax,bz-az),n=Math.ceil(d/.5);for(let i=1;i<n;i++){const t=i/n;if(NG[o+cIdx(ax+(bx-ax)*t,az+(bz-az)*t)])return false}return true}
const HP=[],HF=[];
function hpush(k,f){HP.push(k);HF.push(f);let i=HP.length-1;while(i>0){const p=(i-1)>>1;if(HF[p]<=HF[i])break;[HP[p],HP[i]]=[HP[i],HP[p]];[HF[p],HF[i]]=[HF[i],HF[p]];i=p}}
function hpop(){const top=HP[0],lk=HP.pop(),lf=HF.pop();if(HP.length){HP[0]=lk;HF[0]=lf;let i=0;for(;;){const l=i*2+1,r=l+1;let m=i;if(l<HP.length&&HF[l]<HF[m])m=l;if(r<HP.length&&HF[r]<HF[m])m=r;if(m===i)break;[HP[m],HP[i]]=[HP[i],HP[m]];[HF[m],HF[i]]=[HF[i],HF[m]];i=m}}return top}
function astar(sx,sz,slv,tx,tz,tlv){gen++;HP.length=HF.length=0;const s=freeCell(slv,cIdx(sx,sz)),t=freeCell(tlv,cIdx(tx,tz));if(s<0||t<0)return null;
 const tc=t%GN2,ti=Math.floor(tc/GN),tj=tc%GN;const h=k=>{const c=k%GN2,di=Math.abs(Math.floor(c/GN)-ti),dj=Math.abs(c%GN-tj);return(Math.max(di,dj)+.414*Math.min(di,dj))*1.25};
 seen[s]=gen;gS[s]=0;came[s]=-1;hpush(s,h(s));let n=0;
 const relax=(k,ng,cur)=>{if(seen[k]!==gen||ng<gS[k]){seen[k]=gen;gS[k]=ng;came[k]=cur;hpush(k,ng+h(k))}};
 while(HP.length&&n<70000){const cur=hpop();if(closed[cur]===gen)continue;closed[cur]=gen;if(cur===t)break;n++;
  const o=cur-cur%GN2,c=cur%GN2,ci=Math.floor(c/GN),cj=c%GN;
  for(let di=-1;di<=1;di++)for(let dj=-1;dj<=1;dj++){if(!di&&!dj)continue;const ni=ci+di,nj=cj+dj;if(ni<0||nj<0||ni>=GN||nj>=GN)continue;const k=o+ni*GN+nj;if(NG[k])continue;
   const dg=di&&dj;if(dg&&(NG[o+ci*GN+nj]||NG[o+ni*GN+cj]))continue;relax(k,gS[cur]+(dg?1.414:1),cur)}
  const pk=PORT.get(cur);if(pk!==undefined)relax(pk,gS[cur]+2,cur)}
 if(closed[t]!==gen)return null;
 const cells=[];for(let k=t;k!==-1;k=came[k])cells.push(k);cells.reverse();
 const L=k=>Math.floor(k/GN2),pts=[];let ax=sx,az=sz,i=0;
 while(i<cells.length-1){const lv=L(cells[i]);
  if(L(cells[i+1])!==lv){const st=PST.get(cells[i]),up=L(cells[i+1])>lv,k=cells[i];
   if(up)pts.push({x:st.px,z:st.pz,lv,p:1},{x:st.px,z:st.pz,lv:lv+1,p:1});else pts.push({x:cX(k),z:cZ(k),lv,p:1},{x:st.bx,z:st.bz,lv:lv-1,p:1});
   const q=pts[pts.length-1];ax=q.x;az=q.z;i++;continue}
  let end=i;while(end+1<cells.length&&L(cells[end+1])===lv)end++;
  let j=Math.min(end,i+40);while(j>i+1&&!gridLos(ax,az,cX(cells[j]),cZ(cells[j]),lv))j--;ax=cX(cells[j]);az=cZ(cells[j]);pts.push({x:ax,z:az,lv});i=j}
 if(L(t)===tlv&&gridLos(ax,az,tx,tz,tlv))pts.push({x:tx,z:tz,lv:tlv});return pts.length?pts:[{x:tx,z:tz,lv:tlv}]}



