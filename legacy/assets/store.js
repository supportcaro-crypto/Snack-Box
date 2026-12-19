// Keep the preview accessible even if the Firebase CDN is unavailable.
setTimeout(()=>{
  if(!document.getElementById('app').hidden)return;
  document.getElementById('splash').classList.add('off');
  document.getElementById('auth').hidden=false;
},8000);
const roleParam=new URLSearchParams(location.search).get('demo');
const demo=['customer','admin','driver'].includes(roleParam)?roleParam:'customer';
if(demo){
  document.body.classList.add('preview');
  document.querySelector('#roles').hidden=false;
  document.querySelector('#roles a[href="?demo='+demo+'"]').setAttribute('aria-current','page');
  document.querySelector('[data-a=out]').setAttribute('aria-label','الخروج من التجربة');
}

const {initializeApp,deleteApp} = demo ? {} : await import("https://www.gstatic.com/firebasejs/10.12.2/firebase-app.js");
const {getAnalytics,isSupported} = demo ? {} : await import("https://www.gstatic.com/firebasejs/10.12.2/firebase-analytics.js");
const {getAuth,signInWithEmailAndPassword,createUserWithEmailAndPassword,onAuthStateChanged,signOut,updateEmail,updatePassword,reauthenticateWithCredential,EmailAuthProvider} = demo ? {} : await import("https://www.gstatic.com/firebasejs/10.12.2/firebase-auth.js");
const {getFirestore,runTransaction,collection,doc,getDoc,setDoc,addDoc,updateDoc,deleteDoc,onSnapshot,query,where,orderBy,limit,increment,writeBatch,serverTimestamp} = demo ? await import("../demo/store.js") : await import("https://www.gstatic.com/firebasejs/10.12.2/firebase-firestore.js");

/* ===== الإعدادات ===== */
const CUR="$"; // رمز العملة
const DEF_WORKER="https://caro-tg-stream.hafezalmahmoud095.workers.dev"; // افتراضي — القيمة الفعلية تُقرأ من Firestore: settings/proxy ← workerUrl
let WORKER=DEF_WORKER;
const cfg={apiKey:"AIzaSyCwoKRcXN14fvRrdqJMimHAYYVjGDhKoyk",authDomain:"snack-box-2027.firebaseapp.com",projectId:"snack-box-2027",storageBucket:"snack-box-2027.firebasestorage.app",messagingSenderId:"896584807198",appId:"1:896584807198:web:0ba13622b3c3b46eba0f0f",measurementId:"G-FP03Z0C270"};
const app=demo?null:initializeApp(cfg);
if(!demo)isSupported().then(s=>s&&getAnalytics(app)).catch(()=>{});
const auth=demo?{}:getAuth(app),db=demo?{}:getFirestore(app);
/* إشعارات تلغرام عبر Cloudflare Worker */
const tgOn=()=>!demo&&!!WORKER;
const tgCall=async(p,b)=>{const t=await auth.currentUser.getIdToken();const r=await fetch(WORKER+p,{method:'POST',headers:{'Authorization':'Bearer '+t,'Content-Type':'application/json'},body:JSON.stringify(b||{})});return r.json()};
const ntf=id=>{if(!id||!tgOn()||!auth.currentUser)return;tgCall('/tg/notify',{orderId:id}).catch(()=>{})};

/* ===== أدوات ===== */
const $=i=>document.getElementById(i);
const I=(n,c='')=>`<svg class="i ${c}"><use href="#i-${n}"/></svg>`;
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const money=n=>(+n||0).toFixed(2)+' '+CUR;
const em=u=>u+"@snackbox.app";
const vib=p=>{try{navigator.vibrate(p)}catch{}};
/* رفع الصور: ضغط محلي ثم رفع عبر الـ Worker → ImgBB (المفتاح محفوظ بالـ Worker) */
const IMG={busy:false};
const pimg=u=>{if(!$('pi'))return;$('pi').value=u||'';$('ipv').innerHTML=u?`<img src="${esc(u)}" alt="">`:I('box','big');$('ipx').hidden=!u;$('ipt').textContent=u?'تغيير الصورة':'اختر صورة (اختياري)'};
const shrink=(f,max=1000,q=.82)=>new Promise((ok,no)=>{const u=URL.createObjectURL(f),im=new Image();im.onload=()=>{const r=Math.min(1,max/Math.max(im.width,im.height)),c=document.createElement('canvas');c.width=Math.round(im.width*r);c.height=Math.round(im.height*r);const x=c.getContext('2d');x.fillStyle='#fff';x.fillRect(0,0,c.width,c.height);x.drawImage(im,0,0,c.width,c.height);URL.revokeObjectURL(u);ok(c.toDataURL('image/jpeg',q).split(',')[1])};im.onerror=()=>{URL.revokeObjectURL(u);no(new Error('تعذر قراءة الصورة'))};im.src=u});
const upOnce=async b=>{if(demo)throw Error("رفع الصور غير متاح في التجربة");const ac=new AbortController(),t=setTimeout(()=>ac.abort(),45000);try{
  /* text/plain عمداً: يتجنب preflight (الـ Worker ما بيرد على OPTIONS لهالمسار) */
  const r=await fetch(WORKER+'/imgbb-upload',{method:'POST',headers:{'Content-Type':'text/plain'},body:JSON.stringify({imageBase64:b}),signal:ac.signal});
  const d=await r.json().catch(()=>null);if(!d||!d.success)throw new Error((d&&d.error)||'فشل الرفع');return d.url}finally{clearTimeout(t)}};
/* يحاول حتى 3 مرات قبل إظهار الخطأ للمستخدم */
const upImg=async(f,mx)=>{const b=await shrink(f,mx);let err;for(let i=0;i<3;i++){try{return await upOnce(b)}catch(e){err=e;if(i<2)await new Promise(r=>setTimeout(r,800*(i+1)))}}throw err};
const toast=m=>{const t=$('toast');t.textContent=m;t.classList.add('on');clearTimeout(toast.t);toast.t=setTimeout(()=>t.classList.remove('on'),2600)};
const errMsg=e=>({'auth/invalid-credential':'اسم المستخدم أو كلمة المرور غير صحيحة','auth/email-already-in-use':'اسم المستخدم مستخدم مسبقًا','auth/weak-password':'كلمة المرور ضعيفة (6 أحرف على الأقل)','auth/too-many-requests':'محاولات كثيرة، حاول بعد قليل','auth/requires-recent-login':'أعد تسجيل الدخول ثم حاول مجددًا','auth/network-request-failed':'تحقق من الاتصال بالإنترنت','auth/operation-not-allowed':'فعّل Email/Password من Firebase Authentication','permission-denied':'لا توجد صلاحية — راجع قواعد Firestore'}[e.code]||e.code||e.message);
const beep=()=>{try{const a=new AudioContext(),o=a.createOscillator();o.connect(a.destination);o.frequency.value=880;o.start();o.stop(a.currentTime+.3)}catch{}};
const LS=(k,v)=>{if(demo&&k==='loc')return sessionStorage.getItem('demo-loc')||JSON.stringify({lat:33.52,lng:36.28,addr:'دمشق، شارع الحمراء'});try{return v==null?localStorage.getItem(k)||'':localStorage.setItem(k,v)}catch{return ''}};
/* الوضع الليلي: يتبع النظام افتراضيًا، وزر الهيدر يثبّت اختيارك */
const isDark=()=>{const t=document.documentElement.dataset.theme;return t?t=='dark':matchMedia('(prefers-color-scheme:dark)').matches};
const themeUI=()=>{const b=$('thb');if(b)b.innerHTML=I(isDark()?'sun':'moon')};
themeUI();matchMedia('(prefers-color-scheme:dark)').addEventListener?.('change',themeUI);
const ST={new:'جديد',preparing:'قيد التحضير',ready:'جاهز',delivering:'في الطريق',delivered:'تم التسليم',cancelled:'ملغي'};
const SI={new:'clock',preparing:'flame',ready:'box',delivering:'bike',delivered:'check'};
const FL=Object.keys(SI);
const FI={all:'list',pend:'wallet',...SI,cancelled:'x'};
const cnt=(k,L)=>k=='all'?L.length:k=='pend'?L.filter(o=>o.pay=='pending').length:L.filter(o=>o.status==k).length;
const E=(t='لا يوجد شيء هنا بعد')=>`<div class="emp">${I('box')}<p>${t}</p></div>`;
const ms=o=>o.createdAt?.toMillis?.()||Date.now();
const dt=o=>{const d=o.createdAt?.toDate?.();return d?d.toLocaleString('ar-u-nu-latn',{dateStyle:'short',timeStyle:'short'}):'الآن'};
const rows=s=>s.docs.map(d=>({id:d.id,...d.data()}));
const byDate=(a,b)=>ms(b)-ms(a);
const hue=s=>Math.abs([...String(s)].reduce((a,c)=>a*31+c.charCodeAt(0)|0,7))%360;
const art=p=>`<div class="ar" style="background:hsl(${hue(p.name)} 70% 88%);color:hsl(${hue(p.name)} 45% 32%)">${p.img?`<img src="${esc(p.img)}" alt="" loading="lazy" onerror="this.remove()">`:I('menu','big')}</div>`;

