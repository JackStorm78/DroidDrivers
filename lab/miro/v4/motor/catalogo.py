# Antena · identificación local. Nunca elige un controlador por el nombre comercial.
import sys,re,json,fnmatch
from pathlib import Path
db=json.loads(Path(__file__).with_suffix('.json').read_text())
ids=db['ids']; targets=db['targets']; modules=db['modules']
amb={'7392:b711','148f:760a','0471:2126','050d:7050','13b1:0043'}
def err(s):
    print("  "+s,file=sys.stderr);raise SystemExit(1)
def parse(row):
    fields=row.strip().split()
    if len(fields)!=7:return None
    path,k,alias,drv,net,link,auth=fields
    pats=(r'[0-9]+-[0-9]+(?:\.[0-9]+)*:[0-9]+\.[0-9]+',r'[0-9a-f]{4}:[0-9a-f]{4}',r'usb:[A-Za-z0-9]+',r'[A-Za-z0-9_.-]+',r'-|MULTI|wlan[0-9]+|wlx[0-9a-fA-F]+|wlp[0-9a-zA-Z]+|eth[0-9]+','[01]','[01]')
    if not all(re.fullmatch(p,f) for p,f in zip(pats,fields)):return None
    if not re.fullmatch(r'usb:v[0-9a-fA-F]{4}p[0-9a-fA-F]{4}d[0-9a-fA-F]{4}dc[0-9a-fA-F]{2}dsc[0-9a-fA-F]{2}dp[0-9a-fA-F]{2}ic[0-9a-fA-F]{2}isc[0-9a-fA-F]{2}ip[0-9a-fA-F]{2}in[0-9a-fA-F]{2}',alias):return None
    if (alias[5:9]+':'+alias[10:14]).lower()!=k:return None
    module,pattern=ids.get(k,('',''))
    match=module and fnmatch.fnmatchcase(alias.lower(),pattern.lower())
    if auth!='1':return ('BLOCK',fields,'USB sin autorización de Android')
    if net=='MULTI':return ('BLOCK',fields,'Más de una interfaz inalámbrica')
    if net!='-' and drv!='-':
        if link=='1' or net.startswith('eth'):mode='ACTIVE'
        else:mode='READY'
        label=targets[module]['label'] if match and targets[module]['driver']==drv else 'USB con controlador del sistema'
        return mode,fields,label
    if k in amb:return ('BLOCK',fields,'Identificador ambiguo, sin carga automática')
    if not match:return ('SKIP',fields,'Sin coincidencia en el catálogo')
    if drv!='-':return ('BOUND',fields,'Controlador enlazado, esperando interfaz')
    return ('LOAD',fields,targets[module]['label'])
def candidates(rows):
    items=[v for row in rows if (v:=parse(row))]
    candidates=[v for v in items if v[0] in ('READY','ACTIVE','BOUND','LOAD')]
    return items,candidates
def plan(k):
    t=targets[ids[k][0]]
    print('driver',t['driver'],ids[k][1])
    for n in t['base']: print('base',n)
    for n in t['order']:
        m=modules[n]
        print('ko',n,m['ver'],m['src'],m['hash'])
        if n=='antena_fw':
            for key,path,size,h in t['images']: print('fw',key,path,size,h)
    print('end',t['driver'])
def main():
    cmd=sys.argv[1]
    if cmd=='lista':
        q=sys.argv[2].lower() if len(sys.argv)>2 else ''
        found=0
        for k,(m,_) in ids.items():
            t=targets[m]
            text=f"{k}   {t['driver']:14s}   {t['label']}"
            if q in text.lower() or q in m.lower():
                print(text);found+=1
        if not found:print('  Sin coincidencias. Usa antena detectar para revisar el USB.')
        return
    if cmd=='plan':return plan(sys.argv[2])
    items,chosen=candidates(sys.stdin)
    if cmd=='detectar':
        for mode,(path,k,alias,drv,net,link,auth),label in items:
            print(f'  {k}   {label}\n  Puerto {path}  ·  controlador {drv}  ·  interfaz {net}')
            if mode=='LOAD':
                target=targets[ids[k][0]]['driver']
                print('  Disponible para cargar · '+target+(' · v3' if k=='2357:0109' else ' · experimental'))
            elif mode=='READY':print('  Interfaz inalámbrica disponible.')
            elif mode=='ACTIVE':print('  Interfaz en uso o reservada.')
            if k=='2357:0109':
                print('  Tu TP-Link funciona en 2.4 GHz.')
        if not items:print('  Sin dispositivos USB externos visibles.')
        return
    if len(chosen)>1:err('Hay más de un candidato USB. Deja conectado un solo adaptador Wi-Fi.')
    if not chosen:
        if not items:print('WAIT');return
        for mode,fields,label in items:print('  '+fields[1]+'  '+label,file=sys.stderr)
        err('No se encontró una interfaz Wi-Fi USB compatible. No se cambió nada.')
    mode,(path,k,alias,drv,net,link,auth),label=chosen[0]
    if mode=='READY' and net=='wlan0':err('Se conserva wlan0 por precaución. Activa el Wi-Fi interno y reconecta el USB.')
    print(mode,path,k,drv,net,label)
if __name__=='__main__':main()
