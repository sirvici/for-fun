"""Check the shipped executable and its English settings dialog. Requires pefile."""
from pathlib import Path
from struct import unpack_from
import sys
import xml.etree.ElementTree as XML
import pefile

root = Path(__file__).resolve().parent.parent
pe = pefile.PE(sys.argv[1] if len(sys.argv)>1 else str(root/'build'/'SipGlass.exe'))
assert pe.FILE_HEADER.Machine == 0x8664 and pe.OPTIONAL_HEADER.Subsystem == 2
assert not pe.get_warnings(), pe.get_warnings()
winlibs = {'user32.dll','kernel32.dll','ole32.dll','comctl32.dll','gdi32.dll','shell32.dll'}
for mod in pe.DIRECTORY_ENTRY_IMPORT:
    name = mod.dll.decode().lower()
    assert name in winlibs or name.startswith("api-ms-win-crt-"), name
res = {}
for typ in pe.DIRECTORY_ENTRY_RESOURCE.entries:
    for ent in typ.directory.entries:
        info = ent.directory.entries[0].data.struct
        res[typ.id,ent.id] = pe.get_data(info.OffsetToData,info.Size)
assert res[10,102] == (root/'art'/'atlas.png').read_bytes()
assert res[24,1] == (root/'windows.manifest').read_bytes()
assert XML.fromstring(res[24,1]).find(".//{*}requestedExecutionLevel").get('level') == 'asInvoker'
assert len([typ for typ,i in res if typ==3])==6 and (14,101) in res
def parse_dlg(data):
    off = 0
    def read(spec):
        nonlocal off
        from struct import calcsize
        x = unpack_from('<'+spec,data,off)
        off+=calcsize('<'+spec)
        return x
    def item():
        start=off
        if read("H")[0]==65535:return read("H")[0]
        if start+2==off and data[start:start+2]==bytes(2):return ""
        while read("H")[0]:pass
        return data[start:off-2].decode('utf-16le')
    version,signature,_,_,style,count,_,_,width,height=read("HHIIIHhhhh")
    assert version==1 and signature==65535 and count==20
    item();item();title=item()
    assert title=="SipGlass Settings"
    if style&64:
        read("HHBB");item()
    items={}
    for _ in range(count):
        off = (off+3)&~3
        _,ex,st,x,y,w,h,n=read("IIIhhhhI")
        kind=item();text=item()
        assert read("H")[0]==0
        assert n not in items and x>=0 and y>=0 and x+w<=width and y+h<=height
        if n in [502,503,510,511,512,513,514,515,516]:assert kind==128 and st&15==3
        if n in [501,504,505]:assert kind==129
        items[n]=text
    assert all(i in items for i in [1,2,501,502,503,504,505,506,507,508,*range(510,517)])
    return items
assert {key for key in res if key[0]==5}=={(5,201)}
items=parse_dlg(res[5,201])
assert items[1]=='Save' and items[2]=='Cancel'
assert items[503]=='Only remind me during work hours'
assert [items[i] for i in range(510,517)]==['Sun','Mon','Tue','Wed','Thu','Fri','Sat']
print('Passed: x64 Windows GUI, imports, atlas, manifest, icons and one English settings dialog with 20 controls.')
