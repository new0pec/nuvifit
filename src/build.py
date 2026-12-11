#!/usr/bin/env python3
import argparse
import base64
import hashlib
import re
from pathlib import Path

SRC = Path(__file__).resolve().parent
ROOT = SRC.parent

SB = "https://ruacruhgxshtmwnobqbq.supabase.co"

# Sentry (monitorização de erros). O DSN é público por natureza: só permite enviar eventos.
SENTRY_DSN = "https://767ed989d715fbad17d09983076b4855@o4512585590702080.ingest.de.sentry.io/4512585613181008"
SENTRY_INGEST = "https://o4512585590702080.ingest.de.sentry.io"
SENTRY_SDK = "/vendor/sentry-11.27.0/bundle.tracing.min.js"
SENTRY_INIT = (
    "(function(){if(!window.Sentry)return;var h=location.hostname;Sentry.init({"
    f'dsn:"{SENTRY_DSN}",'
    'release:"nuvifit@__SENTRY_RELEASE__",'
    'environment:/(^|\\.)nuvifit\\.app$/.test(h)?"production":(h==="localhost"||h==="127.0.0.1")?"local":"preview",'
    "sendDefaultPii:false,"
    "integrations:[Sentry.browserTracingIntegration()],"
    "tracesSampleRate:0.2,"
    # Sem cabeçalhos de tracing para o Supabase: o CORS de lá é restrito e os pedidos falhariam.
    "tracePropagationTargets:[]"
    "})})()"
)
MEDIA_BASE = f"{SB}/storage/v1/object/public/media/v1/"

ALL_IMGS = [
    "ceia_iogurte", "ceia_quark", "ceia_cacau", "grao_bowl", "risotto",
    "frango_quinoa", "almondegas", "vaca_bowl", "porco_bdoce", "salmao_selv",
    "bacalhau_bras", "pescada_cuscuz", "atum_pesto", "papas", "tosta_ovo",
    "iog_kiwi", "panquecas", "pao_queijo", "batido_morango", "iogurte",
    "tosta", "salmao", "frango", "batido", "aveia", "lentilhas", "grao",
    "tofu", "salmao_frango", "salmao_tofu", "salmao_semabacate",
    "frango_salmao", "frango_tofu", "frango_feijao", "tosta_tomate",
    "tosta_humus", "aveia_frutos", "grao_abacate", "grao_semazeitonas",
    "tofu_frango", "tofu_grao", "salmao_frango_semabacate",
    "tosta_humus_tomate", "tofu_feijao", "obbg",
]

LOCAL_IMG = {
    "ceia_iogurte", "ceia_quark", "ceia_cacau", "grao_bowl", "risotto",
    "frango_quinoa", "almondegas", "vaca_bowl", "porco_bdoce", "salmao_selv",
    "bacalhau_bras", "pescada_cuscuz", "atum_pesto", "papas", "tosta_ovo",
    "iog_kiwi", "panquecas", "pao_queijo", "batido_morango",
}

CFG = (
    f'<script src="{SENTRY_SDK}"></script>\n'
    f"<script>{SENTRY_INIT}</script>\n"
    '<script>window.va=window.va||function(){(window.vaq=window.vaq||[]).push(arguments)};</script>\n'
    '<script defer src="/_vercel/insights/script.js"></script>\n'
    f'<script>window.NUVIFIT_CFG={{url:"{SB}",key:"sb_publishable_GtwR4cXP0Zx3TTrZndQ-mg_Ieg1rxAH"}};</script>\n'
    '<script src="/vendor/supabase-js-2.45.4/supabase.js"></script>\n'
    "<script>"
)

