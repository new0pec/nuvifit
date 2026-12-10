#!/usr/bin/env python3
"""Separa src/template.html em src/styles.css, src/app.js e um src/template.html limpo.
Cria automaticamente uma cópia de segurança em src/template.html.bak antes de alterar."""
import re
import shutil
from pathlib import Path

SRC = Path(__file__).resolve().parent
TEMPLATE = SRC / "template.html"
BACKUP = SRC / "template.html.bak"
CSS_OUT = SRC / "styles.css"
JS_OUT = SRC / "app.js"

def main() -> None:
    if not TEMPLATE.exists():
        raise SystemExit(f"Ficheiro não encontrado: {TEMPLATE}")

    html = TEMPLATE.read_text(encoding="utf-8")

    if "__INLINE_CSS__" in html and "__INLINE_JS__" in html:
        print("O template.html já foi separado anteriormente.")
        return

    style_m = re.search(r"<style>([\s\S]*?)</style>", html)
    script_m = re.search(r"<script>([\s\S]*?)</script>", html)

    if not style_m or not script_m:
        raise SystemExit("Não foi possível encontrar os blocos <style> e <script> no template.html.")

    shutil.copy2(TEMPLATE, BACKUP)

    css = style_m.group(1).strip() + "\n"
    js = script_m.group(1).strip() + "\n"

    CSS_OUT.write_text(css, encoding="utf-8")
    JS_OUT.write_text(js, encoding="utf-8")

    clean_html = html[:style_m.start()] + "<style>\n/* __INLINE_CSS__ */\n</style>" + html[style_m.end():]
    # Re-localiza o <script> após a substituição do <style>
    script_m2 = re.search(r"<script>([\s\S]*?)</script>", clean_html)
    clean_html = clean_html[:script_m2.start()] + "<script>\n/* __INLINE_JS__ */\n</script>" + clean_html[script_m2.end():]

    TEMPLATE.write_text(clean_html, encoding="utf-8")

    print(f"Backup guardado em: {BACKUP.name}")
    print(f"CSS extraído:       {CSS_OUT.name} ({len(css):,} bytes)")
    print(f"JS extraído:        {JS_OUT.name} ({len(js):,} bytes)")
    print(f"Template limpo:     {TEMPLATE.name} ({len(clean_html):,} bytes)")
    print("\nTudo pronto! Agora podes correr: python src/build.py")

if __name__ == "__main__":
    main()
