import base64
t=open('template.html').read()
for n in ['ceia_iogurte','ceia_quark','ceia_cacau','grao_bowl','risotto','frango_quinoa','almondegas','vaca_bowl','porco_bdoce','salmao_selv','bacalhau_bras','pescada_cuscuz','atum_pesto','papas','tosta_ovo','iog_kiwi','panquecas','pao_queijo','batido_morango','iogurte','tosta','salmao','frango','batido','aveia','lentilhas','grao','tofu','salmao_frango','salmao_tofu','salmao_semabacate','frango_salmao','frango_tofu','frango_feijao','tosta_tomate','tosta_humus','aveia_frutos','grao_abacate','grao_semazeitonas','tofu_frango','tofu_grao','salmao_frango_semabacate','tosta_humus_tomate','tofu_feijao','obbg']:
    t=t.replace(f'__IMG_{n}__','data:image/jpeg;base64,'+base64.b64encode(open(f'img/{n}.jpg','rb').read()).decode())
assert '__IMG_' not in t
open('index.html','w').write(t);print(len(t))
# ---- versão web ligada à base de dados ----
import os
os.makedirs('site',exist_ok=True)
cfg='<script>window.va=window.va||function(){(window.vaq=window.vaq||[]).push(arguments)};</script>\n<script defer src="/_vercel/insights/script.js"></script>\n<script>window.NUVIFIT_CFG={url:"https://ruacruhgxshtmwnobqbq.supabase.co",key:"sb_publishable_GtwR4cXP0Zx3TTrZndQ-mg_Ieg1rxAH"};</script>\n<script src="/vendor/supabase-js-2.45.4/supabase.js"></script>\n<script>'
M='https://ruacruhgxshtmwnobqbq.supabase.co/storage/v1/object/public/media/v1/'
t2=open('template.html').read()
import re as _re
LOCAL_IMG={'ceia_iogurte','ceia_quark','ceia_cacau','grao_bowl','risotto','frango_quinoa','almondegas','vaca_bowl','porco_bdoce','salmao_selv','bacalhau_bras','pescada_cuscuz','atum_pesto','papas','tosta_ovo','iog_kiwi','panquecas','pao_queijo','batido_morango'}
t2=_re.sub(r'__IMG_([a-z_]+)__',lambda m:('/img/'+m.group(1)+'.jpg') if m.group(1) in LOCAL_IMG else M+'img/'+m.group(1)+'.jpg',t2)
s=t2.replace('<script>',cfg,1)
s=s.replace('<meta name="viewport"','<meta name="apple-mobile-web-app-capable" content="yes">\n<meta name="apple-mobile-web-app-status-bar-style" content="default">\n<meta name="apple-mobile-web-app-title" content="nuvifit">\n<meta name="theme-color" content="#f7f3ec">\n<link rel="apple-touch-icon" href="/apple-touch-icon.png?v=2">\n<link rel="icon" href="/favicon.svg?v=2" type="image/svg+xml">\n<link rel="icon" href="/favicon-32.png?v=2" sizes="32x32" type="image/png">\n<link rel="alternate icon" href="/favicon.ico?v=2">\n<link rel="manifest" href="/manifest.json?v=2">\n<meta name="viewport"',1)
# ---- Content-Security-Policy com hashes dos scripts inline ----
import hashlib
hs=[]
for m in _re.finditer(r'<script>(.*?)</script>',s,_re.S):
    hs.append("'sha256-"+base64.b64encode(hashlib.sha256(m.group(1).encode()).digest()).decode()+"'")
SB='https://ruacruhgxshtmwnobqbq.supabase.co'
csp=("default-src 'self'; script-src 'self' "+" ".join(hs)+"; style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; "
     "font-src 'self' data: https://fonts.gstatic.com; img-src 'self' data: blob: "+SB+"; media-src 'self' blob: "+SB+"; "
     "connect-src 'self' "+SB+" wss://ruacruhgxshtmwnobqbq.supabase.co; worker-src 'self'; manifest-src 'self'; "
     "object-src 'none'; base-uri 'none'; form-action 'self'")
s=s.replace('<meta charset="utf-8">','<meta charset="utf-8">\n<meta http-equiv="Content-Security-Policy" content="'+csp+'">',1)
assert 'Content-Security-Policy' in s
open('site/index.html','w').write(s);print('site',len(s),len(hs),'inline scripts')
