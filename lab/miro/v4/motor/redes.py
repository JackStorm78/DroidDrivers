import sys,re
def clean(b):
    return "".join(ch if ch.isprintable() else "�" for ch in b.decode("utf-8","replace"))
def decode(b):
    def sub(m):
        v=m[1]
        if v.startswith(b"x"): return bytes.fromhex(v[1:].decode())
        return {b"n":b"\n", b"r":b"\r", b"t":b"\t", b"e":b"\x1b"}.get(v,v)
    return re.sub(rb'\\(x[\da-fA-F]{2}|[\\"nret])',sub,b)
wanted=sys.argv[1]
seen={}
for row in sys.stdin.buffer:
    fields=row.rstrip(b"\n").split(b"\t",3)
    if len(fields)!=4: continue
    freq,power,flags,text=fields
    try: freq,power=int(freq),int(power)
    except ValueError: continue
    band='2' if 2400<=freq<2500 else '5' if 5000<=freq<5900 else None
    if not band or wanted not in ('0', band):continue
    if not re.search(rb"\[(?:WPA2|RSN)-[^\]]*PSK",flags): continue
    ssid=decode(text)
    if not 1<=len(ssid)<=32 or not ssid.strip(b"\0 "): continue
    seen[ssid,band]=max(seen.get((ssid,band),-999),power)
for (ssid,band),level in sorted(seen.items(),key=lambda item:-item[1]):
    dots="▂▄▆█" if level>=-55 else "▂▄▆·" if level>=-67 else "▂▄··" if level>=-78 else "▂···"
    label="5 GHz  " if band=="5" else "2.4 GHz"
    print(ssid.hex()+"\t"+band+"\t"+dots+"  "+label+"  "+clean(ssid))
