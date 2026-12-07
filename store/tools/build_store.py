"""Builds App Store screenshots (1320x2868) and the promo image for One Word at a Time.

Usage: python3 build_store.py <canvas-source-dir> <out-dir> [captures-dir]

If captures-dir contains 01.png ... 07.png (real screenshots from the app, any iPhone size),
those are placed in the phone instead of the design renders. Missing numbers fall back to renders.
Needs: playwright (python) + Chrome, fonts/Fraunces.ttf and fonts/Fraunces-Italic.ttf beside this script.
"""
import os, re, sys, pathlib
from playwright.sync_api import sync_playwright

HERE = pathlib.Path(__file__).resolve().parent
SRC, OUT = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
CAP = pathlib.Path(sys.argv[3]) if len(sys.argv) > 3 else None
OUT.mkdir(parents=True, exist_ok=True)

FONTS = f"""
@font-face{{font-family:Fraunces;font-style:normal;font-weight:100 900;src:url('{(HERE / 'fonts' / 'Fraunces.ttf').as_uri()}')}}
@font-face{{font-family:Fraunces;font-style:italic;font-weight:100 900;src:url('{(HERE / 'fonts' / 'Fraunces-Italic.ttf').as_uri()}')}}
"""

def screen(name, panel=None):
    """Returns (css, html) of a canvas board as a static 390x844 screen."""
    s = (SRC / f"{name}.dc.html").read_text(encoding="utf-8")
    css = re.search(r"<style>(.*?)</style>", s, re.S).group(1)
    body = re.search(r"</helmet>(.*?)</x-dc>", s, re.S).group(1)
    if name == "AddText":
        text = ("Attention is the rarest thing we give each other, and the first thing we spend without noticing.\n\n"
                "A page asks for all of it at once. A single word asks for almost nothing — only that you meet it, "
                "and then the next one, and then the next.")
        body = re.sub(r"<sc-if.*?</sc-if>", "", body, flags=re.S)
        body = body.replace('value="{{text}}"', "").replace("></textarea>", f">{text}</textarea>")
        body = body.replace("{{count}}", "227").replace("{{pct}}", "6").replace("{{barColor}}", "#85CED1")
        body = body.replace("defaultValue=", "value=")
    if name == "Themes":
        panels = re.findall(r'(<div style="width: 390px; height: 844px; border-radius: 44px;.*?)\n\n', body + "\n\n", re.S)
        body = panels[panel]
        body = re.sub(r'<div style="position: absolute; left: 24px; top: 60px;[^>]*>[^<]*</div>', "", body, count=1)
        body = body.replace("border-radius: 44px; ", "", 1)
        body = re.sub(r"</div>\s*$", "", body.strip()) if body.count("<div") < body.count("</div>") else body
    body = re.sub(r'\son[A-Z]\w+="\{\{[^}]*\}\}"', "", body)
    return css, body

def phone(css, inner, scale, bezel):
    w, h = round(390 * scale), round(844 * scale)
    b = round(5.5 * scale)
    return css, f"""<div style="width:{w + 2 * b}px;height:{h + 2 * b}px;border-radius:{round(49 * scale)}px;background:{bezel};padding:{b}px;box-sizing:border-box;box-shadow:0 60px 120px rgba(8,40,48,.28)">
<div style="width:{w}px;height:{h}px;border-radius:{round(44 * scale)}px;overflow:hidden;position:relative">{inner}</div></div>"""

def rendered(name, scale, panel=None):
    css, body = screen(name, panel)
    return css, f'<div style="width:390px;height:844px;transform:scale({scale});transform-origin:0 0">{body}</div>'

def capture(path):
    return "", f'<img src="{path.resolve().as_uri()}" style="width:100%;height:100%;object-fit:cover;display:block">'