PWA_META = (
    '<meta name="apple-mobile-web-app-capable" content="yes">\n'
    '<meta name="apple-mobile-web-app-status-bar-style" content="default">\n'
    '<meta name="apple-mobile-web-app-title" content="nuvifit">\n'
    '<meta name="theme-color" content="#f7f3ec">\n'
    '<link rel="apple-touch-icon" href="/apple-touch-icon.png?v=2">\n'
    '<link rel="icon" href="/favicon.svg?v=2" type="image/svg+xml">\n'
    '<link rel="icon" href="/favicon-32.png?v=2" sizes="32x32" type="image/png">\n'
    '<link rel="alternate icon" href="/favicon.ico?v=2">\n'
    '<link rel="manifest" href="/manifest.json?v=2">\n'
    '<meta name="viewport"'
)


def load_assembled_template() -> str:
    html = (SRC / "template.html").read_text(encoding="utf-8")
    css_path = SRC / "styles.css"
    js_path = SRC / "app.js"
    if "/* __INLINE_CSS__ */" in html and css_path.exists():
        html = html.replace("/* __INLINE_CSS__ */", css_path.read_text(encoding="utf-8").strip(), 1)
    if "/* __INLINE_JS__ */" in html and js_path.exists():
        html = html.replace("/* __INLINE_JS__ */", js_path.read_text(encoding="utf-8").strip(), 1)
    return html


def build_web(template: str) -> None:
    s = re.sub(
        r"__IMG_([a-z_]+)__",
        lambda m: f"/img/{m.group(1)}.jpg" if m.group(1) in LOCAL_IMG else f"{MEDIA_BASE}img/{m.group(1)}.jpg",
        template,
    )
    assert "__IMG_" not in s, "Existem placeholders __IMG_ por substituir!"

    release = hashlib.sha256(template.encode()).hexdigest()[:12]
    s = s.replace("<script>", CFG.replace("__SENTRY_RELEASE__", release), 1)
    s = s.replace('<meta name="viewport"', PWA_META, 1)

    hashes = [
        "'sha256-" + base64.b64encode(hashlib.sha256(m.group(1).encode()).digest()).decode() + "'"
        for m in re.finditer(r"<script>(.*?)</script>", s, re.S)
    ]
    csp = (
        "default-src 'self'; "
        f"script-src 'self' {' '.join(hashes)}; "
        "style-src 'self' 'unsafe-inline' https://fonts.googleapis.com; "
        "font-src 'self' data: https://fonts.gstatic.com; "
        f"img-src 'self' data: blob: {SB}; "
        f"media-src 'self' blob: {SB}; "
        f"connect-src 'self' {SB} wss://ruacruhgxshtmwnobqbq.supabase.co {SENTRY_INGEST}; "
        "worker-src 'self'; manifest-src 'self'; "
        "object-src 'none'; base-uri 'none'; form-action 'self'"
    )
    s = s.replace(
        '<meta charset="utf-8">',
        f'<meta charset="utf-8">\n<meta http-equiv="Content-Security-Policy" content="{csp}">',
        1,
    )
    assert "Content-Security-Policy" in s

    out = ROOT / "index.html"
    out.write_text(s, encoding="utf-8")
    print(f"[web] {out} ({len(s):,} bytes, {len(hashes)} inline scripts)")


def build_offline(template: str) -> None:
    t = template
    for n in ALL_IMGS:
        img_path = SRC / "img" / f"{n}.jpg"
        if not img_path.exists():
            img_path = ROOT / "img" / f"{n}.jpg"
        b64 = base64.b64encode(img_path.read_bytes()).decode()
        t = t.replace(f"__IMG_{n}__", f"data:image/jpeg;base64,{b64}")
    assert "__IMG_" not in t, "Existem placeholders __IMG_ por substituir!"

    out = SRC / "index-offline.html"
    out.write_text(t, encoding="utf-8")
    print(f"[offline] {out} ({len(t):,} bytes)")


def main() -> None:
    parser = argparse.ArgumentParser(description="Build da aplicação nuvifit")
    parser.add_argument("--offline", action="store_true", help="Gera também a versão standalone com imagens em Base64")
    args = parser.parse_args()

    template = load_assembled_template()
    build_web(template)
    if args.offline:
        build_offline(template)


if __name__ == "__main__":
    main()