const av=(u,c='')=>`<span class="av ${c}">${I('user')}${u?`<img src="${esc(u)}" alt="" loading="lazy" onerror="this.remove()">`:''}</span>`;
const cph=o=>{const c=S.cust[o.userId];return c?c.photo||'':o.userPhoto||''};
let AB=false;
/* ===== الدوام والدفع ===== */
const DAYS=['الأحد','الاثنين','الثلاثاء','الأربعاء','الخميس','الجمعة','السبت'];
const PY={unpaid:'غير مدفوع',pending:'بانتظار التحقق',paid:'مدفوع'};
const SHI='https://i.postimg.cc/2yX34R42/IMG-20261009-143544-915.jpg';
const shi=(c='')=>`<img class="shi ${c}" src="${SHI}" alt="">`;
const SHAM="c9256317135796bb525d55cebcc98d48"; // رقم شام كاش
const defH=()=>({pause:false,days:DAYS.map(()=>({open:true,from:'09:00',to:'23:00'}))});
const normH=d=>({pause:!!d.pause,days:DAYS.map((_,i)=>({...defH().days[i],...(d.days?.[i]||{})}))});
const tm=x=>{const [h,m]=String(x||'0:0').split(':');return h*60+ +m};
const lt=d=>new Date(d.getTime()-d.getTimezoneOffset()*6e4).toISOString().slice(0,16);
const sw=(id,on,ch='')=>`<label class="sw"><input type="checkbox" id="${id}" ${ch?`data-ch="${ch}"`:''} ${on?'checked':''}><i></i></label>`;
function okAt(d){ // هل الوقت داخل الدوام (يدعم الدوام الذي يتجاوز منتصف الليل)
  const H=S.hours.days,t=d.getHours()*60+d.getMinutes(),a=H[d.getDay()],p=H[(d.getDay()+6)%7];
  const hit=(c,over)=>{if(!c.open)return false;const f=tm(c.from),e=tm(c.to);return f<e?(!over&&t>=f&&t<e):(over?t<e:t>=f)};
  return hit(a,false)||hit(p,true);
}
const nextOk=t=>{t=Math.ceil(t/9e5)*9e5;for(let i=0;i<700;i++){const d=new Date(t+i*9e5);if(okAt(d))return d}return null};
function hrsLine(){
  const n=new Date();
  if(S.hours.pause)return{o:0,t:'الطلبات متوقفة مؤقتًا'};
  if(okAt(n))return{o:1,t:'مفتوح الآن'};
  const x=nextOk(n.getTime());
  return{o:0,t:'مغلق الآن'+(x?` — يفتح ${x.toLocaleString('ar-u-nu-latn',{weekday:'long',hour:'numeric',minute:'2-digit',hour12:true})}`:'')};
}
const hb=()=>{const h=hrsLine();return `<div class="hb ${h.o?'ok':''}">${I('clock','sm')}<span>${h.t}</span></div>`};
function timeBox(){
  S.wm=hrsLine().o?'asap':'later';
  const n=nextOk(Date.now()+18e5)||new Date(Date.now()+36e5);
  return `<b>موعد الاستلام</b><div class="chips"><button class="chip wm ${S.wm=='asap'?'on':''}" data-a="wm" data-id="asap">أقرب وقت</button><button class="chip wm ${S.wm=='later'?'on':''}" data-a="wm" data-id="later">موعد محدد</button></div>
  <div id="cwb" ${S.wm=='asap'?'hidden':''}><button class="pk" id="cwb2" data-a="pdt"><span>${fdt(n)}</span>${I('calendar','sm')}</button><input type="hidden" id="cw" value="${lt(n)}"></div>`;
}
/* ===== الموقع والخريطة ===== */
let MM='',MP=null,MA=null,MV=false,MQ=0,MT=0,MC=null,MR=[],MO=false,MB=false;
const locHtml=()=>S.loc?`<div class="ln">${I('pin')}<span>${esc(S.loc.addr)}${S.loc.src=='gps'&&S.loc.acc?`<br><small>دقة الموقع ±${S.loc.acc} م</small>`:''}</span></div>`:`<div class="ln mu">${I('pin')}<span>لم يتم تحديد موقع التوصيل بعد</span></div>`;
const restHtml=()=>S.rest?`<div class="ln">${I('pin')}<span>${esc(S.rest.addr)}</span></div>`:`<div class="ln mu">${I('pin')}<span>لم يتم تحديد موقع المطعم بعد</span></div>`;
const distKm=(a,b,c,d)=>{const r=x=>x*Math.PI/180,h=Math.sin(r(c-a)/2)**2+Math.cos(r(a))*Math.cos(r(c))*Math.sin(r(d-b)/2)**2;return 12742*Math.asin(Math.sqrt(h))};
const ND=o=>!o.driverId&&o.type!='pickup'&&ACT.includes(o.status);
const feeOf=()=>Math.round((S.km||0)*S.rate*100)/100;
const cartUp=()=>{if(S.tab=='cart')upd.cart()};
/* المسافة الفعلية على الطرق عبر OSRM (مجاني بلا مفتاح) */
const road=async(a,b,c,d)=>{try{const j=await web(`https://router.project-osrm.org/route/v1/driving/${b},${a};${d},${c}?overview=false`,10000);const r=j.routes&&j.routes[0];return r?{km:r.distance/1000}:null}catch{return null}};
let KQ=0;
async function calcFee(){
  if(S.dm!='delivery'||!S.rest||!S.loc){S.km=null;S.kst='';S.kk='';return cartUp()}
  const key=[S.rest.lat,S.rest.lng,S.loc.lat,S.loc.lng].join();
  if(S.kk==key&&S.km!=null)return cartUp();
  const q=++KQ;S.km=null;S.kst='load';cartUp();
  let r=demo?null:await road(S.rest.lat,S.rest.lng,S.loc.lat,S.loc.lng),est=false;
  if(q!=KQ)return;
  if(!r){r={km:distKm(S.rest.lat,S.rest.lng,S.loc.lat,S.loc.lng)*1.35};est=true} // احتياط إن تعذر الاتصال بخدمة الطرق
  S.km=r.km;S.kest=est;S.kk=key;S.kst='';cartUp();
}
function setLoc(l){S.loc=l;demo?sessionStorage.setItem('demo-loc',JSON.stringify(l)):LS('loc',JSON.stringify(l));const b=$('locbox');if(b)b.innerHTML=locHtml();calcFee()}
const geoErr=e=>e&&e.code==1?'لم تُمنح صلاحية الموقع، فعّلها من إعدادات التطبيق':e&&e.code==2?'تعذر الحصول على الموقع، تأكد من تشغيل GPS':e&&e.code==3?'انتهت المهلة، جرّب في مكان مكشوف':(e&&e.message)||'تعذر تحديد الموقع';
function locate(tick){ // أعلى دقة: نراقب القراءات ونأخذ الأدق (حتى 15 ثانية أو دقة ≤ 15 م)
  return new Promise((res,rej)=>{
    if(!navigator.geolocation)return rej({message:'الجهاز لا يدعم تحديد الموقع'});
    let best=null,done=false,id,t;
    const fin=()=>{if(done)return;done=true;navigator.geolocation.clearWatch(id);clearTimeout(t);best?res(best):rej({code:3})};
    id=navigator.geolocation.watchPosition(p=>{if(!best||p.coords.accuracy<best.coords.accuracy)best=p;tick&&tick(best);if(best.coords.accuracy<=15)fin()},
      e=>{if(!best){done=true;navigator.geolocation.clearWatch(id);clearTimeout(t);rej(e)}},{enableHighAccuracy:true,maximumAge:0,timeout:20000});
    t=setTimeout(fin,15000);
  });
}
const web=(u,ms=8000)=>{const ac=new AbortController();setTimeout(()=>ac.abort(),ms);return fetch(u,{signal:ac.signal}).then(r=>r.json())};
const rev=async(lat,lng)=>{try{return (await web(`https://nominatim.openstreetmap.org/reverse?format=jsonv2&zoom=18&accept-language=ar&lat=${lat}&lon=${lng}`)).display_name||''}catch{return ''}};
const coord=(a,b)=>`إحداثيات: ${(+a).toFixed(5)}, ${(+b).toFixed(5)}`;
function loadLeaflet(){
  if(window.L)return Promise.resolve();
  return new Promise((ok,no)=>{
    const l=document.createElement('link');l.rel='stylesheet';l.href='https://cdnjs.cloudflare.com/ajax/libs/leaflet/1.9.4/leaflet.css';document.head.appendChild(l);
    const c=document.createElement('script');c.src='https://cdnjs.cloudflare.com/ajax/libs/leaflet/1.9.4/leaflet.js';c.onload=ok;c.onerror=()=>no({message:'تعذر تحميل الخريطة، تحقق من الإنترنت'});document.head.appendChild(c);
  });
}
function mapAddr(){
  if(MV||!MP)return;clearTimeout(MT);
  const c=MP.getCenter(),q=++MQ;
  $('maddr').innerHTML=I('pin')+'<span>جارٍ تحديد العنوان…</span>';
  MT=setTimeout(async()=>{const a=await rev(c.lat,c.lng);if(q!=MQ)return;MA={lat:c.lat,lng:c.lng,addr:a||coord(c.lat,c.lng)};$('maddr').innerHTML=I('pin')+`<span>${esc(MA.addr)}</span>`},500);
}
async function meMap(silent){
  try{
    const p=await locate(),ll=[p.coords.latitude,p.coords.longitude];
    if(MC)MP.removeLayer(MC);
    MC=L.layerGroup([L.circle(ll,{radius:p.coords.accuracy,color:'#4dabf7',weight:1,fillOpacity:.15}),L.circleMarker(ll,{radius:7,color:'#fff',weight:2,fillColor:'#228be6',fillOpacity:1})]).addTo(MP);
    MP.setView(ll,18);
  }catch(e){if(!silent)toast(geoErr(e))}
}
async function mapOpen(view,o,mode){
  MM=mode||'';MV=!!view;$('mp').classList.toggle('view',MV);$('mp').hidden=false;$('mres').hidden=true;
  if(!MO){MO=true;history.pushState(0,'')}
  try{await loadLeaflet()}catch(e){act.mpx();return toast(e.message)}
  const pt=MM=='rest'?S.rest:S.loc,c=view?[o.lat,o.lng]:pt?[pt.lat,pt.lng]:[33.5138,36.2765],z=view||pt?17:12;
  if(!MP){
    MP=L.map('mmap',{zoomControl:false}).setView(c,z);
    L.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png',{maxZoom:19,attribution:'© OpenStreetMap'}).addTo(MP);
    MP.on('movestart',()=>$('mpin').classList.add('up'));
    MP.on('moveend',()=>{$('mpin').classList.remove('up');mapAddr()});
    MP.on('click',e=>MP.panTo(e.latlng));
  }else MP.setView(c,z);
  setTimeout(()=>MP.invalidateSize(),60);
  if(view){
    $('maddr').innerHTML=I('pin')+`<span>${esc(o.address||'')}${o.addrNote?`<br><small>${esc(o.addrNote)}</small>`:''}</span>`;
    $('mgeo').href=`geo:${o.lat},${o.lng}?q=${o.lat},${o.lng}`;
  }else{mapAddr();if(!(MM=='rest'?S.rest:S.loc))meMap(true)}
}
const f12=v=>{const [h,m]=String(v).split(':').map(Number);return `${h%12||12}:${String(m).padStart(2,'0')} ${h>=12?'م':'ص'}`};
const fdt=d=>d.toLocaleString('ar-u-nu-latn',{weekday:'long',day:'numeric',month:'numeric',hour:'numeric',minute:'2-digit',hour12:true});
const tp=(id,v)=>`<button class="pk" id="${id}b" data-a="ptime" data-id="${id}"><span>${f12(v)}</span>${I('clock','sm')}</button><input type="hidden" id="${id}" value="${v}">`;
const setT=(id,v)=>{$(id).value=v;$(id+'b').firstElementChild.textContent=f12(v)};
let PKF=null,T=null;
function osheet(t,o,cur,fn){ // قائمة خيارات سفلية بدل select
  PKF=i=>fn(o[i][0]);
  $('sh').hidden=false;
  $('shc').innerHTML=`<b style="font-size:18px">${t}</b><div class="ol">${o.map(([v,l],i)=>`<button class="op ${v==cur?'on':''}" data-a="opick" data-id="${i}"><span>${esc(l)}</span>${v==cur?I('check'):''}</button>`).join('')}</div>`;
}
function tsheet(){ // دولاب وقت 12 ساعة (ساعة : دقيقة : ص/م)
  const p2=x=>String(x).padStart(2,'0');
  const days=T.days?`<div class="chips">${T.days.map((d,i)=>`<button class="chip ${i==T.di?'on':''}" data-a="tday" data-id="${i}">${i==0?'اليوم':i==1?'غدًا':d.toLocaleDateString('ar-u-nu-latn',{weekday:'short',day:'numeric',month:'numeric'})}</button>`).join('')}</div>`:'';
  const col=(k,n,f)=>`<div class="wc" data-w="${k}">${[...Array(n).keys()].map(i=>`<div class="wi" data-i="${i}">${f(i)}</div>`).join('')}</div>`;
  $('sh').hidden=false;
  $('shc').innerHTML=`<b style="font-size:18px">${T.title}</b>${days}<div class="wh"><div class="wl"></div>${col('h',12,i=>i+1)}<span class="wsep">:</span>${col('m',60,p2)}${col('p',2,i=>i?'م':'ص')}</div>
  <button class="full" data-a="tok">${I('check')}تم</button>`;
  const idx={h:T.h12-1,m:T.m,p:T.pm?1:0};
  document.querySelectorAll('.wc').forEach(c=>{
    const k=c.dataset.w,mark=i=>[...c.children].forEach((x,j)=>x.classList.toggle('on',j==i));
    c.scrollTop=idx[k]*44;mark(idx[k]);c._i=idx[k];
    c.onscroll=()=>{const i=Math.max(0,Math.min(c.children.length-1,Math.round(c.scrollTop/44)));if(i!=c._i){c._i=i;mark(i);if(k=='h')T.h12=i+1;else if(k=='m')T.m=i;else T.pm=!!i;vib(5)}};
    c.onclick=e=>{const w=e.target.closest('.wi');if(w)c.scrollTo({top:w.dataset.i*44,behavior:'smooth'})};
  });
}
function sheet(step){
  $('sh').hidden=false;
  $('shc').innerHTML=step==1?`${shi('big2')}<b style="font-size:18px;display:block;text-align:center">الدفع عبر شام كاش</b><p class="mu" style="margin:6px 0">المبلغ المطلوب: <b style="color:var(--tx)">${money(S.pay.total)}</b></p>
  <small>حوّل المبلغ إلى هذا الرقم:</small><div class="code"><span>${SHAM}</span><button data-a="copy">${I('copy','sm')}نسخ</button></div>
  <div class="wn">${I('alert')}<span>لا ترسل الحوالة باسم مجهول الهوية (Anonymous)، حتى نتمكن من مطابقة دفعتك وتأكيد طلبك.</span></div>
  <button class="full" data-a="paydone">${I('check')}لقد دفعت</button><button class="full gh" data-a="shx">لاحقًا</button>`
  :`<b style="font-size:18px">تأكيد الدفع</b><p class="mu" style="margin:6px 0">أدخل رقم العملية الظاهر في تطبيق شام كاش.</p>
  ${fld('pr','receipt','رقم العملية','inputmode="numeric"')}
  <div class="row" style="margin:12px 0"><span>الاسم في سناك بوكس نفسه في شام كاش</span>${sw('psw',true,'psw')}</div>
  <div id="pnb" hidden>${fld('pnm','user','اسمك كما هو في شام كاش')}</div>
  <button class="full" data-a="paysend">${I('check')}إرسال للتحقق</button><button class="full gh" data-a="shx">إلغاء</button>`;
}

