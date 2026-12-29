// Generate the transparent layers of the Windows widget and a table of bounds.
import {writeFileSync} from 'node:fs'
import {execFileSync} from 'node:child_process'
import {fileURLToPath} from 'node:url'
process.chdir(fileURLToPath(new URL('.',import.meta.url)))
const sprites = [], defs = []
function add(name,w,h,body){sprites.push({name,w,h,body})}
function gradient(id, colors, dir='x'){
  const axis=dir==='x'?'x2="1" y2="0"':dir==='y'?'x2="0" y2="1"':'x2="0.8" y2="1"'
  defs.push(`<linearGradient id="${id}" ${axis}>`+colors.map(([p,c,o=1])=>
  `<stop offset="${p}" stop-color="#${c}" stop-opacity="${o}"/>`).join('')+'</linearGradient>')
}
function blur(id,s) {
 defs.push(`<filter id="${id}" x="-60%" y="-150%" width="220%" height="400%" color-interpolation-filters="sRGB"><feGaussianBlur stdDeviation="${s}"/></filter>`)
}
function shadow(path,shift=3,r='soft',alpha=.20) {
 return `<path transform="translate(0 ${shift})" d="${path}" fill="#0d3253" opacity="${alpha}" filter="url(#${r})"/>`
}
function round(x,y,w,h,r) {
 return `M${x+r} ${y}h${w-2*r}q${r} 0 ${r} ${r}v${h-2*r}q0 ${r} -${r} ${r}h-${w-2*r}q-${r} 0 -${r} -${r}v-${h-2*r}q0 -${r} ${r} -${r}Z`
}
blur('soft',3.1);blur('wide',4.4); blur('tiny',1.1)
gradient('glass',[[0,'7faccc',.46],[.035,'faffff',.52],[.11,'ecf9ff',.26],[.29,'f4faff',.14],[.5,'ebfaff',.16],[.72,'d9edfb',.18],[.90,'bbd8ed',.20],[.975,'ffffff',.44],[1,'6d97b2',.40]])
gradient('edge',[[0,'aecfe5',.36],[.05,'faffff',.90],[.36,'edfaff',.56],[.7,'ffffff',.46],[.97,'f1fbff',.90],[1,'90bedf',.52]])
gradient('top',[[0,'ffffff',.92],[.5,'dcf4ff',.38],[1,'ffffff',.87]])
gradient('base',[[0,'b8d5ed',.67],[.09,'ffffff',.76],[.47,'e3f3ff',.92],[.73,'b5d3e7',.82],[1,'7b9bb5',.62]],'y')
gradient('shine',[[0,'ffffff',.70],[.62,'f3fcff',.17],[1,'ffffff',.04]],'y')
gradient('shade',[[0,'9bcddd',.03],[1,'5294b8',.18]],'y')
gradient('paper',[[0,'719097',.66],[.19,'dbe5ec',.45],[.33,'ffffff',.09],[.62,'ffffff',.06],[.97,'819db5',.5],[1,'47637d',.74]])
gradient('candy',[[0,'891329'],[.21,'df203c'],[.5,'ff4b50'],[.77,'e22538'],[1,'a9102e']])
const body='M24 99 Q24 92 104 92 T184 99 L167 349 Q166.6 359 104 359 T41 349 Z'
const fluid='M29 100 L179 100 L162 342 Q161.5 348 104 348 T46 342 Z'
const stem='M-6.2 0 L-6.2 332 Q-6.2 334 0 334 T6.2 332 V0Z'
defs.push(`<clipPath id="straw"><path d="${stem}"/></clipPath>
<clipPath id="drink"><path d="${fluid}"/></clipPath>`)
let stripes=''
for(let i=-2;i<342;i+=19) stripes+=`<path d="M-7 ${i}l14 -5v10l-14 5Z" fill="url(#candy)"/>`
add('GLASS',208,376,`
<ellipse cx="104" cy="360" rx="74" ry="4.8" opacity=".21" fill="#15324c" filter="url(#wide)"/>
<ellipse cx="104" cy="358.3" rx="58" ry="2.6" opacity=".18" fill="#152743" filter="url(#tiny)"/>
<path d="${body}" stroke="#2c5f77" stroke-width="3" opacity=".14" fill="none" filter="url(#tiny)"/>
<path d="${body}" fill="url(#glass)" stroke="url(#edge)" stroke-width="1.55"/>
<path d="${fluid}" fill="url(#shade)"/>
<ellipse cx="104" cy="99" rx="80" ry="7" fill="#e1f4fe" fill-opacity=".14" stroke="url(#top)" stroke-width="1.3"/>
<ellipse cx="104" cy="99" rx="77" ry="5.2" fill="none" stroke="#62a0be" stroke-opacity=".29" stroke-width=".95"/>
<g transform="translate(47 14) rotate(-12)">
 <path d="${stem}" fill="#fffefa"/>
 <path d="${stem}" fill="url(#paper)"/>
 <g clip-path="url(#straw)">${stripes}</g>
 <path fill="white" opacity=".22" d="M-3.5 0h1.5v331h-1.5Z"/>
 <ellipse rx="6.2" ry="1.35" fill="#ff6667"/>
 <ellipse rx="5.1" ry=".83" fill="#881829"/>
</g>`)
gradient('deep',[[0,'7cebf9',.72],[.24,'2fcef8',.75],[.58,'12a9f0',.82],[.92,'0586df',.89],[1,'057acc',.9]],'y')
gradient('sides',[[0,'0080bf',.62],[.055,'8aeaff',.56],[.15,'6deaff',.16],[.36,'baf7ff',.06],[.62,'08aeee',.02],[.88,'007adc',.23],[.96,'95e5ff',.38],[1,'4cadf3',.4]])
gradient('surface',[[0,'b9fbff',.90],[.74,'3ad8ff',.90],[1,'08baed',.80]],'y')
const pearls=[[90,305,2.3],[68,257,2],[85,276,1.3],[144,316,1.2],[63,317,3.4],[70,305,1.1],[116,267,2.2],[130,292,1.1],[142,235,2],[133,247,3.1],[68,237,1],[96,328,1.2],[76,210,3.5],[61,188,1.6],[124,187,1.1],[148,208,1.8],[148,223,1.1],[104,209,2.1]]
add('WATER',208,256,`<g transform="translate(0 -100)" clip-path="url(#drink)">
<path d="${fluid}" fill="url(#deep)"/><path d="${fluid}" fill="url(#sides)"/>
<path d="M25 330 Q92 357 177 319 V363 H25Z" fill="#55d7ff" opacity=".26"/>
<path d="M20 330 Q67 310 177 350 V360 H20Z" fill="#4edaff" opacity=".22"/>
<ellipse cx="104" cy="342" rx="58" ry="5.7" fill="#89ecff" opacity=".34"/>
${pearls.map(([x,y,r])=>`<g transform="translate(${x},${y})"><circle r="${r}" fill="#defcff" fill-opacity=".21" stroke="white" stroke-opacity=".51" stroke-width=".65"/><circle cx="${-r*.3}" cy="${-r*.45}" r="${r*.26}" fill="#fff" opacity=".92"/></g>`).join('')}
</g>`)
add('SURFACE',152,18,`
<path d="M1 9 C27 1 49 4 79 3 S129 1 151 9 C135 18 24 18 1 9Z" fill="url(#surface)"/>
<path d="M1 9 C26 1 49 4 79 3 S128 1 151 9" fill="none" stroke="#74e7fc" stroke-width="1.5"/>
<path d="M1 9 C24 18 135 18 151 9" fill="none" stroke="#e2feff" stroke-opacity=".95" stroke-width="1.8"/>
<path d="M14 9 Q27 5 48 6 M121 8 Q132 7 139 9" stroke="white" stroke-linecap="round" stroke-width="1.6" fill="none" opacity=".78"/>`)
// Ice is composited above the water line and settles on the base as the timer expires.
gradient('ice',[[0,'ffffff',.82],[.24,'e8fbff',.53],[.67,'cdeaff',.34],[1,'f8feff',.46]],'d')
gradient('facet',[[0,'c7e8fa',.14],[1,'75d4ff',.26]],'y')
function cube(x,y,s,a) {
 return `<g transform="translate(${x},${y}) rotate(${a}) scale(${s})">
 <rect x="-19.5" y="-19.5" width="39" height="39" rx="8" fill="url(#ice)" stroke="#f6feff" stroke-opacity=".88" stroke-width="1.15"/>
 <rect x="-14.1" y="-14.1" width="28.2" height="28.2" rx="5.7" fill="url(#facet)" stroke="#effaff" stroke-opacity=".55" stroke-width=".9"/>
 <path d="M-14 0V-9 Q-14 -14 -8 -14 H2" stroke="white" opacity=".76" fill="none" stroke-linecap="round" stroke-width="3"/>
 <path d="M7 16 Q16 16 16 9" fill="none" stroke="white" stroke-width="1.15" opacity=".57"/>
 </g>`
}
add('ICE',120,108,cube(82,76,.96,12)+cube(32,73,1.01,-11)+cube(55,51,.87,21)+cube(91,27,.91,-13)+cube(30,27,.94,15))
add('FRONT',208,282,`<g transform="translate(0 -86)">
<path d="M24 99 C24 108.5 184 108.5 184 99" stroke="#ffffff" stroke-opacity=".93" stroke-width="2" fill="none"/>
<path d="M24 99 Q24 93.5 79 92.5 M122 92.2 Q184 93 184 99" stroke="#ffffff" stroke-opacity=".7" stroke-width="1.1" fill="none"/>
<path d="M32 109L46 111L57 334L48 333Z" fill="url(#shine)"/>
<path d="M167 111L174 109L158 333L154 334Z" fill="url(#shine)" opacity=".8"/>
<path d="M41.5 343 C54 350 154 350 166.5 343 L166 350 C165 362 43 362 42 350Z" fill="url(#base)"/>
<path d="M44 346 Q104 354.5 164 346" stroke="white" stroke-width="1.3" fill="none" opacity=".73"/>
<path d="M43 352 Q104 364 165 352" stroke="#9fbdd3" stroke-width="1" fill="none" opacity=".5"/>
<path d="M24 99L41 349 Q41 359 104 359T167 349L184 99" stroke="url(#edge)" stroke-width="1.45" fill="none"/>
<path d="M68 109L74 337 M131 110L127 338" stroke="#fff" stroke-width=".85" opacity=".18"/>
</g>`)
const ink = '#10334F', muted='#45637b', blue='#026eb5', coral='#cd3746'
gradient('porcelain',[[0,'ffffff'],[1,'f5fbff']],'y')
gradient('button',[[0,'0b92d5'],[1,'0266b3']],'d')
gradient('drop',[[0,'59e7ff'],[.48,'12b6f1'],[1,'0568d8']],'d')
gradient('alert',[[0,'ff9d73'],[1,'e82144']],'d')
gradient('success',[[0,'2ccfb7'],[1,'028d8b']],'d')
const shape='M94 10 H208 C220 10 230 20 230 32 V56 C230 68 220 78 208 78 H134 Q130 78 126 80 L99 93 Q97 94 98.3 91.7 L108.5 78 H94 C81 78 72 69 72 56 V32 C72 20 81 10 94 10Z'
add('BUBBLE',240,105,`
${shadow(shape,4,'wide',.19)}${shadow(shape,1,'tiny',.17)}
<path d="${shape}" fill="url(#porcelain)" stroke="#abc3d4" stroke-width=".8" stroke-opacity=".7"/>
<g fill="#57738c"><circle cx="206" cy="35" r="1.65"/><circle cx="212" cy="35" r="1.65"/><circle cx="218" cy="35" r="1.65"/></g>`)
function drop(g) {
 return `<path d="M0 -11 C1 -9 8.1 -1 8.1 3.3A8.1 8.1 0 1 1 -8.1 3.3C-8.1 -.7 -1.5 -9 0 -11Z" fill="url(#${g})"/>
 <path d="M-5 3.5 Q-5 6.5 -2.2 7.7" fill="none" stroke="white" stroke-width="1.65" stroke-linecap="round" opacity=".93"/>`
}
add('DROP',24,26,'<g transform="translate(12 13)">'+drop('drop')+'</g>')
add('URGENT',24,26,'<g transform="translate(12 13)">'+drop('alert')+'</g>')
add('SUCCESS',24,26,'<circle cx="12" cy="13" r="10" fill="url(#success)"/><path stroke="white" d="m7 13 3.5 3.5 6.7-7.3" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round" fill="none"/>')
add('MOON',24,26,'<path d="M19.5 15.5A10 10 0 0 1 9.5 4A9.5 9.5 0 1 0 20 15Z" fill="#547799"/>')
add('HELD',24,26,'<circle cx="12" cy="13" r="10" fill="#547799"/><path stroke="white" d="M9 9v8M15 9v8" stroke-width="2.9" stroke-linecap="round"/>')
const envelope=round(10,308,220,52,26)
const check=(x)=>`<path transform="translate(${x} 334)" d="M-6 0l4.5 4.6L6.5 -4.4" stroke="white" stroke-width="2.3" fill="none" stroke-linecap="round" stroke-linejoin="round"/>`
const panel=`${shadow(envelope,4,'wide',.27)}${shadow(envelope,1,'tiny',.23)}<path d="${envelope}" fill="url(#porcelain)" stroke="#c2d9e7" stroke-width=".85"/>`
const bigBtn=(width)=>`<rect x="16" y="314" width="${width}" height="40" rx="20" fill="url(#button)"/>${check(width<110?35:39)}`
const cog=`<g transform="translate(204 334)" stroke="#355671" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.9" fill="none">
<path d="M-2.3 -9.4H2.3L3 -7.1 5 -6 7.4 -6.4 9.8 -2.4 8 -0.9V1L9.8 2.4 7.4 6.4 5 6 3 7.1 2.3 9.4H-2.3L-3 7.1 -5 6 -7.4 6.4 -9.8 2.4 -8 1V-1L-9.8 -2.4 -7.4 -6.4 -5 -6 -3 -7.1Z"/>
<circle r="3.5"/></g>`
const clock='<g transform="translate(140,334)" stroke="#31516b" fill="none" stroke-width="1.7" stroke-linecap="round"><circle r="7.5"/><path d="M0 -4V0L3 2"/></g>'
const pause='<path d="M158.5 327v14 M166 327v14" stroke="#355671" stroke-width="4.1" stroke-linecap="round"/>'
const play='<path d="M157 326Q157 324 159 325L170 332Q173 334 170 336L159 343Q157 344 157 342Z" fill="#355671"/>'
for(const [name,content] of [['ACTIONS',bigBtn(121)+pause+cog],['RESUMING',bigBtn(121)+play+cog],['LATER',bigBtn(101)+clock],['OPTIONS',cog]]) {
 add(name,240,80,`<g transform="translate(0 -294)">${panel}${content}</g>`)
}
function label(x,y,txt,fa,size,clr,weight=700) {
 return `<text x="${x}" y="${y}" style="font-family:'${fa?'Noto Sans Arabic':'Inter'}';font-weight:${weight};font-size:${size}px;direction:${fa?'rtl':'ltr'};text-anchor:middle;fill:${clr}">${txt}</text>`
}
const words=[
 // id, en, fa, en size, fa size, colour, weight
 ['TIME','Next at','تا ساعت',12,12,muted,400],
 ['SNOOZING','Snoozed','یادآوری با تأخیر',12,12,muted,400],
 ['REMIND','Sip time','وقت آبه',18,19,coral],
 ['INVITE','Have a little water','چند جرعه آب بخور',12,13,muted,400],
 ['PAUSED','Paused','مکث',19,20,ink],
 ['SAVED','Logged','ثبت شد',19,18,ink],
 ['COUNT','Today','امروز',12,13,muted,400],
 ['UNIT','times','بار',12,13,muted,400],
 ['REST','Off duty','استراحت',17,17,ink],
 ['LOG','I drank','آب خوردم',14,14,'#ffffff'],
 ['WAIT','In 5 min','۵ دقیقه بعد',13,12.5,ink],
 ['HOURS','Work hours','ساعت کاری',15,15,ink]
]
for(const fa of [false,true]) {
 for(const [name,en,pe,n,p,c,w] of words) {
  const size=fa?p:n
  add(name+(fa?'_FA':'_EN'),152,34,label(76,17+size*(fa?.31:.36),fa?pe:en,fa,size,c,w))
 }
 for(const [name,sz,c] of [['NUM',26,ink],['RED',26,coral],['SMALL',12.5,muted]]) {
  for(let i=0;i<12;i++) {
   const digit = i===10?':':i===11?'–':String.fromCodePoint((fa?0x6f0:48)+i)
   const size=fa&&sz>20?sz+1:sz
   add(name+(fa?'_FA_':'_EN_')+i,24,38,label(12,19+size*(fa?.32:.36),digit,fa,size,c))
  }
 }
}
add('ICON',80,80,`<rect x="2" y="2" width="76" height="76" rx="20" fill="#ffffff"/><g transform="translate(40 39) scale(2.65)">${drop('drop')}</g>`)
let x=0,y=0,row=0,sheet=''
const W=864
for(const s of sprites) {
 if(x+s.w>W){y+=row+2;x=0;row=0}
 s.x=x;s.y=y
 sheet+=`<svg x="${x}" y="${y}" width="${s.w}" height="${s.h}" overflow="hidden">${s.body}</svg>\n`
 x+=s.w+2;row=Math.max(row,s.h)
}
const H=y+row, zoom=3
writeFileSync('atlas.svg',`<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}"><defs>${defs.join('\n')}</defs>\n${sheet}</svg>`)
writeFileSync('../atlas.h',`/* Generated by art/draw.mjs */\n#define ZOOM ${zoom}\n#define AW (${W}*ZOOM)\n#define AH (${H}*ZOOM)\n`+
 'enum Sprite {\n'+sprites.map(s=>'  S_'+s.name).join(',\n')+'\n};\n'+
 'static const struct Bound { int x,y,w,h; } tiles[] = {\n'+sprites.map(s=>`    {${s.x},${s.y},${s.w},${s.h}}`).join(',\n')+'\n};\n')
execFileSync('inkscape',['atlas.svg','--export-dpi='+zoom*96,'--export-filename=atlas.png'])
const ic=sprites.at(-1)
execFileSync('magick',['atlas.png','-crop',`240x240+${ic.x*zoom}+${ic.y*zoom}`,'+repage','-define','icon:auto-resize=128,64,48,32,24,16','sip.ico'])
