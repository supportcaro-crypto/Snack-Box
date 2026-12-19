// Tab-local data for the preview. No Firebase SDK, credentials or network writes.
const key = 'snack-demo-v1'
const listeners = new Set()
const timestamp = (ms = Date.now()) => ({
  ms, toMillis: () => ms, toDate: () => new Date(ms)
})
function seed() {
  const data = {
    'settings/hours': {days: Array.from({length:7},()=>({open:true,from:'00:00',to:'00:00'}))},
    'settings/delivery': {restLat:33.51,restLng:36.29,restAddr:'دمشق',rate:0.5},
    'settings/proxy': {},
    'users/customer': {name:'نور',role:'customer',username:'nour',phone:'0000000000'},
    'users/driver': {name:'سامر',role:'driver',username:'samer',online:true,vehicle:'دراجة'},
    'users/admin': {name:'ليان',role:'admin',username:'layan'}
  }
  for(const [id,name,price,category,desc] of [
    ['burger','برغر كلاسيك',4,'برغر','لحم مشوي وجبنة شيدر ومخلل'],
    ['chicken','برغر كرسبي',3.5,'برغر','دجاج مقرمش وسلطة الملفوف'],
    ['pizza','بيتزا مارغريتا',5,'بيتزا','موزاريلا وريحان طازج'],
    ['fries','بطاطا مقلية',1.5,'مقبلات','بطاطا مع صوص الجبنة'],
    ['juice','عصير برتقال',2,'مشروبات','برتقال معصور طازج'],
    ['coffee','آيس لاتيه',2.5,'مشروبات','إسبريسو مع حليب بارد']
  ]) data['products/'+id]={name,price,category,desc,available:true,img:'demo/'+id+'.jpg'}
  for(const [i,status] of ['new','ready','delivered'].entries()){
    data['orders/'+(10452-i)] = {
      userId:'customer',userName:'نور',phone:'0000000000',address:'دمشق، شارع الحمراء',
      driverId:'driver',driverName:'سامر',accepted:i===2,status,type:'delivery',
      items:[{id:'burger',name:'برغر كلاسيك',price:4,qty:1}],sub:4,fee:1,km:2,
      total:5,pay:i?'paid':'unpaid',createdAt:timestamp(Date.now()-(i+1)*600000)
    }
  }
  return data
}
const data = JSON.parse(sessionStorage.getItem(key),(_,v)=>v?.ms ? timestamp(v.ms) : v) || seed()
export const serverTimestamp = () => timestamp()
export const increment = delta => ({delta})
export const collection = (base,...parts) => ({path:[base.path,...parts].filter(Boolean).join('/')})
export function doc(base,...parts){
  const ref = collection(base,...(parts.length ? parts : [crypto.randomUUID()]))
  return {...ref,id:ref.path.split('/').pop()}
}
export const where = (field,op,value) => ({field,value})
export const orderBy = sort => ({sort})
export const limit = count => ({count})
export const query = (ref,...constraints) => Object.assign({},ref,...constraints)
function snapshot(ref){
  const value = data[ref.path]
  if(ref.id) return {id:ref.id,exists:()=>!!value,data:()=>value,metadata:{}}
  const prefix=ref.path+'/'
  let docs=Object.keys(data).filter(path=>path.startsWith(prefix)&&!path.slice(prefix.length).includes('/'))
    .filter(path=>!ref.field||data[path][ref.field]===ref.value)
    .map(path=>snapshot(doc(ref,path.slice(prefix.length))))
  if(ref.sort) docs.sort((a,b)=>b.data()[ref.sort].ms-a.data()[ref.sort].ms)
  return {docs:docs.slice(0,ref.count??docs.length),docChanges:()=>[]}
}
export const getDoc = async ref => snapshot(ref)
export function onSnapshot(ref,callback){
  const listener=path=>{
    if(!path || ref.path===path || path.slice(0,path.lastIndexOf('/'))===ref.path)
      callback(snapshot(ref))
  }
  listeners.add(listener)
  queueMicrotask(()=>listeners.has(listener)&&listener())
  return ()=>listeners.delete(listener)
}
function notify(path){
  sessionStorage.setItem(key,JSON.stringify(data))
  for(const listener of listeners) listener(path)
}
export async function setDoc({path},fields,options){
  const next=options?.merge ? {...data[path]} : {}
  for(const [k,v] of Object.entries(fields))
    next[k]=v?.delta ? (next[k]||0)+v.delta : v
  data[path]=next
  notify(path)
}
export const updateDoc = (ref,fields)=>setDoc(ref,fields,{merge:true})
export async function addDoc(ref,fields){
  const target=doc(ref)
  await setDoc(target,fields)
  return target
}
export async function deleteDoc({path}){
  delete data[path]
  notify(path)
}
export function writeBatch(){
  const writes=[]
  return {set:(...args)=>writes.push(args),commit:()=>Promise.all(writes.map(args=>setDoc(...args)))}
}