const S={tab:'',chats:[],sc:null,cmsg:[],cid:'',mc:-1,cust:{},pq:null,products:[],orders:[],drivers:[],my:[],o1:[],o2:[],cart:{},cat:'الكل',q:'',f:'new',edit:'',cd:'',wm:'asap',pay:null,hours:defH(),rest:null,rate:0,dm:'delivery',km:null,kk:'',kst:'',kest:false,loc:(()=>{try{return JSON.parse(LS('loc'))}catch{return null}})()};
let me=null,reg=false,busy=false,U=[],first=true,ready=false,CU=()=>{},CK='',SB=false,MKR='';
const tabs={
  customer:[['menu','menu','القائمة'],['cart','cart','السلة'],['my','receipt','طلباتي'],['acc','user','حسابي']],
  admin:[['ord','list','الطلبات'],['prod','box','المنتجات'],['drv','bike','السائقون'],['hrs','clock','الإعدادات'],['acc','user','حسابي']],
  driver:[['av','pin','متاحة'],['mine','bike','طلباتي'],['stat','trend','أرباحي'],['acc','user','حسابي']]
};

/* ===== أدوات السائقين والتوزيع ===== */
const ACT=['new','preparing','ready','delivering'],INC=['new','preparing','ready'],ONL=d=>d.online!==false,dtm=o=>o.deliveredAt?.toMillis?.()||ms(o);
const sU=async(r,b,x)=>{try{await updateDoc(r,{...b,...x})}catch(e){if(e.code!='permission-denied')throw e;await updateDoc(r,b)}}; // يحاول الحقول الإضافية ثم يرجع للأساسي لو منعتها القواعد
/* التوزيع التلقائي: يعمل عند فتح تطبيق المدير، يوزّع كل طلب بلا سائق على الأقل السائقين المتاحين حملًا */
const AD={run:false,skip:new Set(),fail:new Set()}; // skip: طلبات اختار المدير "بدون سائق" لها يدويًا، fail: طلبات فشل إسنادها
function pdist(){
  const ds=S.drivers.filter(ONL),load=Object.fromEntries(ds.map(d=>[d.id,S.orders.filter(o=>o.driverId==d.id&&ACT.includes(o.status)).length])),plan=[];
  if(ds.length==1)S.orders.filter(o=>ND(o)&&!AD.skip.has(o.id)&&!AD.fail.has(o.id)).sort((a,b)=>ms(a)-ms(b)).forEach(o=>{
    const c=ds.length>1?ds.filter(d=>d.id!=o.relBy):ds, // لا يعود الطلب للسائق الذي ألغى استلامه إن وُجد غيره
      d=c.reduce((m,x)=>load[x.id]<load[m.id]?x:m);load[d.id]++;plan.push([o.id,d]);
  });
  return plan;
}
async function autoDist(){
  if(AD.run||!me||me.role!='admin')return;
  const plan=pdist();if(!plan.length)return;
  AD.run=true;let n=0;
  try{
    await Promise.all(plan.map(([id,d])=>sU(doc(db,'orders',id),{driverId:d.id,driverName:d.name||'',accepted:false},{relBy:''}).then(()=>{n++;ntf(id)}).catch(()=>AD.fail.add(id))));
    if(n){vib(40);toast(`تم توزيع ${n} طلب تلقائيًا`)}
  }finally{AD.run=false;if(pdist().length)autoDist()}
}
/* احتياط بلا مدير: كل سائق متاح يستلم تلقائيًا الطلبات الجاهزة بلا سائق، والأقل حملًا يسبق غيره بثوانٍ، والمعاملة تضمن أن سائقًا واحدًا فقط يفوز */
const DT={};
function autoTake(){
  return; // التوزيع الآن بيد المدير، السائق يستلم فقط ما أُسند إليه
  const load=S.o2.filter(o=>ACT.includes(o.status)).length;
  S.o1.filter(o=>!o.driverId&&o.type!='pickup'&&!DT[o.id]).forEach(o=>{
    DT[o.id]=setTimeout(async()=>{
      delete DT[o.id];
      const c=S.o1.find(x=>x.id==o.id);if(!me||me.online===false||!c||c.driverId)return;
      try{
        await runTransaction(db,async tx=>{const r=doc(db,'orders',o.id),x=await tx.get(r);if(!x.exists()||x.data().driverId||x.data().status!='ready')throw 0;tx.update(r,{driverId:me.uid,driverName:me.name||me.username})});
        ntf(o.id);
      }catch{}
    },1500+load*4000+Math.random()*1500+(o.relBy==me.uid?6e4:0));
  });
}
const distCard=()=>{const u=S.orders.filter(ND).length,a=S.drivers.filter(ONL).length;return `<div class="card"><div class="row"><span><b>${a==1?'سائق واحد متاح — يُسند له تلقائيًا':'التوزيع بيد المدير'}</b><br><small>${u?u+' طلب بانتظار تحديد سائق':'كل الطلبات موزّعة'} · ${a} سائق متاح</small></span><span class="b ${a?'p-paid':'p-off'}">${a==1?'تلقائي':a?'يدوي':'لا سائق'}</span></div></div>`};
const drvCard=()=>{const on=me.online!==false,t0=new Date().setHours(0,0,0,0),dn=S.o2.filter(o=>o.status=='delivered'&&dtm(o)>=t0).length;return `<div class="dst ${on?'on':''}"><div class="row"><span><b>${on?'متاح للتوصيل':'غير متاح'}</b><br><small>سُلّمت اليوم: ${dn}</small></span>${sw('onl2',on,'onl')}</div></div>
<div class="two"><button data-a="gt" data-id="mine">${I('bike','sm')}طلباتي</button><button class="gh" data-a="gt" data-id="stat">${I('trend','sm')}أرباحي</button></div>
<div class="card"><b>بيانات المركبة</b>${fld('vh','bike','نوع المركبة / رقم اللوحة',`value="${esc(me.vehicle||'')}"`)}<button class="full" data-a="vsave">${I('check')}حفظ</button></div>`};

/* ===== بطاقة الطلب ===== */
function card(o,r){
  const items=(o.items||[]).map(i=>`${esc(i.name)} × ${i.qty}`).join('، ');
  const fl=o.type=='pickup'?FL.filter(s=>s!='delivering'):FL;
  let a='';
  if(r=='admin'){
    const ni=fl.indexOf(o.status),nx=ni>=0&&ni<fl.length-1?fl[ni+1]:null;
    const nb=(nx?`<button class="nxt" data-a="nxt" data-id="${o.id}" data-v="${nx}"><span>${ST[nx]}</span><span class="nar">←</span></button>`:'')
     +(o.status!='delivered'&&o.status!='cancelled'?`<button class="cx" data-a="cxl" data-id="${o.id}">${I('x','sm')}إلغاء</button>`:'');
    a=(nb?`<div class="nrow">${nb}</div>`:'')
     +(o.type=='pickup'?'':`<button class="pk" data-a="pick" data-k="dr" data-id="${o.id}" data-v="${o.driverId||''}"><span>${esc(o.driverName||'بدون سائق')}</span>${I('down','sm')}</button>`);
  }
  if(r!='customer')a+=`<a class="bt gh" href="tel:${esc(o.phone)}">${I('phone','sm')}اتصال</a>${o.type=='pickup'?'':o.lat?`<button class="gh" data-a="mview" data-id="${o.id}">${I('pin','sm')}الموقع</button>`:`<a class="bt gh" href="geo:0,0?q=${encodeURIComponent(o.address||'')}">${I('pin','sm')}الموقع</a>`}`;
  if(r=='driver'){
    const nb=(t,ic,k)=>`<div class="nrow"><button class="nxt" data-a="${k}" data-id="${o.id}"><span>${t}</span>${I(ic)}</button></div>`;
    const act0=ACT.includes(o.status);
    if(act0&&!o.accepted)a=nb('استلام الطلب','check','take')+a;
    else if(act0&&o.accepted&&(o.status=='ready'||o.status=='delivering'))a=nb('تم التسليم','check','done')+a+`<button class="gh" data-a="rel" data-id="${o.id}">${I('x','sm')}إلغاء الاستلام</button>`;
    else if(act0&&o.accepted)a=`<div class="ln">${I('clock')}<span>بانتظار جاهزية الطلب من المطعم</span></div>`+a;
    if(o.lat&&o.status!='delivered'&&o.status!='cancelled')a+=`<a class="bt gh" target="_blank" rel="noopener" href="https://www.google.com/maps/dir/?api=1&destination=${o.lat},${o.lng}">${I('target','sm')}توجيه</a>`;
  }
  if(r=='customer'&&o.status=='new')a=`<button class="bad" data-a="cancel" data-id="${o.id}">${I('x','sm')}إلغاء الطلب</button>`;
  const py=o.pay||'unpaid',live=o.status!='cancelled';
  if(r=='customer'&&py=='unpaid'&&live)a=`<button data-a="payopen" data-id="${o.id}">${shi()}ادفع عبر شام كاش</button>`+a;
  if(r=='admin'&&live&&py=='unpaid')a+=`<button class="gh" data-a="pconf" data-id="${o.id}">${I('wallet','sm')}تحديد كمدفوع</button>`;
  const pbox=r=='admin'&&py=='pending'&&live?`<div class="pbx"><div class="ph">${I('wallet')}<b>دفعة بانتظار التحقق</b><span class="b p-pending">${money(o.total)}</span></div>
    <div class="pr"><small>رقم العملية</small><b dir="ltr">${esc(o.payRef)}</b></div>
    <div class="pr"><small>الاسم في شام كاش</small><b>${esc(o.payName)}</b></div>
    <button class="full ok" data-a="pconf" data-id="${o.id}">${I('check')}تأكيد الدفع</button>
    <button class="full gh" data-a="prej" data-id="${o.id}">${I('x','sm')}لم تصل الدفعة</button></div>`:'';
  const wt=o.when?new Date(o.when).toLocaleString('ar-u-nu-latn',{weekday:'long',day:'numeric',month:'numeric',hour:'numeric',minute:'2-digit',hour12:true}):'أقرب وقت';
  const ex=`<div class="ln">${I('calendar')}<span>الاستلام: ${wt}</span></div>`
   +(o.type=='pickup'?`<div class="ln">${I('box')}<span>استلام من المطعم</span></div>`:o.km!=null?`<div class="ln">${I('bike')}<span>المسافة: ${(+o.km).toFixed(1)} كم${o.kmEst?' (تقريبية)':''} · ${r=='driver'?'أجرتك':'رسوم التوصيل'}: <b>${money(o.fee)}</b></span></div>`:'')
   +(py=='paid'&&r=='admin'&&o.payRef?`<div class="ln">${I('wallet')}<span>العملية: <b dir="ltr">${esc(o.payRef)}</b> · ${esc(o.payName)}</span></div>`:'')
   +(py=='pending'&&r=='customer'?`<div class="ln">${I('wallet')}<span>أُرسلت عمليتك، بانتظار تحقق الإدارة</span></div>`:'')
   +(o.payMsg&&py=='unpaid'&&r=='customer'?`<div class="ln">${I('alert')}<span>${esc(o.payMsg)}</span></div>`:'')
   +(py!='paid'&&r=='driver'&&live?`<div class="ln">${I('wallet')}<span>يُحصَّل المبلغ عند التسليم: ${money(o.total)}</span></div>`:'');
  const k=fl.indexOf(o.status);
  const stp=r=='customer'&&k>=0?`<div class="stp">${fl.map((s,i)=>`<div class="sp ${i<k||k==fl.length-1?'d':i==k?'c':''}"><i>${I(SI[s])}</i>${ST[s]}</div>`).join('')}</div>`:'';
  return `<div class="card o s-${o.status}"><div class="row"><span class="oh">${r=='admin'?av(cph(o)):''}<div><b>طلب #${o.id.slice(0,5)}</b>${r=='admin'?`<br><small>${esc(o.userName)}</small>`:''}</div></span><span class="bs"><span class="b p-${py}">${PY[py]}</span><span class="b">${ST[o.status]||o.status}</span></span></div>
  <small>${dt(o)}</small>${stp}${ex}
  ${r!='customer'?`<div class="ln">${I('user')}<span>${esc(o.userName)} — ${esc(o.phone)}</span></div><div class="ln">${I('pin')}<span>${esc(o.address)}${o.addrNote?`<br><small>${esc(o.addrNote)}</small>`:''}</span></div>`:''}
  <div class="ln">${I('receipt')}<span>${items}</span></div>${o.note?`<div class="ln">${I('note')}<span>${esc(o.note)}</span></div>`:''}
  <div class="row"><b>${money(o.total)}</b>${o.driverName&&r!='driver'?`<small>${I('bike','sm')} ${esc(o.driverName)}</small>`:''}</div>
  ${pbox}${a?`<div class="acts">${a}</div>`:''}</div>`;
}

