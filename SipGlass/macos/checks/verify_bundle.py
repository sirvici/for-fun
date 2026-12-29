"""Validate this build's universal Mach-O structure, resources and ad hoc page seals."""
import hashlib, plistlib, sys
from pathlib import Path
from struct import unpack_from

bundle=Path(sys.argv[1])
root=bundle/"Contents"
info=(root/'Info.plist').read_bytes()
metadata=plistlib.loads(info)
assert metadata['CFBundleExecutable']=='SipGlass'
assert metadata['CFBundleLocalizations']==['en'] and metadata['CFBundleDevelopmentRegion']=='en'
assert metadata['LSMinimumSystemVersion']=='11.0' and metadata['LSUIElement']
codes=(root/'_CodeSignature/CodeResources').read_bytes()
resources=plistlib.loads(codes)['files2']
for rel in ('Resources/Glass.dat','Resources/SipGlass.icns'):
    assert resources[rel]['hash2']==hashlib.sha256((root/rel).read_bytes()).digest()
ic=(root/'Resources/SipGlass.icns').read_bytes()
assert unpack_from('>4sI',ic,0)==(b'icns',len(ic))
icon_sizes=set()
cursor=8
while cursor<len(ic):
    key,n=unpack_from('>4sI',ic,cursor)
    assert 20<n<=len(ic)-cursor and ic[cursor+8:cursor+16]==b'\x89PNG\r\n\x1a\n'
    icon_sizes.add(unpack_from('>I',ic,cursor+24)[0]);cursor+=n
assert icon_sizes=={16,32,64,128,256,512,1024}
executable=root/'MacOS/SipGlass'
assert executable.stat().st_mode&0o111
raw=executable.read_bytes()
magic,nums=unpack_from('>II',raw)
assert magic==0xcafebabe and nums==2
types=set()
for index in range(nums):
    cpu,sub,pos,size,align=unpack_from('>5I',raw,8+index*20)
    assert pos%(1<<align)==0
    data=raw[pos:pos+size]
    magic,cputype,subtype,filetype,ncmds,cmdlen,flags,_=unpack_from('<8I',data)
    assert magic==0xfeedfacf and filetype==2 and cputype==cpu and sub==subtype
    assert flags & 0x200000 and flags&1
    types.add(cpu)
    p=32;sig=None; entry=None; platform=None; libs=set()
    for _ in range(ncmds):
        c,length=unpack_from('<II',data,p)
        if c==0x1d:
            sig,span=unpack_from('<II',data,p+8)
            assert sig+span==len(data)
        elif c==0x32:
            platform,version=unpack_from('<II',data,p+8)
            assert platform==1 and version==0xb0000
        elif c==0x80000028:
            entry=unpack_from('<Q',data,p+8)[0]
        elif c==0xc:
            name_offset=unpack_from('<I',data,p+8)[0]
            dylib=data[p+name_offset:p+length].split(b'\0')[0].decode()
            assert dylib.startswith(('/System/Library/Frameworks/','/usr/lib/'))
            libs.add(dylib.split('/')[-1])
        p+=length
    assert p==32+cmdlen and 0<entry<sig and platform==1
    assert libs=={'AppKit','Foundation','CoreFoundation','CoreGraphics','libSystem.B.dylib','libobjc.A.dylib','libz.1.dylib'}
    smagic,slen,count=unpack_from('>3I',data,sig)
    assert smagic==0xfade0cc0 and slen<=span
    blob={}
    for j in range(count):
        kind,offset=unpack_from('>II',data,sig+12+j*8)
        bloblen=unpack_from('>I',data,sig+offset+4)[0]
        blob[kind]=data[sig+offset:sig+offset+bloblen]
    cd=blob[0]
    cdm,length,version,flags,hashoff,idoff,special,pages,limit,hlen,alg,_,pagepower=unpack_from('>9I4B',cd)
    assert cdm==0xfade0c02 and length==len(cd) and flags&2 and hlen==32 and alg==2 and limit==sig
    assert cd[idoff:].split(b'\0')[0].decode()==metadata['CFBundleIdentifier']
    for k,payload in ((1,info),(2,blob[2]),(3,codes)):
        start=hashoff-k*hlen
        assert cd[start:start+hlen]==hashlib.sha256(payload).digest()
    step=1<<pagepower
    assert pages==(limit+step-1)//step
    for i in range(pages):
        digest=hashlib.sha256(data[i*step:min((i+1)*step,limit)]).digest()
        start=hashoff+i*hlen
        assert cd[start:start+hlen]==digest
    print(('Intel x86_64' if cpu==0x1000007 else 'Apple Silicon arm64'),pages,'pages verified, including Info.plist and resource seals.')
assert types=={0x1000007,0x100000c}
print('Verified universal build, system libraries, deployment target, ICNS and ad hoc signature data. No Developer ID certificate or notarization.')
