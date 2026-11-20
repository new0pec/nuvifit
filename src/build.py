import base64
t=open('template.html').read()
for n in ['iogurte','tosta','salmao','frango','batido','aveia','lentilhas','grao','tofu','salmao_frango','salmao_tofu','salmao_semabacate','frango_salmao','frango_tofu','frango_feijao','tosta_tomate','tosta_humus','aveia_frutos','grao_abacate','grao_semazeitonas','tofu_frango','tofu_grao','salmao_frango_semabacate','tosta_humus_tomate','tofu_feijao','obbg']:
    t=t.replace(f'__IMG_{n}__','data:image/jpeg;base64,'+base64.b64encode(open(f'img/{n}.jpg','rb').read()).decode())
for n in ['abdominal','ponte','coice','flexao','superman','agachamento','lateral','afundo','prancha','polichinelos','elevacao','escaladores','remada']:
    t=t.replace(f'__GIF_{n}__','data:image/webp;base64,'+base64.b64encode(open(f'webp/{n}.webp','rb').read()).decode())
assert '__IMG_' not in t and '__GIF_' not in t
open('index.html','w').write(t);print(len(t))
# ---- versão web ligada à base de dados ----
import os
os.makedirs('site',exist_ok=True)
cfg='<script>window.BRISA_CFG={url:"https://ruacruhgxshtmwnobqbq.supabase.co",key:"sb_publishable_GtwR4cXP0Zx3TTrZndQ-mg_Ieg1rxAH"};</script>\n<script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.min.js"></script>\n<script>'
s=t.replace('<script>',cfg,1)
s=s.replace('<meta name="viewport"','<meta name="apple-mobile-web-app-capable" content="yes">\n<meta name="apple-mobile-web-app-status-bar-style" content="default">\n<meta name="apple-mobile-web-app-title" content="Brisa Fit">\n<meta name="theme-color" content="#f7f3ec">\n<link rel="apple-touch-icon" href="/apple-touch-icon.png">\n<link rel="icon" href="/favicon.svg" type="image/svg+xml">\n<link rel="icon" href="/favicon-32.png" sizes="32x32" type="image/png">\n<link rel="alternate icon" href="/favicon.ico">\n<link rel="manifest" href="/manifest.json">\n<meta name="viewport"',1)
open('site/index.html','w').write(s);print('site',len(s))