/* ===== هياكل الصفحات (ثابتة) ===== */
const imgBox=()=>`<div class="imgb"><div class="imgp" id="ipv">${I('box','big')}</div><div class="imga"><button type="button" class="gh" data-a="ppick">${I('plus','sm')}<span id="ipt">اختر صورة (اختياري)</span></button><button type="button" class="gh" id="ipx" data-a="prm" hidden>${I('trash','sm')}حذف الصورة</button></div><input type="file" id="pf" accept="image/*" hidden><input type="hidden" id="pi"></div>`;
const fld=(i,ic,ph,x='')=>`<label class="fi">${I(ic)}<input id="${i}" placeholder="${ph}" ${x}></label>`;
const shell={
  menu:()=>`${fld('sq','search','ابحث عن وجبة...')}<div id="menu-g"></div>`,
  cart:()=>`<div id="cl"></div><div class="card"><b>طريقة الاستلام</b>
    <div class="chips"><button class="chip dmb ${S.dm=='delivery'?'on':''}" data-a="dm" data-id="delivery">${I('bike','sm')} توصيل</button><button class="chip dmb ${S.dm=='pickup'?'on':''}" data-a="dm" data-id="pickup">${I('box','sm')} استلام من المطعم</button></div>
    <div id="pkn" ${S.dm=='pickup'?'':'hidden'}><div class="ln">${I('pin')}<span>الاستلام من: ${S.rest?esc(S.rest.addr):'موقع المطعم'}</span></div></div>
    <div id="dlv" ${S.dm=='pickup'?'hidden':''}>
    <div id="locbox">${locHtml()}</div>
    <div class="two"><button data-a="gps">${I('target','sm')}موقعي الحالي</button><button class="gh" data-a="mapo">${I('pin','sm')}تحديد على الخريطة</button></div>
    ${fld('cd','note','تفاصيل العنوان: المبنى، الطابق، علامة مميزة')}</div>${fld('cp','phone','رقم الهاتف',`type="tel" value="${esc(me.phone||'')}"`)}${fld('cn','note','ملاحظات (اختياري)')}
    ${timeBox()}
    <button class="full" data-a="place">${I('check')}إرسال الطلب</button></div>`,
  my:()=>'<div id="my-l"></div>',
  ord:()=>'<div id="ord-l"></div>',
  prod:()=>`<div class="card"><b id="pt">إضافة منتج</b>
    ${fld('pn','menu','اسم المنتج')}${fld('pp','trend','السعر','type="number" step="any" inputmode="decimal"')}${fld('pc','list','التصنيف (مثال: برغر)')}${imgBox()}${fld('pd','note','وصف قصير')}
    <div class="row"><button class="full" data-a="psave">${I('check')}حفظ المنتج</button><button class="gh" style="margin-top:8px;padding:14px" data-a="pclr">${I('x')}</button></div></div><div id="plist"></div>`,
  drv:()=>`<div class="card"><b>إضافة سائق توصيل</b>
    ${fld('dn','user','الاسم')}${fld('du','user','اسم المستخدم (إنجليزي)','autocapitalize="none"')}${fld('dp','lock','كلمة المرور (6 أحرف+)')}${fld('dph','phone','الهاتف','type="tel"')}
    <button class="full" data-a="dadd">${I('plus')}إنشاء الحساب</button></div><div id="dl"></div>`,
  hrs:()=>`<div class="card"><b>إعدادات التوصيل</b>
    <div id="rbox">${restHtml()}</div><div class="two"><button data-a="restmap">${I('pin','sm')}تحديد موقع المطعم</button></div>
    ${fld('rt','wallet','أجرة السائق لكل كيلومتر ('+CUR+')',`type="number" step="any" inputmode="decimal" value="${S.rate||''}"`)}
    <small>تُحسب المسافة من المطعم إلى موقع الزبون</small>
    <button class="full" data-a="dsave">${I('check')}حفظ أجرة الكيلومتر</button></div>
  <div class="card"><div class="row"><b>إيقاف استقبال الطلبات مؤقتًا</b>${sw('hp',S.hours.pause)}</div></div>`
    +DAYS.map((n,i)=>{const c=S.hours.days[i];return `<div class="card"><div class="row" style="margin-bottom:8px"><b>${n}</b>${sw('ho'+i,c.open)}</div>
    <div class="tm"><div><small>من</small>${tp('hf'+i,c.from)}</div><div><small>إلى</small>${tp('ht'+i,c.to)}</div></div>
    <div class="acts"><button class="gh" data-a="hcp" data-id="${i}">${I('copy','sm')}تعميم على كل الأيام</button></div></div>`}).join('')
    +`<button class="full" data-a="hsave">${I('check')}حفظ أوقات الدوام</button>`,
  sinb:()=>'<div id="sinb-l"></div>',
  chat:()=>{const adm=me.role=='admin',c=adm?S.chats.find(x=>x.id==S.cid):null;return `<div class="row" style="margin-bottom:6px"><button class="gh" data-a="cback">→ رجوع</button>${adm&&c?`<small>${c.role=='driver'?'سائق':'زبون'}${c.phone?' · '+esc(c.phone):''}</small>`:'<small>الرد يصلك هنا داخل التطبيق</small>'}</div><div class="cm" id="cm"></div>
    <div class="cb"><div id="cin" class="cin" contenteditable="plaintext-only" role="textbox" aria-label="اكتب رسالتك" data-ph="اكتب رسالتك..." enterkeyhint="send" autocapitalize="none" spellcheck="false"></div><button data-a="csend" aria-label="إرسال">${I('send')}</button></div>`},
  av:()=>'<div id="av-l"></div>',
  mine:()=>'<div id="mine-l"></div>',
  stat:()=>'<div id="stat-l"></div>',
  acc:()=>`<div class="card c"><div id="ac-av"></div>
    <div class="acts" style="justify-content:center"><button class="gh" data-a="apick">${I('plus','sm')}<span id="act">اختيار صورة</span></button><button class="gh" id="arm" data-a="arm" hidden>${I('trash','sm')}حذف الصورة</button></div>
    <input type="file" id="af" accept="image/*" hidden></div>
  ${me.role=='driver'?drvCard():''}<div class="card"><button class="pk" style="margin:0" data-a="gt" data-id="accd"><span>${I('user','sm')} بيانات الحساب</span><span style="font-size:18px">←</span></button><button class="pk" style="margin:8px 0 0" data-a="gt" data-id="${me.role=='admin'?'sinb':'chat'}"><span>${I('chat','sm')} ${me.role=='admin'?'رسائل الدعم':'التواصل مع الدعم'}<i class="bd sn" id="sup-n" hidden></i></span><span style="font-size:18px">←</span></button></div>
  <div class="card"><b>تابعنا على</b>
    <a class="fol fb" href="https://www.facebook.com/share/19TwGvNw2i/" target="_blank" rel="noopener noreferrer"><svg class="i br"><use href="#i-fb"/></svg><span><b>فيسبوك</b><small>صفحتنا الرسمية</small></span></a>
    <a class="fol wa" href="https://wa.me/963981302050" target="_blank" rel="noopener noreferrer"><svg class="i br"><use href="#i-wa"/></svg><span><b>واتساب</b><small dir="ltr" style="text-align:right">0981302050</small></span></a>
    <a class="fol call" href="tel:0981302050"><svg class="i"><use href="#i-phone"/></svg><span><b>اتصال</b><small dir="ltr" style="text-align:right">0981302050</small></span></a>
  </div>`,
  accd:()=>demo?`<div class="card"><b>${esc(me.name)}</b><p>هذا حساب تجريبي ولا يحتاج إلى كلمة مرور.</p><button class="full" data-a="gt" data-id="acc">رجوع</button></div>`:`<div class="card"><b>بيانات الحساب</b>
    ${fld('acp','lock','كلمة السر الحالية','type="password" autocomplete="current-password"')}
    <small>أدخل كلمة السر الحالية لحفظ أي تغيير</small>
    <hr>
    ${fld('an','user','الاسم الكامل',`value="${esc(me.name||'')}"`)}${fld('au','user','اسم المستخدم (إنجليزي)',`value="${esc(me.username||(auth.currentUser?.email||'').split('@')[0])}" autocapitalize="none" autocomplete="off"`)}
    ${fld('ap','phone','رقم الهاتف',`type="tel" value="${esc(me.phone||'')}"`)}${fld('anp','lock','كلمة سر جديدة (اتركها فارغة إن لم ترد تغييرها)','type="password" autocomplete="new-password"')}
    <button class="full" data-a="asave">${I('check')}حفظ التغييرات</button></div>`
};

