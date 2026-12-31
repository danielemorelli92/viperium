// The die with a hundred faces of the loot rolls, drawn here from its geometry.
// A die with a hundred faces: the planes that touch a ball at a hundred even
// points, cut by each other. draw(x, y, r, R, o) gives its SVG.
const N=100,dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2],cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
const norm=a=>{const l=Math.hypot(...a);return a.map(v=>v/l)};
let P=[...Array(N)].map((_,i)=>{const z=1-(2*i+1)/N,q=Math.sqrt(1-z*z),a=i*2.399963;return[q*Math.cos(a),q*Math.sin(a),z]});
for(let k=0;k<120;k++)P=P.map((p,i)=>{const f=[0,0,0];P.forEach((q,j)=>{if(i!=j){const d=[p[0]-q[0],p[1]-q[1],p[2]-q[2]],l=Math.hypot(...d);for(let c=0;c<3;c++)f[c]+=d[c]/l**4}});return norm(p.map((v,c)=>v+f[c]*.0006))});
const num=P.map((_,i)=>(i*37+13)%100+1);
const F=P.map((n,i)=>{const u=norm(cross(Math.abs(n[2])<.9?[0,0,1]:[0,1,0],n)),v=cross(n,u);let g=[[-2,-2],[2,-2],[2,2],[-2,2]];
 P.forEach((m,j)=>{if(j==i||dot(n,m)<.6)return;const a=dot(u,m),b=dot(v,m),c=1-dot(n,m),o=[];g.forEach((p,k)=>{const q=g[(k+1)%g.length],d=a*p[0]+b*p[1]-c,e=a*q[0]+b*q[1]-c;if(d<=0)o.push(p);if(d*e<0){const t=d/(d-e);o.push([p[0]+(q[0]-p[0])*t,p[1]+(q[1]-p[1])*t])}});g=o});
 const cx=g.reduce((s,p)=>s+p[0],0)/g.length,cy=g.reduce((s,p)=>s+p[1],0)/g.length;
 return{n,u,v,num:num[i],c:[cx,cy],in:Math.min(...g.map(p=>Math.hypot(p[0]-cx,p[1]-cy))),pts:g}});
const mul=(A,B)=>A.map((_,i)=>[0,1,2].map(j=>A[i][0]*B[0][j]+A[i][1]*B[1][j]+A[i][2]*B[2][j])),app=(R,p)=>R.map(r=>dot(r,p));
const rot=(ax,t)=>{const[x,y,z]=norm(ax),c=Math.cos(t),s=Math.sin(t),k=1-c;return[[c+x*x*k,x*y*k-z*s,x*z*k+y*s],[y*x*k+z*s,c+y*y*k,y*z*k-x*s],[z*x*k-y*s,z*y*k+x*s,c+z*z*k]]};
// The turn that brings the face `k` to the front, its number upright (y grows down).
const facing=k=>{const f=F.find(q=>q.num==k);const u=f.u,v=f.v;return[u,v.map(q=>-q),f.n].map((r,i)=>i==1?r.map(q=>-q):r)};
const SKIN={ivory:[[70,48,30],[250,238,210],[150,104,40],[246,206,116],'#17402f'],emerald:[[4,30,20],[52,170,116],[120,78,28],[255,222,140],'#ffe7a6'],ruby:[[40,6,8],[190,40,42],[120,78,28],[255,222,140],'#ffe7a6']};
const L=norm([-.5,-.72,.62]),H=norm([-.5,-.72,1.62]);
const mix=(a,b,t)=>a.map((v,i)=>v+(b[i]-v)*t);
function draw(x,y,r,R,o={}){const K=SKIN[o.skin||'emerald'];let s='',id='d'+(draw.k=(draw.k||0)+1);
 const at=(f,p)=>{const q=app(R,[0,1,2].map(c=>f.n[c]+f.u[c]*p[0]+f.v[c]*p[1]));return[x+q[0]*r,y+q[1]*r]};
 const fs=F.map(f=>({f,n:app(R,f.n)})).filter(q=>q.n[2]>.03).sort((a,b)=>a.n[2]-b.n[2]);
 for(const{f,n}of fs){const d=Math.max(0,dot(n,L)),sp=Math.pow(Math.max(0,dot(n,H)),26),rim=Math.pow(Math.max(0,1-n[2]),2.2);
  let c=mix(K[0],K[1],Math.min(1,.12+d*.95));c=mix(c,[255,253,244],sp*.7);c=mix(c,[120,214,168],rim*.4);
  const hot=o.hot&&f.num==o.num?o.hot:0;if(hot)c=mix(c,[255,214,110],hot);
  const pt=f.pts.map(p=>at(f,p).map(q=>q.toFixed(2)).join(' ')).join('L'),e=mix(K[2],K[3],Math.min(1,.15+d+sp));
  const inn=f.pts.map(p=>at(f,[f.c[0]+(p[0]-f.c[0])*.86,f.c[1]+(p[1]-f.c[1])*.86]).map(q=>q.toFixed(2)).join(' ')).join('L');
  s+=`<path d="M${pt}Z" fill="rgb(${e.map(Math.round)})" stroke="rgb(${e.map(Math.round)})" stroke-width=${r*.012} /><path d="M${inn}Z" fill="rgb(${c.map(Math.round)})"/>`;
  const lab=o.label?o.label(f.num):f.num;if(n[2]>.2&&lab){const w=at(f,f.c),a=app(R,f.u),b=app(R,f.v),z=f.in*r*(lab>99?.82:1.08);s+=`<text transform="matrix(${a[0].toFixed(3)} ${a[1].toFixed(3)} ${b[0].toFixed(3)} ${b[1].toFixed(3)} ${w[0].toFixed(2)} ${w[1].toFixed(2)})" y=${(z*.36).toFixed(2)} text-anchor=middle font-size=${z.toFixed(2)} font-weight=700 fill="${hot>.4?'#5a2c00':K[4]}" opacity=${Math.min(1,.45+n[2]*.6).toFixed(2)}>${lab}</text>`}}
 return `<radialGradient id=${id} cx=.36 cy=.28 r=.8><stop offset=0 stop-color="#fff" stop-opacity=.28 /><stop offset=.4 stop-color="#fff" stop-opacity=0 /><stop offset=.75 stop-color="#06140d" stop-opacity=.18 /><stop offset=1 stop-color="#06140d" stop-opacity=.62 /></radialGradient>`+s+`<circle cx=${x} cy=${y} r=${r*1.01} fill="url(#${id})"/>`}
module.exports={F,app,draw,facing,rot,mul};
