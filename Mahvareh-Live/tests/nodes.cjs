const fs=require('fs'),{XmlDocument}=require('xmldoc')
const xml=n=>new XmlDocument(fs.readFileSync('roku/components/'+n+'.xml','utf8')).childNamed('children')
let order=[]
function scan(group,dx=0,dy=0,prefix='',out={}){
 for(const l of group.children.filter(c=>c.attr)){
  const a=l.attr, type=l.name, id=a.id.toLowerCase()
  if(type==='Group'){
   if(a.id==='guide')scan(l,0,0,'',out)
   out[id]={visible:a.visible!=='false'}
   continue
  }
  if(type==='Timer'){out[id]={control:'stop'};continue}
  const [sx,sy]=JSON.parse(a.translation||'[0,0]'),x=sx+dx,y=sy+dy
  if(type==='StationTile'){
    out[id]=scan(xml('StationTile'),x,y,id+'.')
    out[id].visible=true
    continue
  }
  order.push(prefix+id)
  const n={x,y,w:+a.width,h:+a.height,visible:a.visible!=='false',type,text:a.text||'',uri:a.uri||'',color:a.color||'',align:a.horizAlign||'left'}
  if(type==='Label'){
   const f=l.childNamed('Font').attr
   n.font=f.uri.includes('Bold')?700:400
   n.size=+f.size
  }
  out[id]=n
 }
 return out
}
let layout=scan(xml('ChannelScene'))
for(const key of ['audioart','dialtitle','dialkind','playingdot','station','playermode','playerkeys','playernote','black','playerholder'])layout[key]={}
fs.writeFileSync('checks/nodes.json',JSON.stringify(layout))
fs.writeFileSync('checks/order.json',JSON.stringify(order))
