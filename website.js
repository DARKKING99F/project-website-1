'use strict';
const contentApi=window.siteContent;
const esc=contentApi?.escape||((v)=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c])));
const productGrid=document.getElementById('productGrid');
const categoryHost=document.getElementById('categoryPills');
const searchInput=document.getElementById('productSearch');
const emptyResults=document.getElementById('emptyResults');
let activeFilter='all',snowCanvas=null,snowContext=null,snowFrame=0,snowLastFrame=0,snowConfig=null,snowFlakes=[];
function renderSite(data){
 if(!data)return;
 const previewBanner=document.getElementById('previewBanner');if(previewBanner)previewBanner.hidden=!contentApi?.isPreview?.();
 activeFilter='all';
 const root=document.documentElement;
 root.style.setProperty('--hero-title-size',data.fontSizes.heroTitle+'px');
 root.style.setProperty('--hero-subtitle-size',data.fontSizes.heroSubtitle+'px');
 root.style.setProperty('--category-font-size',data.fontSizes.category+'px');
 root.style.setProperty('--product-title-size',data.fontSizes.productTitle+'px');
 root.style.setProperty('--site-background',data.colors.background);
 const hex=data.colors.background.slice(1),rgb=[0,2,4].map(i=>parseInt(hex.slice(i,i+2),16));const luminance=rgb.map(v=>{v/=255;return v<=.03928?v/12.92:Math.pow((v+.055)/1.055,2.4)});const light=luminance[0]*.2126+luminance[1]*.7152+luminance[2]*.0722<.18;const foreground=light?'#f2f3f7':'#20232b';root.style.setProperty('--site-foreground',foreground);root.style.setProperty('--site-muted',foreground);
 const heroTitle=document.querySelector('.hero h1'),heroSubtitle=document.querySelector('.hero-copy>p');
 const catalogTitle=document.querySelector('.products-section .section-heading h2');
 const catalogSubtitle=document.querySelector('.products-section .section-heading p');
 if(heroTitle)heroTitle.innerHTML=data.hero.title.split('|').map(esc).join('<br>');
 if(heroSubtitle)heroSubtitle.textContent=data.hero.subtitle;
 if(catalogTitle)catalogTitle.textContent=data.catalog.title;
 if(catalogSubtitle)catalogSubtitle.textContent=data.catalog.subtitle;
 if(categoryHost){
  const popular=[['all','ทั้งหมด'],['car','รถยนต์'],['motorcycle','รถจักรยานยนต์'],['electric','รถไฟฟ้า'],['new','มาใหม่'],['promotions','โปรโมชัน']];
  categoryHost.innerHTML=popular.map(([id,label],i)=>'<button class="category-pill '+(i===0?'active':'')+'" type="button" data-filter="'+id+'" role="tab" aria-selected="'+(i===0)+'">'+label+'</button>').join('');
  categoryHost.querySelectorAll('.category-pill').forEach(b=>b.addEventListener('click',()=>selectCategory(b)));
 }
 const specsById={'city-160':{price:78900,type:'motorcycle',fuel:'gasoline',body:'scooter',colors:['#20232b','#e8e8e8','#c93136'],isNew:true},'e-motion':{price:89900,type:'motorcycle',fuel:'electric',body:'scooter',colors:['#20232b','#d8dedb']},'tourer-350':{price:189000,type:'motorcycle',fuel:'gasoline',body:'touring',colors:['#b92832','#20232b','#eeeeee']},'urban-ev':{price:899000,type:'car',fuel:'electric',body:'suv',colors:['#dce5ea','#20232b']}};
 if(productGrid)productGrid.innerHTML=data.products.filter(p=>p.active).map((p,i)=>{
  const meta=specsById[p.id]||{price:0,type:p.category.includes('car')?'car':'motorcycle',fuel:p.category.includes('electric')?'electric':'gasoline',body:'',colors:['#20232b']};
  const tone=['visual-lime','visual-sand','visual-red','visual-blue'].includes(p.tone)?p.tone:['visual-lime','visual-sand','visual-red','visual-blue'][i%4];
  const image=contentApi?.validImage?.(p.image)?'<img class="product-photo" src="'+esc(p.image)+'" alt="'+esc(p.name)+'" loading="lazy" referrerpolicy="no-referrer">':'';
  return'<article class="product-card" data-id="'+esc(p.id)+'" data-category="'+esc(p.category)+'" data-vehicle-type="'+meta.type+'" data-fuel="'+meta.fuel+'" data-body="'+meta.body+'" data-price="'+meta.price+'" data-new="'+Boolean(meta.isNew)+'" data-name="'+esc(p.name.toLocaleLowerCase('th-TH'))+'" tabindex="0" role="button" aria-label="ดูรายละเอียด '+esc(p.name)+'"><div class="product-visual '+tone+'">'+(p.tag?'<span class="product-tag">'+esc(p.tag)+'</span>':'')+'<span class="visual-caption">'+esc(p.name.toUpperCase())+'</span>'+image+'</div><div class="product-info"><div><span class="product-type">'+esc(p.type)+'</span><h3>'+esc(p.name)+'</h3><span class="card-price">เริ่มต้น ฿'+meta.price.toLocaleString('th-TH')+'</span></div><span class="product-arrow" aria-hidden="true">↗</span></div><div class="product-foot"><span>'+esc(p.description)+'</span><span class="color-dots" aria-label="สีที่มีจำหน่าย">'+meta.colors.map(c=>'<i style="--swatch:'+c+'" title="สีรถ"></i>').join('')+'</span></div></article>';
 }).join('');
 applyFilter();
 configureSnow(data.effects.snow);
}
function selectCategory(button){
 activeFilter=button.dataset.filter;
 if(categoryHost)categoryHost.querySelectorAll('.category-pill').forEach(item=>{
  const selected=item===button;item.classList.toggle('active',selected);item.setAttribute('aria-selected',String(selected));
 });
 applyFilter();
}
function applyFilter(){
 if(!productGrid||!searchInput||!emptyResults)return;
 const query=searchInput.value.trim().toLocaleLowerCase('th-TH');
 let visible=0;
 productGrid.querySelectorAll('.product-card').forEach(card=>{
  const categories=card.dataset.category.split(/\s+/),matchesCategory=activeFilter==='all'||activeFilter==='promotions'||(activeFilter==='new'?card.dataset.new==='true':activeFilter==='electric'?card.dataset.fuel==='electric':card.dataset.vehicleType===activeFilter);
  const type=document.getElementById('facetType')?.value,fuel=document.getElementById('facetFuel')?.value,body=document.getElementById('facetBody')?.value,maxPrice=Number(document.getElementById('facetPrice')?.value||2000000);
  const matchesFacets=(!type||card.dataset.vehicleType===type)&&(!fuel||card.dataset.fuel===fuel)&&(!body||card.dataset.body===body)&&Number(card.dataset.price)<=maxPrice;
  const matchesQuery=(card.dataset.name+' '+card.textContent).toLocaleLowerCase('th-TH').includes(query);
  card.hidden=!(matchesCategory&&matchesFacets&&matchesQuery);if(!card.hidden)visible++;
 });
 emptyResults.hidden=visible>0;
}
if(searchInput)searchInput.addEventListener('input',applyFilter);
['facetType','facetFuel','facetBody','facetPrice'].forEach(id=>document.getElementById(id)?.addEventListener('input',applyFilter));document.getElementById('facetPrice')?.addEventListener('input',e=>{document.getElementById('priceLabel').value=Number(e.target.value).toLocaleString('th-TH')});
const detailDialog=document.getElementById('vehicleDialog'),detailHost=document.getElementById('vehicleDetail');
const vehicleSpecs={"city-160":{price:78900,engine:'160 ซีซี · เบนซิน',power:'กำลังสูงสุด 11.3 kW',consumption:'ประหยัดน้ำมัน',weight:'น้ำหนัก 134 กก.',size:'ที่นั่ง 2 คน',colors:['#20232b','#e8e8e8','#c93136']},"e-motion":{price:89900,engine:'มอเตอร์ไฟฟ้า',power:'มอเตอร์ 3 kW',consumption:'ระยะวิ่งสูงสุด 80 กม.*',weight:'น้ำหนัก 98 กก.',size:'ที่นั่ง 2 คน',colors:['#20232b','#d8dedb']},"tourer-350":{price:189000,engine:'350 ซีซี · เบนซิน',power:'กำลังสูงสุด 29 kW',consumption:'ประหยัดน้ำมัน',weight:'น้ำหนัก 178 กก.',size:'ที่นั่ง 2 คน',colors:['#b92832','#20232b','#eee']},"urban-ev":{price:899000,engine:'มอเตอร์ไฟฟ้า',power:'มอเตอร์คู่ 150 kW',consumption:'ระยะวิ่งสูงสุด 420 กม.*',weight:'น้ำหนัก 1,680 กก.',size:'4,300 × 1,820 × 1,610 มม. · 5 ที่นั่ง',colors:['#dce5ea','#20232b']}};
function showVehicle(id){const d=contentApi?.read(),p=d?.products.find(x=>x.id===id);if(!p)return;const s=vehicleSpecs[id]||{price:0,engine:p.type,power:'สอบถามผู้จำหน่าย',consumption:'สอบถามผู้จำหน่าย',weight:'สอบถามผู้จำหน่าย',size:'สอบถามผู้จำหน่าย',colors:['#20232b','#ddd']};detailHost.innerHTML='<div class="detail-image">'+(contentApi?.validImage?.(p.image)?'<img src="'+esc(p.image)+'" alt="'+esc(p.name)+'">':'')+'</div><span class="eyebrow">'+esc(p.type)+'</span><h2>'+esc(p.name)+'</h2><p class="detail-price">ราคาเริ่มต้น ฿'+s.price.toLocaleString('th-TH')+'</p><div class="swatches">สีที่มีจำหน่าย: '+s.colors.map(c=>'<i style="--swatch:'+c+'" title="สีรถ"></i>').join('')+'</div><div class="spec-grid"><span>เครื่องยนต์/มอเตอร์<b>'+s.engine+'</b></span><span>กำลัง<b>'+s.power+'</b></span><span>อัตราสิ้นเปลือง/ระยะวิ่ง<b>'+s.consumption+'</b></span><span>น้ำหนัก<b>'+s.weight+'</b></span><span>ขนาด/ที่นั่ง<b>'+s.size+'</b></span></div><p class="disclaimer">ข้อมูลและราคาเป็นข้อมูลตัวอย่างสำหรับต้นแบบ โปรดตรวจสอบกับผู้จำหน่าย</p><a class="button button-red" data-detail-cta href="#lead-form">จองทดลองขับ / ขอราคา →</a>';detailHost.querySelector('[data-detail-cta]').addEventListener('click',()=>{modelSelect.value=p.name;detailDialog.close()});detailDialog.showModal()}
productGrid?.addEventListener('click',e=>{const card=e.target.closest('.product-card');if(card)showVehicle(card.dataset.id)});productGrid?.addEventListener('keydown',e=>{if((e.key==='Enter'||e.key===' ')&&e.target.matches('.product-card')){e.preventDefault();showVehicle(e.target.dataset.id)}});detailDialog?.querySelector('.dialog-close').addEventListener('click',()=>detailDialog.close());
const modelSelect=document.getElementById('leadModel');
if(modelSelect&&contentApi){modelSelect.innerHTML+=[...new Set(contentApi.read().products.map(p=>p.name))].map(n=>'<option>'+esc(n)+'</option>').join('')}
const calc=()=>{const price=Math.max(0,Number(document.getElementById('calcPrice')?.value)||0),down=Number(document.getElementById('calcDown')?.value)||0,months=Number(document.getElementById('calcTerm')?.value)||60,rate=(Number(document.getElementById('calcRate')?.value)||0)/1200,principal=price*(1-down/100),payment=rate?principal*rate/(1-Math.pow(1+rate,-months)):principal/months;document.getElementById('downLabel').textContent=down+'%';document.getElementById('monthlyPayment').textContent='฿'+Math.round(payment).toLocaleString('th-TH')};['calcPrice','calcDown','calcTerm','calcRate'].forEach(id=>document.getElementById(id)?.addEventListener('input',calc));calc();
document.getElementById('quizSubmit')?.addEventListener('click',()=>{const filter=document.getElementById('quizUse').value;const b=categoryHost?.querySelector('[data-filter="'+filter+'"]');if(b)selectCategory(b);document.getElementById('products').scrollIntoView({behavior:'smooth'});document.getElementById('quizResult').textContent=filter==='car'?'แนะนำ Urban EV — รถยนต์ไฟฟ้าสำหรับครอบครัว':'ลองดู City 160 และ E-Motion สำหรับการเดินทางในเมือง'});
document.getElementById('leadForm')?.addEventListener('submit',e=>{e.preventDefault();const payload=Object.fromEntries(new FormData(e.currentTarget));try{const key='automoto_leads_demo_v1',items=JSON.parse(localStorage.getItem(key)||'[]');items.push({...payload,source:'website',createdAt:new Date().toISOString()});localStorage.setItem(key,JSON.stringify(items));document.getElementById('leadResult').textContent='รับข้อมูลแล้ว ข้อมูลนี้ถูกบันทึกในเบราว์เซอร์เครื่องนี้เท่านั้น (ต้นแบบ)';e.currentTarget.reset()}catch{document.getElementById('leadResult').textContent='ไม่สามารถบันทึกข้อมูลได้'}});
const menuToggle=document.getElementById('menuToggle'),mainNav=document.getElementById('mainNav');
if(menuToggle&&mainNav){
 menuToggle.addEventListener('click',()=>{const open=mainNav.classList.toggle('open');menuToggle.setAttribute('aria-expanded',String(open));menuToggle.setAttribute('aria-label',open?'ปิดเมนู':'เปิดเมนู')});
 mainNav.querySelectorAll('a').forEach(link=>link.addEventListener('click',()=>{
  const target=link.dataset.filterLink&&categoryHost?.querySelector('[data-filter="'+link.dataset.filterLink+'"]');
  if(target)selectCategory(target);
  mainNav.classList.remove('open');menuToggle.setAttribute('aria-expanded','false');menuToggle.setAttribute('aria-label','เปิดเมนู');
 }));
}
function createFlake(randomY=false){
 const size=snowConfig?.size||4;
 return{x:Math.random()*innerWidth,y:randomY?Math.random()*innerHeight:-size,r:size*(.45+Math.random()*.75),speed:.45+Math.random()*1.1,drift:.2+Math.random()*.7,phase:Math.random()*Math.PI*2};
}
function resizeSnow(){
 if(!snowCanvas)return;
 const ratio=Math.min(window.devicePixelRatio||1,1.5),w=window.innerWidth,h=window.innerHeight;
 snowCanvas.width=Math.round(w*ratio);snowCanvas.height=Math.round(h*ratio);
 snowCanvas.style.width=w+'px';snowCanvas.style.height=h+'px';
 snowContext.setTransform(ratio,0,0,ratio,0,0);
}
function stopSnow(remove=true){
 if(snowFrame)cancelAnimationFrame(snowFrame);
 snowFrame=0;snowLastFrame=0;
 if(remove&&snowCanvas){snowCanvas.remove();snowCanvas=null;snowContext=null;snowFlakes=[]}
}
function drawSnow(time){
 if(!snowConfig?.enabled||document.hidden){stopSnow(false);if(snowCanvas)snowCanvas.style.display='none';return}
 if(time-snowLastFrame<1000/30){snowFrame=requestAnimationFrame(drawSnow);return}
 snowLastFrame=time;
 const w=window.innerWidth,h=window.innerHeight,s=snowConfig;
 snowContext.clearRect(0,0,w,h);snowContext.fillStyle=s.color;
 for(const f of snowFlakes){
  f.y+=s.speed*f.speed;f.x+=Math.sin(time/1200+f.phase)*f.drift;
  if(f.y>h+f.r){f.y=-f.r;f.x=Math.random()*w}
  snowContext.globalAlpha=s.opacity*(.45+(f.r/(s.size*1.2))*.4);
  snowContext.beginPath();snowContext.arc(f.x,f.y,f.r,0,Math.PI*2);snowContext.fill();
 }
 snowContext.globalAlpha=1;snowFrame=requestAnimationFrame(drawSnow);
}
function configureSnow(settings){
 snowConfig=settings||{enabled:false};
 if(!snowConfig.enabled||document.hidden){stopSnow(true);return}
 if(!snowCanvas){
  snowCanvas=document.createElement('canvas');snowCanvas.className='site-effect-layer';snowCanvas.setAttribute('aria-hidden','true');
  snowContext=snowCanvas.getContext('2d',{alpha:true});if(!snowContext){snowCanvas=null;return}
  document.body.appendChild(snowCanvas);resizeSnow();
 }
 snowCanvas.style.display='block';
 snowFlakes=Array.from({length:snowConfig.count},()=>createFlake(true));
 if(!snowFrame)snowFrame=requestAnimationFrame(drawSnow);
}
window.addEventListener('resize',resizeSnow,{passive:true});
document.addEventListener('visibilitychange',()=>{
 if(document.hidden){stopSnow(false);if(snowCanvas)snowCanvas.style.display='none'}
 else if(snowConfig?.enabled){configureSnow(snowConfig)}
});
if(contentApi){
 renderSite(contentApi.read());
 window.addEventListener('storage',event=>{if(event.key===contentApi.key)renderSite(contentApi.read())});
}
