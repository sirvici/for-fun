import {writeFileSync,mkdirSync} from 'node:fs'
import {execFileSync} from 'node:child_process'
import {fileURLToPath} from 'node:url'
import {deflateSync} from 'node:zlib'
process.chdir(fileURLToPath(new URL('.',import.meta.url)))
mkdirSync('../Resources',{recursive:true})
const pixels=execFileSync('magick',['atlas.png','-depth','8','BGRA:-'],{maxBuffer:80e6})
for(let i=0;i<pixels.length;i+=4)
  for(let k=0;k<3;k++)pixels[i+k]=Math.round(pixels[i+k]*pixels[i+3]/255)
writeFileSync('../Resources/Glass.dat',deflateSync(pixels,{level:9}))
const block=(type,data)=>{
 const head=Buffer.alloc(8)
 head.write(type,0,4,'ascii')
 head.writeUInt32BE(data.length+8,4)
 return Buffer.concat([head,data])
}
const sizes={icp4:16,icp5:32,icp6:64,ic07:128,ic08:256,ic09:512,ic10:1024,ic11:32,ic12:64,ic13:256,ic14:512}
const src=execFileSync('inkscape',['icon.svg','--export-filename=-','--export-type=png','--export-width=1024'],{maxBuffer:10e6})
const icons=Object.entries(sizes).map(([name,w])=>block(name,execFileSync('magick',['png:-','-resize',String(w),'-strip','PNG32:-'],{input:src})))
writeFileSync('../Resources/SipGlass.icns',block('icns',Buffer.concat(icons)))