# number, board, theme panel, headline, italic part, subline, background, text colour, bezel
SHOTS = [
    (1, "ReaderPlaying", None, "Read one word", "at a time.", "A calmer way to get lost in a text.", "#85CED1", "#082830", "#082830"),
    (2, "ReaderPlaying", None, "Listen, and", "read along.", "Human narration, synced word by word.", "#082830", "#F3FBFB", "#14505A"),
    (3, "Completion", None, "What was it", "about?", "A short, private quiz after each piece.", "#BFE6E8", "#082830", "#082830"),
    (4, "Category", None, "Fables, myths,", "mysteries.", "Original stories and sonnets, read offline.", "#F3FBFB", "#082830", "#082830"),
    (5, "ReaderGroup", None, "One word, or", "up to five.", "Swipe up for more, down for fewer.", "#85CED1", "#082830", "#082830"),
    (6, "ReaderSpeed", None, "Set", "your pace.", "From 100 to 900 words per minute.", "#082830", "#F3FBFB", "#14505A"),
    (7, "AddText", None, "Bring your", "own words.", "Paste or import up to 20,000 characters.", "#F3FBFB", "#082830", "#082830"),
    (8, "Themes", 1, "Light, dark", "or sepia.", "Three themes and three text sizes.", "#06191E", "#F3FBFB", "#14505A"),
    (9, "Completion", None, "The end.", "For now.", "No account. No ads. No tracking.", "#BFE6E8", "#082830", "#082830"),
]

SLUGS = {1: "reader", 2: "listen", 3: "quiz", 4: "genre", 5: "words", 6: "pace", 7: "addtext", 8: "dark", 9: "completion"}

def page_html(w, h, bg, css, content):
    return f"""<!doctype html><html><head><meta charset="utf-8"><style>{FONTS}{css}
html,body{{margin:0;width:{w}px;height:{h}px;overflow:hidden;background:{bg};font-family:Inter,sans-serif}}</style></head><body>{content}</body></html>"""

def shot_html(n, board, panel, h1, em, sub, bg, fg, bezel):
    cap = CAP / f"{n:02d}.png" if CAP else None
    if CAP and not cap.exists():
        sys.exit(f"missing capture {cap}")
    css, inner = capture(cap) if cap else rendered(board, 2.6, panel)
    css, ph = phone(css, inner, 2.6, bezel)
    return page_html(1320, 2868, bg, css, f"""
<div style="position:absolute;left:0;right:0;top:150px;text-align:center;color:{fg}">
<div style="font-family:Fraunces,serif;font-weight:400;font-size:136px;line-height:132px;letter-spacing:-0.03em">{h1}<br><em style="font-weight:500">{em}</em></div>
<div style="margin-top:40px;font-size:46px;line-height:58px;font-weight:500;opacity:.92">{sub}</div></div>
<div style="position:absolute;left:{(1320 - 1057) // 2}px;top:610px">{ph}</div>""")

def promo_html():
    css, inner = rendered("ReaderPlaying", 1.5)
    css, ph = phone(css, inner, 1.5, "#082830")
    icon = (HERE / "icon" / "AppIcon-light.svg").read_text(encoding="utf-8")
    return page_html(1920, 1080, "#85CED1", css, f"""
<div style="position:absolute;left:140px;top:210px;width:980px;color:#082830">
<div style="width:176px;height:176px;border-radius:40px;overflow:hidden;box-shadow:0 24px 48px rgba(8,40,48,.25)">{icon.replace('width="1024" height="1024"', 'width="176" height="176" style="display:block"', 1)}</div>
<div style="margin-top:56px;font-family:Fraunces,serif;font-weight:400;font-size:124px;line-height:118px;letter-spacing:-0.03em">One Word<br>at a <em style="font-weight:500">Time</em></div>
<div style="margin-top:36px;font-size:40px;line-height:54px;font-weight:500">Read anything. At your own pace.<br>One word at a time.</div></div>
<div style="position:absolute;left:1210px;top:120px">{ph}</div>""")

with sync_playwright() as p:
    chrome = os.environ.get("CHROME_PATH")
    br = p.chromium.launch(executable_path=chrome or None, args=["--no-sandbox", "--allow-file-access-from-files"])
    for s in SHOTS:
        pg = br.new_page(viewport={"width": 1320, "height": 2868})
        f = OUT / f"_shot{s[0]}.html"; f.write_text(shot_html(*s), encoding="utf-8")
        pg.goto(f.resolve().as_uri()); pg.wait_for_timeout(2600)
        name = f"{s[0]:02d}-{SLUGS[s[0]]}.png"
        pg.screenshot(path=str(OUT / name), omit_background=False); pg.close(); f.unlink(); print(name)
    if os.environ.get("PROMO") == "1":
        pg = br.new_page(viewport={"width": 1920, "height": 1080})
        f = OUT / "_promo.html"; f.write_text(promo_html(), encoding="utf-8")
        pg.goto(f.resolve().as_uri()); pg.wait_for_timeout(2600)
        pg.screenshot(path=str(OUT / "promo-1920x1080.png")); pg.close(); f.unlink()
    br.close()