/* ===== تحديث الأجزاء المتغيرة ===== */
const upd={
  menu(){
    const cats=['الكل',...new Set(S.products.map(p=>p.category||'عام'))];
    const q=S.q.trim().toLowerCase();
    const l=S.products.filter(p=>(S.cat=='الكل'||(p.category||'عام')==S.cat)&&(!q||(p.name+' '+(p.desc||'')).toLowerCase().includes(q)));
    $('menu-g').innerHTML=`${hb()}<div class="chips">${cats.map(c=>`<button class="chip ${c==S.cat?'on':''}" data-a="cat" data-id="${esc(c)}">${esc(c)}</button>`).join('')}</div>
    <div class="grid">${l.map(p=>{const n=S.cart[p.id]||0;return `<div class="card" data-a="pview" data-id="${p.id}" style="cursor:pointer">${art(p)}<div class="tx"><b>${esc(p.name)}</b><small>${esc(p.desc||'')}</small>
    <div class="row" style="margin-top:auto;padding-top:6px"><b>${money(p.price)}</b>${p.available===false?'<small>غير متوفر</small>':n?`<span class="qty"><button data-a="dec" data-id="${p.id}">${I('minus','sm')}</button><b>${n}</b><button data-a="add" data-id="${p.id}">${I('plus','sm')}</button></span>`:`<button class="add" data-a="add" data-id="${p.id}">${I('plus')}</button>`}</div></div></div>`}).join('')}</div>${l.length?'':E('لا توجد نتائج')}`;
  },
  cart(){
    const it=Object.entries(S.cart).map(([id,q])=>({p:S.products.find(x=>x.id==id),q})).filter(x=>x.p);
    const tot=it.reduce((s,x)=>s+x.p.price*x.q,0);
    $('cl').innerHTML=hb()+(it.length?`<div class="card">${it.map(x=>`<div class="row" style="margin:8px 0"><span><b>${esc(x.p.name)}</b><br><small>${money(x.p.price)}</small></span>
    <span class="qty"><button data-a="dec" data-id="${x.p.id}">${I('minus','sm')}</button><b>${x.q}</b><button data-a="add" data-id="${x.p.id}">${I('plus','sm')}</button></span></div>`).join('')}
    <hr><div class="row"><span>المجموع</span><b>${money(tot)}</b></div>
    ${S.dm=='delivery'?`<div class="row" style="margin-top:8px"><span>${I('bike','sm')} رسوم التوصيل${S.km!=null?` <small>(${S.km.toFixed(1)} كم${S.kest?' تقريبًا':''})</small>`:''}</span><b>${S.kst=='load'?'جارٍ الحساب…':S.km!=null?money(feeOf()):S.loc?'—':'حدد موقعك'}</b></div>`:''}
    <hr><div class="row"><b>الإجمالي</b><b>${money(tot+(S.dm=='delivery'&&S.km!=null?feeOf():0))}</b></div></div>`:E('سلتك فارغة، أضف وجبة من القائمة'));
  },
  my(){$('my-l').innerHTML=S.my.map(o=>card(o,'customer')).join('')||E('لم تطلب شيئًا بعد')},
  ord(){
    const t=new Date().setHours(0,0,0,0),td=S.orders.filter(o=>ms(o)>=t);
    const rev=td.filter(o=>o.status!='cancelled').reduce((s,o)=>s+o.total,0);
    const fl=S.f=='all'?S.orders:S.f=='pend'?S.orders.filter(o=>o.pay=='pending'):S.orders.filter(o=>o.status==S.f);
    $('ord-l').innerHTML=`<div class="stats"><div>${I('receipt')}<b>${td.length}</b><small>طلبات اليوم</small></div><div>${I('trend')}<b>${money(rev)}</b><small>مبيعات اليوم</small></div><div>${I('bell')}<b>${S.orders.filter(o=>o.status=='new').length}</b><small>جديدة</small></div></div>${S.orders.some(ND)?distCard():''}
    <div class="fg">${['all','pend',...Object.keys(ST)].map(k=>`<button class="ft ${k==S.f?'on':''}" data-a="flt" data-id="${k}">${I(FI[k],'sm')}<span>${k=='all'?'الكل':k=='pend'?'بانتظار التحقق':ST[k]}</span><b>${cnt(k,S.orders)}</b></button>`).join('')}</div>${fl.map(o=>card(o,'admin')).join('')||E()}`;
  },
  prod(){
    $('plist').innerHTML=S.products.map(p=>`<div class="card" style="padding:0;overflow:hidden;display:flex"><div style="width:84px">${art(p).replace('height:96px','')}</div><div style="padding:12px;flex:1">
    <div class="row"><b>${esc(p.name)}</b><b>${money(p.price)}</b></div><small>${esc(p.category||'عام')}${p.available===false?' · موقوف':''}</small>
    <div class="acts"><button data-a="pedit" data-id="${p.id}">${I('edit','sm')}</button><button class="gh" data-a="ptog" data-id="${p.id}">${I(p.available===false?'play':'pause','sm')}</button>
    <button class="bad" data-a="pdel" data-id="${p.id}">${I('trash','sm')}${S.cd==p.id?'تأكيد؟':''}</button></div></div></div>`).join('')||E('أضف أول منتج في القائمة');
  },
  drv(){
    const t0=new Date().setHours(0,0,0,0);
    $('dl').innerHTML=distCard()+(S.drivers.map(d=>{const on=d.online!==false,cu=S.orders.filter(o=>o.driverId==d.id&&(o.status=='ready'||o.status=='delivering')).length,dl=S.orders.filter(o=>o.driverId==d.id&&o.status=='delivered'),dn=dl.filter(o=>dtm(o)>=t0).length,cash=dl.filter(o=>o.pay!='paid'&&dtm(o)>(d.settledAt||0)).reduce((x,o)=>x+(+o.total||0),0);
    return `<div class="card"><div class="row"><b>${I('bike')} ${esc(d.name)}</b><span class="b ${on?'p-paid':'p-off'}">${on?'متاح':'غير متاح'}</span></div>
    <small>${esc(d.username)}${d.phone?' · '+esc(d.phone):''}${d.vehicle?' · '+esc(d.vehicle):''}</small>
    <div class="ln">${I('receipt')}<span>قيد التنفيذ: <b>${cu}</b> · سُلّمت اليوم: <b>${dn}</b></span></div><div class="ln">${I('wallet')}<span>عهدة نقدية: <b>${money(cash)}</b></span></div><div class="acts">${cash>0?`<button data-a="settle" data-id="${d.id}">${I('check','sm')}استلمت المبلغ</button>`:''}<button class="bad" data-a="ddel" data-id="${d.id}">${I('trash','sm')}${S.cd==d.id?'تأكيد الحذف؟':'حذف'}</button>${d.phone?`<a class="bt gh" href="tel:${esc(d.phone)}">${I('phone','sm')}اتصال</a>`:''}</div></div>`}).join('')||E('لا يوجد سائقون بعد'));
  },
  hrs(){const b=$('rbox');if(b)b.innerHTML=restHtml();const r=$('rt');if(r&&document.activeElement!=r)r.value=S.rate||'';},
  sinb(){
    $('sinb-l').innerHTML=S.chats.map(c=>{const p=(S.cust[c.id]||S.drivers.find(d=>d.id==c.id)||{}).photo||'',t=c.lastAt?.toDate?.();return `<div class="card" data-a="copen" data-id="${c.id}" style="cursor:pointer"><div class="row"><span class="oh">${av(p)}<div><b>${esc(c.name||'—')}</b><br><small>${c.role=='driver'?'سائق':'زبون'}${c.phone?' · '+esc(c.phone):''}</small></div></span>${+c.unreadAdmin>0?`<i class="bd sn">${c.unreadAdmin}</i>`:''}</div>
    <p class="mu" style="margin:6px 0 2px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap">${esc(c.lastMsg||'')}</p><small>${t?t.toLocaleString('ar-u-nu-latn',{dateStyle:'short',timeStyle:'short'}):'الآن'}</small></div>`}).join('')||E('لا توجد رسائل دعم بعد');
  },
  chat(){
    const el=$('cm');if(!el)return;
    const adm=me.role=='admin',m=S.cmsg;
    el.innerHTML=m.length?m.map(x=>`<div class="mg ${(x.from=='admin')==adm?'me':''}">${esc(x.text)}<small>${ct(x)}</small></div>`).join(''):E('اكتب رسالتك وسيرد عليك فريق الدعم هنا');
    if(S.mc!=m.length){S.mc=m.length;scrollTo(0,1e9)}
    const cid=adm?S.cid:me.uid,c=adm?S.chats.find(x=>x.id==cid):S.sc,k=adm?'unreadAdmin':'unreadUser';
    if(c&&+c[k]>0){const key=cid+':'+c[k];if(MKR!=key){MKR=key;updateDoc(doc(db,'supportChats',cid),{[k]:0}).catch(()=>{})}}else MKR='';
  },
  av(){
    const on=me.online!==false,inc=S.o2.filter(o=>ACT.includes(o.status)&&!o.accepted).sort((a,b)=>ms(a)-ms(b)),t0=new Date().setHours(0,0,0,0),
      dn=S.o2.filter(o=>o.status=='delivered'&&dtm(o)>=t0).length,cur=S.o2.filter(o=>o.accepted&&ACT.includes(o.status)).length;
    $('av-l').innerHTML=`<div class="dst ${on?'on':''}"><div class="row"><span><b>أهلاً ${esc((me.name||'').split(' ')[0])} 👋</b><br><small>${on?'أنت متاح — ستصلك الطلبات':'غير متاح — لن تُسند إليك طلبات'}${on&&me.since?' · منذ '+new Date(me.since).toLocaleTimeString('ar-u-nu-latn',{hour:'numeric',minute:'2-digit'}):''}</small></span>${sw('onl',on,'onl')}</div>
      <div class="mini"><span>${I('box','sm')}<b>${inc.length}</b> بانتظار الاستلام</span><span>${I('bike','sm')}<b>${cur}</b> قيد التنفيذ</span><span>${I('check','sm')}<b>${dn}</b> اليوم</span></div></div>`
      +(inc.length?`<div class="sec">أُسندت إليك</div>`+inc.map(o=>card(o,'driver')).join(''):E(on?'لا توجد طلبات مسندة إليك الآن':'فعّل التوفر لتصلك الطلبات'));
  },
  mine(){
    const t=new Date().setHours(0,0,0,0),cur=S.o2.filter(o=>o.accepted&&ACT.includes(o.status)),
      fin=S.o2.filter(o=>o.status=='delivered'||o.status=='cancelled'),dn=fin.filter(o=>o.status=='delivered'&&dtm(o)>=t),
      cash=dn.filter(o=>o.pay!='paid').reduce((x,o)=>x+(+o.total||0),0);
    $('mine-l').innerHTML=`<div class="stats"><div>${I('bike')}<b>${cur.length}</b><small>قيد التنفيذ</small></div><div>${I('check')}<b>${dn.length}</b><small>سُلّمت اليوم</small></div><div>${I('wallet')}<b>${money(cash)}</b><small>تحصيل نقدي اليوم</small></div></div>`
      +(cur.length?`<div class="sec">قيد التنفيذ</div>`+cur.map(o=>card(o,'driver')).join(''):E('لا توجد طلبات قيد التنفيذ'))
      +(fin.length?`<div class="sec">السابقة</div>`+fin.slice(0,20).map(o=>card(o,'driver')).join(''):'');
  },
  stat(){
    const P={d:['اليوم',0],w:['7 أيام',6],m:['30 يوم',29],a:['الكل',-1]},k=S.sp||'d',n=new Date().setHours(0,0,0,0),fr=P[k][1]<0?0:n-P[k][1]*864e5,sum=L=>L.reduce((x,o)=>x+(+o.total||0),0),fs=L=>L.reduce((x,o)=>x+(+o.fee||0),0),ks=L=>L.reduce((x,o)=>x+(+o.km||0),0),
      dl=S.o2.filter(o=>o.status=='delivered'),pl=dl.filter(o=>dtm(o)>=fr),hand=sum(dl.filter(o=>o.pay!='paid'&&dtm(o)>(me.settledAt||0))),
      days=[...Array(7)].map((_,i)=>{const s=n-(6-i)*864e5;return [s,dl.filter(o=>dtm(o)>=s&&dtm(o)<s+864e5).length]}),mx=Math.max(1,...days.map(x=>x[1])),
      cn=S.o2.filter(o=>o.status=='cancelled'&&dtm(o)>=fr).length,rt=pl.length+cn?Math.round(pl.length/(pl.length+cn)*100):100;
    $('stat-l').innerHTML=`<div class="chips">${Object.entries(P).map(([i,v])=>`<button class="chip ${i==k?'on':''}" data-a="sp" data-id="${i}">${v[0]}</button>`).join('')}</div>
    <div class="stats"><div>${I('check')}<b>${pl.length}</b><small>تم توصيلها</small></div><div>${I('trend')}<b>${money(sum(pl))}</b><small>قيمة الطلبات</small></div><div>${I('wallet')}<b>${money(sum(pl.filter(o=>o.pay!='paid')))}</b><small>تحصيل نقدي</small></div></div>
    <div class="card"><div class="row"><span><b>أرباحي من التوصيل</b><br><small>${ks(pl).toFixed(1)} كم · ${pl.length} طلب</small></span><b style="font-size:19px">${money(fs(pl))}</b></div></div>
    <div class="card"><div class="row"><span><b>عهدتي النقدية</b><br><small>مبالغ حصّلتها ولم تُسلَّم للإدارة بعد</small></span><b style="font-size:19px">${money(hand)}</b></div></div>
    <div class="card"><b>آخر 7 أيام</b><div class="bars">${days.map(([s,c])=>`<div><i style="height:${Math.max(4,c/mx*70)}px"></i><b>${c}</b><small>${new Date(s).toLocaleDateString('ar-u-nu-latn',{weekday:'short'})}</small></div>`).join('')}</div></div>
    <div class="card"><div class="row"><span>نسبة النجاح</span><b>${rt}%</b></div><div class="row" style="margin-top:8px"><span>طلبات ملغاة</span><b>${cn}</b></div></div>`;
  },
  acc(){const sn=$('sup-n');if(sn){const n=supN();sn.textContent=n;sn.hidden=!n}const a=$('ac-av');if(!a||IMG.busy)return;a.innerHTML=av(me.photo,'xl');$('arm').hidden=!me.photo;$('act').textContent=me.photo?'تغيير الصورة':'اختيار صورة'}
};
const supN=()=>me.role=='admin'?S.chats.reduce((a,c)=>a+(+c.unreadAdmin||0),0):(+S.sc?.unreadUser||0);
const ct=m=>{const d=m.createdAt?.toDate?.();if(!d)return 'الآن';const t=d.toLocaleTimeString('ar-u-nu-latn',{hour:'numeric',minute:'2-digit'});return d.toDateString()==new Date().toDateString()?t:d.toLocaleDateString('ar-u-nu-latn',{day:'numeric',month:'numeric'})+' · '+t};
function chatOff(){CU();CU=()=>{};CK=''}
function chatOn(cid){
  if(CK==cid)return;chatOff();CK=cid;S.cmsg=[];
  CU=onSnapshot(query(collection(db,'supportChats',cid,'messages'),orderBy('createdAt','desc'),limit(200)),s=>{S.cmsg=rows(s).reverse();if(S.tab=='chat')upd.chat()},e=>toast(errMsg(e)));
}
const TT=t=>t=='accd'?'بيانات الحساب':t=='sinb'?'رسائل الدعم':t=='chat'?(me.role=='admin'?(S.chats.find(c=>c.id==S.cid)?.name||'محادثة'):'الدعم'):tabs[me.role].find(x=>x[0]==t)[2];
const NV={accd:'acc',sinb:'acc',chat:'acc'};
function badge(id,n){const b=$('bd-'+id);if(b){b.textContent=n;b.hidden=!n}}
function refresh(){
  if(!me)return;
  upd[S.tab]?.();
  const n=Object.values(S.cart).reduce((a,b)=>a+b,0);
  badge('cart',n);badge('ord',S.orders.filter(o=>o.status=='new'||o.pay=='pending').length);badge('av',S.o2.filter(o=>ACT.includes(o.status)&&!o.accepted).length);badge('mine',S.o2.filter(o=>o.accepted&&ACT.includes(o.status)).length);badge('acc',supN());
  const tot=Object.entries(S.cart).reduce((s,[id,q])=>s+(S.products.find(x=>x.id==id)?.price||0)*q,0),fc=$('fc');
  fc.hidden=!(me.role=='customer'&&S.tab=='menu'&&n);
  fc.innerHTML=`<span>${I('cart')} عرض السلة (${n})</span><b>${money(tot)}</b>`;
  autoDist();autoTake();
}
const first1=()=>tabs[me.role][0][0];
function go(t,np){
  if(t=='chat'&&me.role=='admin'&&!S.cid)t='sinb';
  if(!np&&t!=first1())history.pushState(0,'');
  S.tab=t;S.cd='';S.q='';S.mc=-1;
  if(t=='chat')chatOn(me.role=='admin'?S.cid:me.uid);else chatOff();
  $('main').innerHTML=shell[t]();$('nav').hidden=t=='chat';
  $('ttl').textContent=TT(t);
  document.querySelectorAll('#nav button').forEach(b=>b.classList.toggle('on',b.dataset.id==(NV[t]||t)));
  refresh();scrollTo(0,t=='chat'?1e9:0);if(t=='cart')calcFee();
}
addEventListener('popstate',()=>{
  if(MB){MB=false;return}
  if(!$('mp').hidden){$('mp').hidden=true;MO=false;return}
  if(me&&S.tab=='chat')go(me.role=='admin'?'sinb':'acc',true);
  else if(me&&(S.tab=='accd'||S.tab=='sinb'))go('acc',true);
  else if(me&&S.tab!=first1())go(first1(),true);
});

