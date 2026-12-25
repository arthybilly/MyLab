const $ = s=>document.querySelector(s)
const shots=[
 ['home','软件主页','从主页开始当前训练，或进入项目选择、创意工坊和设置。'],
 ['projects','内置项目','15 项训练可按类别筛选。选择预设难度，也可以自己调整目标大小和速度。'],
 ['training','六目标定位','瞄准蓝色目标并点击。命中后目标补位，空枪会扣分。'],
 ['workshop','创意工坊','在三维空间布置目标、掩体与出生点。图中是用工坊搭建的示例训练场。'],
 ['results','训练结算','每 5 秒一段，对照得分、跟枪率和脱靶次数。图中成绩为模拟训练数据。'],
 ['playback','轨迹回放','橙线代表瞄准轨迹，蓝线代表目标轨迹。回放仅在本次结算期间可用。'],
 ['settings','灵敏度设置','输入原游戏的腰射设置，估算转身一周需要的鼠标移动距离。']
]
let active=0
const viewer=$('#viewer')
function select(i){
 active=(i+shots.length)%shots.length
 const [key,name,desc]=shots[active]
 $('#shot').src='assets/'+key+'.png'
 $('#shot').alt=name+'实机截图'
 $('#explain').textContent=desc
 $('#tour .heading span').textContent='0'+(active+1)+' / 07'
 Array.from($('#tabs').children).forEach((b,j)=>b.setAttribute('aria-pressed',j===active))
 let tab=$('#tabs').children[active]
 if($('#tabs').scrollWidth>$('#tabs').clientWidth)$('#tabs').scrollLeft=tab.offsetLeft-$('#tabs').children[0].offsetLeft-30
 if(viewer.open) show()
}
shots.forEach(([,name],i)=>{
 const b=document.createElement('button')
 b.innerHTML='<span class="idx">0'+(i+1)+'</span>'+name
 b.onclick=()=>select(i)
 $('#tabs').append(b)
})
$('#prev').onclick=()=>select(active-1)
$('#next').onclick=()=>select(active+1)
function show(){
 $('dialog strong').textContent=shots[active][1]
 $('dialog img').src=$('#shot').src
 $('dialog img').alt=$('#shot').alt
 if(!viewer.open)viewer.showModal()
}
$('#enlarge').onclick=show
$('dialog button').onclick=()=>viewer.close()
viewer.onclick=e=>{if(e.target===viewer)viewer.close()}
document.addEventListener('keydown',e=>{
 if(!viewer.open&&!e.target.closest('#tour'))return
 if(e.key==='ArrowRight'||e.key==='ArrowLeft'){
  e.preventDefault()
  select(active+(e.key==='ArrowRight'?1:-1))
  if(e.target.closest('#tabs'))$('#tabs').children[active].focus()
 }
})
select(0)
const local=location.protocol==='file:'||['localhost','127.0.0.1'].includes(location.hostname)
const base=local?'../../release/':'https://github.com/arthybilly/MyLab/releases/download/v1.0/'
const variants=[
 ['Windows 安装版','中文安装向导，可选择安装位置并创建桌面快捷方式。','M3 4l8-1v8H3zm10-1 8-1v9h-8zM3 13h8v8l-8-1zm10 0h8v9l-8-1z'],
 ['Windows 免安装版','下载 MyLab.exe 后直接运行，和安装版共用本机存档。','M3 4h18v13H3zM8 21h8m-4-4v4M10 8l4 2.5-4 2.5z'],
 ['项目源码','Godot 4.8 项目、资源及构建脚本，附中文使用指南。','M7 6l-6 6 6 6m10-12 6 6-6 6M14 3l-4 18']
]
variants.forEach(([name,desc,path],i)=>{
 let f=files[i]
 $('#files').insertAdjacentHTML('beforeend','<div class="file"><svg viewBox="0 0 24 24" style="stroke-width:1.4"><path d="'+path+'"/></svg><div><h3>'+name+(!i?'<em>推荐</em>':'')+'</h3><p>'+desc+'</p></div><span class="size">'+(f.bytes/1048576).toFixed(1)+' MiB</span><a class="dl" aria-label="下载'+name+'" data-file="'+i+'"><svg><use href="#down"/></svg>下载</a></div>')
})
document.querySelectorAll('[data-file]').forEach(a=>{
 const f=files[Number(a.dataset.file)]
 if(a.dataset.file==='3' && local){
  const text=files.slice(0,3).map(item=>item.sha256+'  '+item.name+'\n').join('')
  a.href=URL.createObjectURL(new Blob([text],{type:'text/plain'}))
 }else a.href=base+f.name
 a.download=f.name
 a.title=f.name
})
// A static illustration of a tracking drill, drawn in logical coordinates.
const ctx=$('#field').getContext('2d')
ctx.scale(2,2)
function line(a,b,col,w=1){
 ctx.beginPath();ctx.moveTo(...a);ctx.lineTo(...b);ctx.strokeStyle=col;ctx.lineWidth=w;ctx.stroke()
}
function arc(x,y,r,col,w=1,a=0,b=2*Math.PI){
 ctx.beginPath();ctx.arc(x,y,r,a,b);ctx.strokeStyle=col;ctx.lineWidth=w;ctx.stroke()
}
function glow(x,y,r,col){
 const g=ctx.createRadialGradient(x,y,0,x,y,r)
 g.addColorStop(0,col);g.addColorStop(1,'transparent');ctx.fillStyle=g;ctx.fillRect(x-r,y-r,2*r,2*r)
}
const X=384,Y=258
ctx.save()
for(let i=-14;i<15;i++)line([X+i*22,365],[X+i*72,535],'#60baff26')
for(let i=0;i<10;i++){
 const h=365+8*i+1.15*i*i
 line([0,h],[720,h],'#65baff25')
}
for(let x=24;x<720;x+=28)for(let y=28;y<360;y+=28){
 ctx.fillStyle='#8aceff49';ctx.fillRect(x,y,1.35,1.35)
}
ctx.restore()
glow(X,Y,235,'#068bff4d')
arc(X,Y,189,'#78d6ff3a')
arc(X,Y,143,'#76dfff36')
for(let i=0;i<120;i++){
 let a=i*Math.PI/60
 let v=(r)=>[X+Math.cos(a)*r,Y+Math.sin(a)*r]
 line(v(191),v(i%10===0?204:196),i%10===0?'#8de9ffad':'#8de9ff46')
}
function orb(x,y,r,alpha){
 ctx.save();ctx.globalAlpha=alpha
 glow(x,y,r*2.6,'#05adff60')
 let g=ctx.createRadialGradient(x-.33*r,y-.46*r,0,x-.12*r,y-.16*r,1.22*r)
 ;[[0,'#e7ffff'],[.17,'#89ffff'],[.39,'#32e6ff'],[.63,'#0bafff'],[.82,'#0570ec'],[.91,'#0d55b4'],[1,'#20bcff']].forEach(([p,c])=>g.addColorStop(p,c))
 ctx.beginPath();ctx.arc(x,y,r,0,Math.PI*2);ctx.fillStyle=g;ctx.fill()
 arc(x,y,r,'#a9faff7a',1)
 ctx.restore()
}
ctx.beginPath();ctx.moveTo(30,373);ctx.bezierCurveTo(211,448,258,309,384,258);ctx.bezierCurveTo(506,209,605,100,710,167)
ctx.setLineDash([4,7]);ctx.strokeStyle='#73eaffb8';ctx.lineWidth=1.5;ctx.stroke();ctx.setLineDash([])
orb(125,389,19,.5);orb(260,335,33,.84);orb(589,147,26,.75);orb(X,Y,82,1)
for(let j=0;j<4;j++){
 const a=j*Math.PI/2
 arc(X,Y,108,'#c0faff',2.5,a-.23,a+.23)
 arc(X,Y,108,'#82eaff85',1.1,a+.30,a+Math.PI/2-.30)
 line([X+Math.cos(a)*95,Y+Math.sin(a)*95],[X+Math.cos(a)*132,Y+Math.sin(a)*132],'#d6feff',2.3)
}
arc(X,Y,4,'white',2)
ctx.font='12px Consolas, monospace';ctx.fillStyle='#9ce8ff'
ctx.fillText('X  +04.20',494,411);ctx.fillText('Y  +01.65',494,428)
line([476,393],[476,433],'#8adbfca1')
let mask=ctx.createRadialGradient(360,272,180,360,272,358)
mask.addColorStop(0,'#000');mask.addColorStop(1,'transparent')
ctx.globalCompositeOperation='destination-in';ctx.fillStyle=mask;ctx.fillRect(0,0,720,550)
let fade=ctx.createLinearGradient(0,0,0,550)
;[[0,'transparent'],[.15,'black'],[.8,'black'],[1,'transparent']].forEach(([p,c])=>fade.addColorStop(p,c))
ctx.fillStyle=fade;ctx.fillRect(0,0,720,550)
