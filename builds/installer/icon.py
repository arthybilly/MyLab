import ctypes as c, struct, sys, pathlib
k = c.WinDLL('kernel32', use_last_error=True)
P = c.c_void_p
def bind(name, result, *args):
    f = getattr(k,name)
    f.restype, f.argtypes = result,args
    return f
mod = bind('LoadLibraryExW',P,c.c_wchar_p,P,c.c_uint)(str(pathlib.Path(sys.argv[1]).resolve()),None,2)
assert mod
groups=[]
cb = c.WINFUNCTYPE(c.c_int,P,P,P,P)(lambda m,t,n,d: groups.append(n if n<=65535 else c.wstring_at(n)) or 1)
bind('EnumResourceNamesW',c.c_int,P,P,P,P)(mod,14,cb,None)
def resource(t,n):
    key = c.cast(c.c_wchar_p(n),P) if isinstance(n,str) else n
    ref = bind('FindResourceW',P,P,P,P)(mod,key,t)
    assert ref
    size = bind('SizeofResource',c.c_uint,P,P)(mod,ref)
    data = bind('LoadResource',P,P,P)(mod,ref)
    return c.string_at(bind('LockResource',P,P)(data),size)
header = resource(14,groups[0])
count = struct.unpack_from('<H',header,4)[0]
table = bytearray(header[:6])
images = bytearray()
for i in range(count):
    entry = header[6+14*i:20+14*i]
    img = resource(3,int.from_bytes(entry[12:],'little'))
    print(entry[0] or 256,len(img))
    table.extend(entry[:8]+struct.pack('<II',len(img),6+16*count+len(images)))
    images.extend(img)
pathlib.Path(sys.argv[2]).write_bytes(table+images)