/* ===== الاستماع للبيانات الحية ===== */
const off=()=>{U.forEach(f=>f());U=[];chatOff()};
function listen(){
  off();first=true;
  const L=(q,fn)=>U.push(onSnapshot(q,fn,e=>toast(errMsg(e))));
  const O=collection(db,'orders');
  L(doc(db,'settings','hours'),s=>{S.hours=s.exists()?normH(s.data()):defH();refresh()});
  U.push(onSnapshot(doc(db,'settings','delivery'),s=>{const d=s.exists()?s.data():{};S.rest=d.restLat!=null?{lat:+d.restLat,lng:+d.restLng,addr:d.restAddr||coord(d.restLat,d.restLng)}:null;S.rate=+d.rate||0;refresh();if(S.tab=='cart')calcFee()},()=>{}));
  U.push(onSnapshot(doc(db,'settings','proxy'),s=>{const u=s.exists()?String(s.data().workerUrl||'').trim().replace(/\/+$/,''):'';WORKER=u||DEF_WORKER;if(!s.exists()&&me.role=='admin')setDoc(doc(db,'settings','proxy'),{workerUrl:DEF_WORKER}).catch(()=>{})},()=>{}));
  L(collection(db,'products'),s=>{S.products=rows(s).sort((a,b)=>String(a.category).localeCompare(String(b.category),'ar'));refresh()});
  if(me.role=='customer')L(query(O,where('userId','==',me.uid)),s=>{
    const n=rows(s).sort(byDate);
    n.forEach(o=>{const p=S.my.find(x=>x.id==o.id);if(p&&p.status!=o.status){toast('طلبك الآن: '+ST[o.status]);vib([60,40,60])}});
    S.my=n;refresh();
  });
  if(me.role=='admin'){
    L(query(O,orderBy('createdAt','desc')),s=>{
      if(!first&&s.docChanges().some(c=>c.type=='added'&&!c.doc.metadata.hasPendingWrites)){beep();vib([200,80,200]);toast('طلب جديد!')}
      first=false;S.orders=rows(s);refresh();
    });
    L(query(collection(db,'users'),where('role','==','driver')),s=>{S.drivers=rows(s);refresh()});
    U.push(onSnapshot(query(collection(db,'users'),where('role','==','customer')),s=>{S.cust=Object.fromEntries(rows(s).map(u=>[u.id,u]));refresh()},()=>{}));
  }
  if(me.role=='driver'){
    S.o2g=0;L(query(O,where('driverId','==',me.uid)),s=>{const n=rows(s).sort(byDate);if(S.o2g&&me.online!==false&&n.some(o=>ACT.includes(o.status)&&!o.accepted&&!S.o2.find(x=>x.id==o.id))){beep();vib([200,80,200]);toast('أُسند إليك طلب جديد')}S.o2g=1;S.o2=n;refresh()});
  }
  /* الدعم داخل التطبيق: المدير يرى كل المحادثات، وغيره يرى محادثته فقط */
  let f0=true;
  if(me.role=='admin')U.push(onSnapshot(query(collection(db,'supportChats'),orderBy('lastAt','desc')),s=>{
    const old=Object.fromEntries(S.chats.map(c=>[c.id,c]));
    if(!f0)s.docChanges().forEach(ch=>{if(ch.type=='removed'||ch.doc.metadata.hasPendingWrites)return;const d=ch.doc.data();if((+d.unreadAdmin||0)>(+old[ch.doc.id]?.unreadAdmin||0)&&!(S.tab=='chat'&&S.cid==ch.doc.id)){beep();vib([100,60,100]);toast('رسالة دعم جديدة من '+(d.name||''))}});
    f0=false;S.chats=rows(s);refresh();
  },()=>{}));
  else U.push(onSnapshot(doc(db,'supportChats',me.uid),s=>{
    const n=s.exists()?s.data():null;
    if(!f0&&n&&!s.metadata.hasPendingWrites&&(+n.unreadUser||0)>(+S.sc?.unreadUser||0)&&S.tab!='chat'){vib([60,40,60]);toast('رد جديد من الدعم')}
    f0=false;S.sc=n;refresh();
  },()=>{}));
}

/* ===== الدخول ===== */
async function boot(u){
  const s=await getDoc(doc(db,'users',u.uid));
  if(!s.exists()){await signOut(auth);return toast('الحساب غير مكتمل، تواصل مع الإدارة')}
  me={uid:u.uid,...s.data()};
  if(!tabs[me.role])me.role='customer';
  $('auth').hidden=true;$('app').hidden=false;
  $('who').textContent=me.name||me.username;
  $('nav').innerHTML=tabs[me.role].map(([id,ic,t])=>`<button data-a="tab" data-id="${id}"><span class="pl">${I(ic)}</span>${t}<i class="bd" id="bd-${id}" hidden></i></button>`).join('');
  listen();go(first1(),true);
}
const hideSplash=()=>{if(ready)return;ready=true;setTimeout(()=>$('splash').classList.add('off'),900)};
if(demo){
  S.cart=JSON.parse(sessionStorage.getItem('demo-cart')||'{}');
  addEventListener('pagehide',()=>sessionStorage.setItem('demo-cart',JSON.stringify(S.cart)));
  boot({uid:demo}).finally(()=>$('splash').classList.add('off'));
}else onAuthStateChanged(auth,u=>{
  if(busy)return;
  if(u)boot(u).catch(e=>toast(errMsg(e))).finally(hideSplash);
  else{off();me=null;S.cart={};S.o1=[];S.my=[];S.chats=[];S.sc=null;S.cid='';$('app').hidden=true;$('auth').hidden=false;hideSplash()}
});
const net=()=>{$('off').hidden=navigator.onLine};
addEventListener('online',net);addEventListener('offline',net);net();

