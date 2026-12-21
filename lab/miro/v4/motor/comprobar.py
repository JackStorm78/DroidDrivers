"""Autoprueba local del catálogo y los archivos del USB. No usa root ni abre la radio."""
import hashlib
import re
import runpy
from pathlib import Path

root = Path(__file__).resolve().parents[1]
ns = runpy.run_path(str(root/'motor/catalogo.py'))
ids, targets, modules = (ns[n] for n in ['ids', 'targets', 'modules'])
parse = ns['parse']

def check(condition, what):
    if not condition:
        raise SystemExit("  Falló la comprobación local de "+what)
def digest(data):
    return hashlib.sha256(data).hexdigest()
def identity(key, pattern):
    v,p = key.upper().split(':')
    sub = '02' if 'isc02' in pattern else 'FF'
    return f'usb:v{v}p{p}d0200dc00dsc00dp00icFFisc{sub}ipFFin00'
def row(k,alias,drv='-',net='-',link=0,auth=1):
    return f'1-1:1.0 {k} {alias} {drv} {net} {link} {auth}'
def run():
    check(len(ids)==539 and len(targets)==14 and len(modules)==38,'las cantidades')
    check(not (ns['amb'] & ids.keys()),'los identificadores ambiguos')
    check(ids['2357:0109'][0]=='rtl8xxxu','la selección del TP-Link')
    init = (root/'modulos/inicio.bin').read_bytes()
    fw = (root/'firmware/rtlwifi/rtl8192eu_nic.bin').read_bytes()
    final = (root/'modulos/final.bin').read_bytes()
    orig = init+fw+final
    check(digest(orig)=='11c23b90e73d7d57782abf69c0c1d3305181b049a7c33d1369b322b23aa71b0a','la copia v3')
    found = set()
    for name, meta in modules.items():
        blob = orig if name=='rtl8xxxu' else (root/'modulos'/(name+'.ko')).read_bytes()
        check(digest(blob)==meta['hash'] and blob[:6]==b'\x7fELF\x02\x01' and blob[18:20]==b'\xb7\x00',name)
        for x in ('name='+name,'version='+meta['ver'],'srcversion='+meta['src']):
            check((x+'\0').encode() in blob,name+' metadatos')
        for ar in re.findall(b'alias=(usb:[^\\0]+)\\0',blob):
            alias = ar.decode('ascii')
            k = (alias[5:9]+':'+alias[10:14]).lower()
            check(k not in found and ids.get(k)==[name,alias],k)
            found.add(k)
    check(found==ids.keys(),'los alias de Linux')
    seen = {}
    for name,t in targets.items():
        done = set(t['base'])
        for n in t['order']:
            check(n not in done and set(modules[n]['deps'])<=done,n+' dependencias')
            done.add(n)
        check(t['order'][-1]==name,name)
        for slot,relpath,length,h in t['images']:
            data=(root/'firmware'/relpath).read_bytes()
            check(len(data)==length and digest(data)==h and slot not in seen,slot)
            seen[slot]=h
    check(len(seen)==26,'los firmwares')
    for k,(name,pat) in ids.items():
        t=targets[name]
        a=identity(k,pat)
        check(parse(row(k,a))[0]=='LOAD',k)
        check(parse(row(k,a,t['driver'],'wlan1'))[0]=='READY',k)
        check(parse(row(k,a,t['driver'],'eth7',1))[0]=='ACTIVE',k)
        check(parse(row(k,a,auth=0))[0]=='BLOCK',k)
        if 'icFF' in pat:
            check(parse(row(k,a.replace('icFF','ic08')))[0]=='SKIP',k)
    for k in ns['amb']:
        check(parse(row(k,identity(k,'')))[0]=='BLOCK',k)
    check(parse(row('abcd:dead',identity('abcd:dead','')))[0]=='SKIP','ID ajeno')
    check(parse(row('abcd:dead',identity('abcd:dead',''),'nativo','wlan3'))[0]=='READY','USB nativo')
    print('  539 ID USB · 14 controladores · 38 módulos · 26 firmwares')
    print('  Catálogo y dependencias verificados sin cargar módulos.')
    print('  Se requiere un dispositivo físico para probar la conexión.')
if __name__ == '__main__':
    run()