/* ===== الإجراءات ===== */
const act={
  mode(){
    reg=!reg;$('rf').hidden=!reg;$('ab').textContent=reg?'إنشاء حساب':'دخول';
    $('am').textContent=reg?'لديك حساب؟ سجّل الدخول':'ليس لديك حساب؟ أنشئ حسابًا';
  },
  async auth(){
    const u=$('un').value.trim().toLowerCase(),p=$('pw').value;
    if(!/^[a-z0-9_.]{3,20}$/.test(u))return toast('اسم المستخدم: أحرف إنجليزية وأرقام فقط (3-20)');
    if(p.length<6)return toast('كلمة المرور 6 أحرف على الأقل');
    if(!reg)return void await signInWithEmailAndPassword(auth,em(u),p);
    const n=$('rn').value.trim();if(!n)return toast('أدخل اسمك الكامل');
    busy=true;
    try{
      const c=await createUserWithEmailAndPassword(auth,em(u),p);
      const isFirst=!(await getDoc(doc(db,'meta','init'))).exists(); // أول حساب = مدير
      await setDoc(doc(db,'users',c.user.uid),{username:u,name:n,phone:$('rp').value.trim(),role:isFirst?'admin':'customer',createdAt:serverTimestamp()});
      if(isFirst)await setDoc(doc(db,'meta','init'),{admin:c.user.uid});
      busy=false;await boot(c.user);
    }catch(e){busy=false;throw e}
  },
  out(){
    if(demo)return location.assign(location.pathname);
    $('sh').hidden=false;
    $('shc').innerHTML=`<div class="c" style="padding:6px 0 10px"><span style="color:var(--bad)">${I('power','big')}</span><b style="display:block;font-size:19px;margin:8px 0 4px">تسجيل الخروج</b><p class="mu">هل تود تسجيل الخروج من الحساب؟</p></div>
    <div class="two"><button class="bad" data-a="outok">نعم</button><button class="gh" data-a="shx">لا</button></div>`;
  },
  async tg(){
    if(!tgOn())return toast('رابط الـ Worker غير مضبوط بالإعدادات');
    let r;try{r=await tgCall('/tg/link')}catch{return toast('تعذر الاتصال بالخادم')}
    if(r.error)return toast(r.error);
    $('sh').hidden=false;
    $('shc').innerHTML=r.linked
      ?`<b style="font-size:18px">إشعارات تلغرام</b><p class="mu" style="margin:8px 0">حسابك مربوط، ستصلك الإشعارات على تلغرام.</p><button class="full bad" data-a="tgoff">إلغاء الربط</button><button class="full gh" data-a="shx">إغلاق</button>`
      :`<b style="font-size:18px">ربط تلغرام</b><p class="mu" style="margin:8px 0">اضغط الزر ثم اضغط Start بالبوت لتصلك إشعارات ${me.role=='admin'?'الطلبات الجديدة والدفعات':'حالة طلباتك والدفع'}.</p><a class="bt full" href="${esc(r.url)}" target="_blank" rel="noopener">${I('bell','sm')}فتح تلغرام</a><button class="full gh" data-a="tg">تم الربط؟ تحقق</button><button class="full gh" data-a="shx">إغلاق</button>`;
  },
  async tgoff(){try{await tgCall('/tg/unlink');toast('تم إلغاء الربط')}catch{toast('تعذر إلغاء الربط')}act.shx()},
  outok(){act.shx();return signOut(auth)},
  theme(){const d=isDark()?'light':'dark';document.documentElement.dataset.theme=d;LS('theme',d);themeUI();vib(10)},
  copen(id){S.cid=id;go('chat')},
  cback(){history.back()},
  async csend(){
    const i=$('cin'),t=(i?.innerText||'').trim().slice(0,1000),adm=me.role=='admin',cid=adm?S.cid:me.uid;
    if(!t||SB||!cid)return;
    SB=true;i.textContent='';
    try{
      const b=writeBatch(db),c=doc(db,'supportChats',cid);
      b.set(doc(collection(c,'messages')),{from:adm?'admin':'user',text:t,createdAt:serverTimestamp()});
      b.set(c,adm?{lastMsg:t,lastAt:serverTimestamp(),unreadUser:increment(1),unreadAdmin:0}
        :{uid:me.uid,name:me.name||me.username||'',role:me.role,phone:me.phone||'',lastMsg:t,lastAt:serverTimestamp(),unreadAdmin:increment(1),unreadUser:0},{merge:true});
      await b.commit();vib(10);
    }catch(e){if(i&&!i.textContent)i.textContent=t;throw e}
    finally{SB=false;$('cin')?.focus()}
  },
  tab:id=>go(id),
  cat(id){S.cat=id;upd.menu()},
  flt(id){S.f=id;upd.ord()},
  nxt(id,b){const v=b.dataset.v;return chg.st(id,v)},
  cxl(id){if(confirm('إلغاء هذا الطلب؟'))return chg.st(id,'cancelled')},
  add(id){S.cart[id]=(S.cart[id]||0)+1;vib(10);refresh()},
  dec(id){if(--S.cart[id]<=0)delete S.cart[id];refresh()},
  async place(){
    const items=Object.entries(S.cart).map(([id,q])=>{const p=S.products.find(x=>x.id==id);return p&&{id,name:p.name,price:p.price,qty:q}}).filter(Boolean);
    const pk=S.dm=='pickup',ad=pk?'استلام من المطعم':S.loc?.addr||'',ph=$('cp').value.trim();
    if(!items.length)return toast('السلة فارغة');
    if(!pk&&!S.loc)return toast('حدد موقع التوصيل أولًا');if(!pk&&!S.rest)return toast('لم يحدد المطعم موقعه بعد، تواصل مع الإدارة');if(!ph)return toast('أدخل رقم الهاتف');
    let w=0;
    if(S.wm=='asap'){if(!hrsLine().o)return toast('نحن مغلقون الآن، اختر موعدًا لاحقًا')}
    else{const d=new Date($('cw').value);if(isNaN(d))return toast('اختر موعد الاستلام');if(d<Date.now()+6e5)return toast('اختر موعدًا بعد 10 دقائق على الأقل');if(!okAt(d))return toast('الموعد خارج أوقات الدوام');w=d.getTime()}
    const sub=items.reduce((s,i)=>s+i.price*i.qty,0);let km=0,fee=0;
    if(!pk){if(S.km==null)await calcFee();if(S.km==null)return toast('تعذر حساب المسافة، حاول مجددًا');km=S.km;fee=feeOf()}
    const total=Math.round((sub+fee)*100)/100;
    const r=await addDoc(collection(db,'orders'),{userId:me.uid,userName:me.name||me.username,userPhoto:me.photo||'',phone:ph,address:ad,lat:pk?0:S.loc.lat,lng:pk?0:S.loc.lng,acc:pk?0:S.loc.acc||0,type:pk?'pickup':'delivery',sub,km:+km.toFixed(2),fee,kmEst:!pk&&S.kest,addrNote:$('cd').value.trim(),note:$('cn').value.trim(),items,total,when:w,pay:'unpaid',payRef:'',payName:'',payMsg:'',status:'new',driverId:'',driverName:'',createdAt:serverTimestamp()});
    S.cart={};vib(80);ntf(r.id);go('my');if(demo)toast('تم إنشاء طلب تجريبي');else act.payopen(r.id,total);
  },
  cancel:id=>updateDoc(doc(db,'orders',id),{status:'cancelled'}).then(()=>ntf(id)),
  take(id){const o=S.o2.find(x=>x.id==id);return sU(doc(db,'orders',id),{accepted:true},o&&o.status=='ready'?{status:'delivering',startedAt:serverTimestamp()}:{}).then(()=>{ntf(id);vib(30);toast('تم استلام الطلب');go('mine')})},
  rel(id){if(confirm('إلغاء استلام هذا الطلب وإعادته للإدارة؟'))return sU(doc(db,'orders',id),{driverId:'',driverName:'',accepted:false},{relBy:me.uid}).then(()=>{toast('أُعيد الطلب للتوزيع');ntf(id)})},
  start:id=>sU(doc(db,'orders',id),{status:'delivering'},{startedAt:serverTimestamp()}).then(()=>{ntf(id);vib(30);toast('بدأ التوصيل — الطلب الآن في طلباتي');go('mine')}),
  done:id=>sU(doc(db,'orders',id),{status:'delivered'},{deliveredAt:serverTimestamp()}).then(()=>{ntf(id);vib(40);toast('تم التسليم ✓')}),
  /* التوزيع والتسوية وحساب السائق */
  settle(id){const d=S.drivers.find(x=>x.id==id);if(d&&confirm(`تأكيد استلام العهدة النقدية من ${d.name}؟`))return updateDoc(doc(db,'users',id),{settledAt:Date.now()}).then(()=>toast('تمت التسوية'))},
  sp(id){S.sp=id;upd.stat()},
  gt(id){go(id)},
  async vsave(){const v=$('vh').value.trim();await updateDoc(doc(db,'users',me.uid),{vehicle:v});me.vehicle=v;toast('تم الحفظ ✓')},
  /* الموعد والدفع */
  wm(id){S.wm=id;document.querySelectorAll('.wm').forEach(b=>b.classList.toggle('on',b.dataset.id==id));$('cwb').hidden=id=='asap'},
  payopen(id,t){S.pay={id,total:typeof t=='number'?t:S.my.find(x=>x.id==id)?.total||0};sheet(1)},
  paydone(){sheet(2)},
  shx(){$('sh').hidden=true},
  copy(){
    const fb=()=>{const i=document.createElement('input');i.value=SHAM;document.body.appendChild(i);i.select();try{document.execCommand('copy')}catch{}i.remove()};
    try{navigator.clipboard.writeText(SHAM).catch(fb)}catch{fb()}
    toast('تم نسخ الرقم');vib(15);
  },
  async paysend(){
    const ref=$('pr').value.trim(),same=$('psw').checked,nm=$('pnm').value.trim();
    if(ref.length<4)return toast('أدخل رقم العملية');
    if(!same&&!nm)return toast('أدخل اسمك كما هو في شام كاش');
    const pid=S.pay.id;
    await updateDoc(doc(db,'orders',pid),{pay:'pending',payRef:ref,payName:same?(me.name||me.username):nm,payMsg:''});
    ntf(pid);act.shx();toast('أُرسلت للتحقق، سنؤكد الدفع قريبًا');
  },
  pconf:id=>updateDoc(doc(db,'orders',id),{pay:'paid',payMsg:''}).then(()=>ntf(id)),
  prej:id=>updateDoc(doc(db,'orders',id),{pay:'unpaid',payRef:'',payName:'',payMsg:'لم نتمكن من التحقق من العملية، تأكد من الرقم وأعد الإرسال'}).then(()=>ntf(id)),
  /* أوقات الدوام */
  async hsave(){
    const days=DAYS.map((_,i)=>({open:$('ho'+i).checked,from:$('hf'+i).value||'09:00',to:$('ht'+i).value||'23:00'}));
    await setDoc(doc(db,'settings','hours'),{days,pause:$('hp').checked});toast('تم حفظ أوقات الدوام');
  },
  hcp(i){DAYS.forEach((_,j)=>{$('ho'+j).checked=$('ho'+i).checked;setT('hf'+j,$('hf'+i).value);setT('ht'+j,$('ht'+i).value)});toast('تم التعميم، اضغط حفظ')},
  /* الموقع */
  async gps(_,b){
    const lab=b.innerHTML;b.disabled=true;b.innerHTML=I('target','sm')+'جارٍ التحديد…';
    try{
      const p=await locate(q=>{b.innerHTML=I('target','sm')+'±'+Math.round(q.coords.accuracy)+' م'});
      const la=p.coords.latitude,ln=p.coords.longitude,acc=Math.round(p.coords.accuracy);
      b.innerHTML=I('target','sm')+'جارٍ جلب العنوان…';
      setLoc({lat:la,lng:ln,acc,addr:(await rev(la,ln))||coord(la,ln),src:'gps'});
      toast(acc>50?`تم التحديد بدقة منخفضة (±${acc} م)، شغّل GPS أو عدّل الدبوس من الخريطة`:`تم تحديد موقعك بدقة ±${acc} م`);vib(40);
    }catch(e){toast(geoErr(e))}
    finally{b.disabled=false;b.innerHTML=lab}
  },
  mapo(){return mapOpen(false)},
  dm(id){S.dm=id;document.querySelectorAll('.dmb').forEach(b=>b.classList.toggle('on',b.dataset.id==id));$('dlv').hidden=id=='pickup';$('pkn').hidden=id!='pickup';calcFee()},
  restmap(){return mapOpen(false,null,'rest')},
  async dsave(){const v=parseFloat($('rt').value);if(isNaN(v)||v<0)return toast('أدخل أجرة صحيحة');await setDoc(doc(db,'settings','delivery'),{rate:v},{merge:true});toast('تم حفظ الأجرة ✓')},
  mview(id){const o=[...S.orders,...S.o1,...S.o2].find(x=>x.id==id);if(!o||!o.lat)return toast('لا توجد إحداثيات لهذا الطلب');return mapOpen(true,o)},
  mpx(){$('mp').hidden=true;if(MO){MO=false;MB=true;history.back()}},
  mme(){return meMap(false)},
  async msearch(){
    const q=$('ms').value.trim();if(q.length<2)return;
    try{MR=await web(`https://nominatim.openstreetmap.org/search?format=jsonv2&limit=6&accept-language=ar&q=${encodeURIComponent(q)}`)}catch{return toast('تعذر البحث الآن، حرّك الخريطة يدويًا')}
    const bx=$('mres');bx.hidden=false;
    bx.innerHTML=MR.length?MR.map((x,i)=>`<button data-a="mgo" data-id="${i}">${I('pin','sm')}<span>${esc(x.display_name)}</span></button>`).join(''):'<p class="mu c" style="padding:14px">لا توجد نتائج</p>';
  },
  mgo(i){const x=MR[+i];$('mres').hidden=true;MP.setView([+x.lat,+x.lon],17)},
  async mok(){
    const c=MP.getCenter();
    const a=MA&&Math.abs(MA.lat-c.lat)<1e-6&&Math.abs(MA.lng-c.lng)<1e-6?MA.addr:((await rev(c.lat,c.lng))||coord(c.lat,c.lng));
    if(MM=='rest'){await setDoc(doc(db,'settings','delivery'),{restLat:c.lat,restLng:c.lng,restAddr:a},{merge:true});act.mpx();return toast('تم حفظ موقع المطعم ✓')}
    setLoc({lat:c.lat,lng:c.lng,acc:0,addr:a,src:'map'});act.mpx();toast('تم تحديد موقع التوصيل');
  },
  /* منتقيات الخيارات */
  pick(id,b){
    const k=b.dataset.k;
    osheet(k=='st'?'حالة الطلب':'السائق'+(S.drivers.some(d=>!ONL(d))?` · ${S.drivers.filter(d=>!ONL(d)).length} غير متاح`:''),k=='st'?Object.entries(ST):[['','بدون سائق'],...S.drivers.filter(ONL).map(d=>[d.id,'🟢 '+d.name])],b.dataset.v,v=>chg[k](id,v));
  },
  opick(i){act.shx();return PKF(+i)},
  ptime(id){const [h,m]=$(id).value.split(':').map(Number);T={id,h12:(h%12)||12,m:m||0,pm:h>=12,title:'اختر الوقت'};tsheet()},
  pdt(){
    const n=new Date(),days=[...Array(7)].map((_,i)=>new Date(n.getFullYear(),n.getMonth(),n.getDate()+i)),d=new Date($('cw').value);
    const di=Math.max(0,days.findIndex(x=>x.toDateString()==d.toDateString()));
    T={id:'cw',days,di,h12:(d.getHours()%12)||12,m:d.getMinutes(),pm:d.getHours()>=12,title:'موعد الاستلام'};tsheet();
  },
  tday(i){T.di=+i;tsheet()},
  tok(){
    const p2=x=>String(x).padStart(2,'0'),h=(T.h12%12)+(T.pm?12:0);
    if(T.days){const d=new Date(T.days[T.di]);d.setHours(h,T.m,0,0);$('cw').value=lt(d);$('cwb2').firstElementChild.textContent=fdt(d)}
    else setT(T.id,p2(h)+':'+p2(T.m));
    act.shx();
  },
  /* المنتج: التفاصيل والطلب السريع */
  pview(id){
    const p=S.products.find(x=>x.id==id);if(!p)return;
    const n=S.cart[id]||0,q=Math.max(1,n),ok=p.available!==false;S.pq={id,q};
    $('sh').hidden=false;
    $('shc').innerHTML=`<div class="pd">${art(p)}<h2>${esc(p.name)}</h2><small>${esc(p.category||'عام')}</small>
    ${p.desc?`<p style="margin:10px 0;line-height:1.8">${esc(p.desc)}</p>`:''}
    <div class="row" style="margin:14px 0 6px"><b style="font-size:20px">${money(p.price)}</b>${ok?`<span class="qty"><button data-a="pqd">${I('minus','sm')}</button><b id="pdq">${q}</b><button data-a="pqi">${I('plus','sm')}</button></span>`:'<span class="b p-unpaid">غير متوفر</span>'}</div>
    ${ok?`<div class="row"><small>الإجمالي</small><b id="pdt">${money(p.price*q)}</b></div>
    <button class="full" data-a="pnow">${I('wallet')}اطلب الآن</button>
    <button class="full gh" data-a="pcart">${I('cart')}${n?'تحديث السلة':'أضف للسلة'}</button>`:''}
    <button class="full gh" data-a="shx">إغلاق</button></div>`;
  },
  pqi(){pqs(1)},pqd(){pqs(-1)},
  pcart(){const x=S.pq;if(!x)return;S.cart[x.id]=x.q;act.shx();vib(10);toast('تم تحديث السلة');refresh()},
  pnow(){const x=S.pq;if(!x)return;S.cart[x.id]=x.q;act.shx();go('cart')},
  /* حسابي */
  apick(){if(IMG.busy)return toast('جارٍ رفع صورة...');$('af').click()},
  async arm(){await updateDoc(doc(db,'users',me.uid),{photo:''});me.photo='';upd.acc();toast('تم حذف الصورة')},
  async asave(_,b){
    if(AB)return;
    const u=auth.currentUser,cur=$('acp').value,np=$('anp').value,cu=me.username||(u.email||'').split('@')[0];
    const n=$('an').value.trim(),un=$('au').value.trim().toLowerCase(),ph=$('ap').value.trim(),d={};
    if(!n)return toast('أدخل الاسم');
    if(!/^[a-z0-9_.]{3,20}$/.test(un))return toast('اسم المستخدم: أحرف إنجليزية وأرقام فقط (3-20)');
    if(np&&np.length<6)return toast('كلمة السر الجديدة 6 أحرف على الأقل');
    if(n!=(me.name||''))d.name=n;if(un!=cu)d.username=un;if(ph!=(me.phone||''))d.phone=ph;
    if(!Object.keys(d).length&&!np)return toast('لم تغيّر شيئًا');
    if(!cur)return toast('أدخل كلمة السر الحالية');
    AB=true;b.disabled=true;
    try{
      try{await reauthenticateWithCredential(u,EmailAuthProvider.credential(u.email,cur))}
      catch(e){if(e.code=='auth/invalid-credential'||e.code=='auth/wrong-password')return toast('كلمة السر الحالية غير صحيحة');throw e}
      if(d.username){try{await updateEmail(u,em(d.username))}catch(e){if(e.code=='auth/operation-not-allowed')return toast('تعذر تغيير اسم المستخدم حاليًا، تواصل مع الإدارة');throw e}}
      if(Object.keys(d).length){await updateDoc(doc(db,'users',me.uid),d);Object.assign(me,d);$('who').textContent=me.name||me.username}
      if(np)await updatePassword(u,np);
      ['acp','anp'].forEach(i=>$(i).value='');vib(40);toast('تم حفظ التغييرات ✓');
    }finally{AB=false;b.disabled=false}
  },
  /* المنتجات */
  ppick(){if(IMG.busy)return toast('جارٍ رفع صورة...');$('pf').click()},
  prm(){pimg('')},
  async psave(){
    if(IMG.busy)return toast('انتظر اكتمال رفع الصورة');
    const d={name:$('pn').value.trim(),price:parseFloat($('pp').value),category:$('pc').value.trim()||'عام',img:$('pi').value.trim(),desc:$('pd').value.trim()};
    if(!d.name||isNaN(d.price))return toast('أدخل اسم المنتج وسعره');
    if(S.edit)await updateDoc(doc(db,'products',S.edit),d);else await addDoc(collection(db,'products'),{...d,available:true});
    act.pclr();toast('تم حفظ المنتج');
  },
  pclr(){S.edit='';['pn','pp','pc','pd'].forEach(i=>$(i).value='');pimg('');$('pt').textContent='إضافة منتج'},
  pedit(id){
    const p=S.products.find(x=>x.id==id);S.edit=id;
    $('pn').value=p.name;$('pp').value=p.price;$('pc').value=p.category||'';pimg(p.img||'');$('pd').value=p.desc||'';
    $('pt').textContent='تعديل: '+p.name;scrollTo(0,0);
  },
  ptog:id=>updateDoc(doc(db,'products',id),{available:S.products.find(x=>x.id==id).available===false}),
  async pdel(id){
    if(S.cd!=id){S.cd=id;upd.prod();return toast('اضغط مرة أخرى للتأكيد')}
    S.cd='';await deleteDoc(doc(db,'products',id));
  },
  /* السائقون: الحساب يُنشأ عبر تطبيق ثانوي حتى لا يخرج المدير من حسابه */
  async dadd(){
    const u=$('du').value.trim().toLowerCase(),p=$('dp').value,n=$('dn').value.trim();
    if(!n||!/^[a-z0-9_.]{3,20}$/.test(u)||p.length<6)return toast('أدخل الاسم، واسم مستخدم إنجليزي، وكلمة مرور 6 أحرف+');
    const sa=initializeApp(cfg,'sec'+Date.now()),sx=getAuth(sa);
    try{
      const c=await createUserWithEmailAndPassword(sx,em(u),p);
      await setDoc(doc(db,'users',c.user.uid),{username:u,name:n,phone:$('dph').value.trim(),role:'driver',createdAt:serverTimestamp()});
      ['dn','du','dp','dph'].forEach(i=>$(i).value='');toast('تم إنشاء حساب السائق');
    }finally{await signOut(sx).catch(()=>{});deleteApp(sa)}
  },
  async ddel(id){
    if(S.cd!=id){S.cd=id;upd.drv();return toast('اضغط مرة أخرى للتأكيد')}
    S.cd='';await deleteDoc(doc(db,'users',id));toast('تم حذف السائق');
  }
};
const pqs=k=>{const x=S.pq,p=S.products.find(y=>y.id==x.id);if(!p)return;x.q=Math.max(1,Math.min(99,x.q+k));$('pdq').textContent=x.q;$('pdt').textContent=money(p.price*x.q)};
const chg={
  psw:(_,c)=>{$('pnb').hidden=c},
  onl:(_,c)=>{
    const sy=()=>document.querySelectorAll('[data-ch="onl"]').forEach(x=>x.checked=me.online!==false),n=S.o2.filter(o=>INC.includes(o.status)).length;
    if(!c&&n&&!confirm(`لديك ${n} طلب قادم ما زال مُسنداً لك. تعطيل التوفر؟`)){sy();return}
    return sU(doc(db,'users',me.uid),{online:c},{since:c?Date.now():0}).then(()=>{me.online=c;me.since=c?Date.now():0;toast(c?'أنت الآن متاح للتوصيل':'أنت الآن غير متاح');sy();refresh()}).catch(e=>{sy();refresh();throw e})
  },
  st:(id,v)=>sU(doc(db,'orders',id),{status:v},v=='delivered'?{deliveredAt:serverTimestamp()}:{}).then(()=>ntf(id)),
  dr:(id,v)=>{const d=S.drivers.find(x=>x.id==v);if(v&&(!d||!ONL(d)))return toast('هذا السائق غير متاح حالياً');v?AD.skip.delete(id):AD.skip.add(id);return updateDoc(doc(db,'orders',id),{driverId:v,driverName:S.drivers.find(x=>x.id==v)?.name||'',accepted:false}).then(()=>ntf(id))}
};
const run=p=>Promise.resolve(p).catch(e=>toast(errMsg(e)));
document.addEventListener('change',async e=>{
  if(e.target.id!=='pf')return;const f=e.target.files[0];e.target.value='';if(!f||IMG.busy)return;
  IMG.busy=true;$('ipt').textContent='جارٍ الرفع...';$('ipv').classList.add('ld');
  try{pimg(await upImg(f));toast('تم رفع الصورة ✓')}
  catch(x){pimg($('pi')?.value);toast('فشل رفع الصورة: '+(x.name=='AbortError'?'انتهت المهلة':x.message))}
  finally{IMG.busy=false;$('ipv')?.classList.remove('ld')}
});
document.addEventListener('change',async e=>{
  if(e.target.id!=='af')return;const f=e.target.files[0];e.target.value='';if(!f||IMG.busy)return;
  IMG.busy=true;$('act').textContent='جارٍ الرفع...';$('ac-av').firstElementChild?.classList.add('avl');
  try{const u=await upImg(f,480);await updateDoc(doc(db,'users',me.uid),{photo:u});me.photo=u;toast('تم تحديث الصورة ✓')}
  catch(x){toast('فشل رفع الصورة: '+(x.name=='AbortError'?'انتهت المهلة':x.message||x.code))}
  finally{IMG.busy=false;if(S.tab=='acc')upd.acc()}
});
if(demo){
  document.addEventListener('click',e=>{
    const action=e.target.closest('[data-a]')?.dataset.a;
    if(['dadd','ddel','asave','ppick','apick','payopen','tg','tgoff'].includes(action)){
      e.preventDefault();e.stopImmediatePropagation();toast('هذه الميزة غير متاحة في التجربة');
    }
  },true);
}
document.addEventListener('click',e=>{const b=e.target.closest('[data-a]');if(b)try{run(act[b.dataset.a]?.(b.dataset.id,b))}catch(x){toast('خطأ: '+(x.message||x))}});
document.addEventListener('change',e=>{const t=e.target;if(t.dataset.ch)run(chg[t.dataset.ch](t.dataset.id,t.type=='checkbox'?t.checked:t.value))});
document.addEventListener('input',e=>{if(e.target.id=='sq'){S.q=e.target.value;upd.menu()}});
document.addEventListener('keydown',e=>{if(e.key=='Enter'&&e.target.id=='ms'){e.preventDefault();run(act.msearch())}if(e.key=='Enter'&&e.target.id=='cin'){e.preventDefault();run(act.csend())}});
document.addEventListener('contextmenu',e=>e.preventDefault());
setInterval(()=>{if(me&&['menu','cart'].includes(S.tab))refresh()},6e4); // تحديث حالة الدوام
setTimeout(hideSplash,6000); // احتياط إن تأخر Firebase
