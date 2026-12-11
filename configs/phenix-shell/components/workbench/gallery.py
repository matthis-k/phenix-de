"""Offline review index: real widget crops, exact properties, failed checks."""
import html
import json


def write_component_gallery(output, report):
    esc = lambda value: html.escape(str(value), quote=True)
    sections = []
    nav = []
    captures = report.get("captures", [])
    checks = report.get("checks", [])
    for story in report.get("catalog", []):
        sid = story["id"]
        # Match the most specific story ID, e.g. icon-button before icon.
        def belongs(name):
            matches = [s["id"] for s in report["catalog"]
                       if name == s["id"] or name.startswith(s["id"]+"-") or name.startswith(s["id"]+":")]
            return bool(matches) and max(matches,key=len) == sid
        variants = [c for c in captures if belongs(c["name"])]
        related = [c for c in checks if belongs(c["name"])]
        failures = [c for c in related if not c["passed"]]
        nav.append(f'<a href="#{esc(sid)}">{esc(story["title"])} ({len(variants)})</a>')
        cards = []
        for c in variants:
            name = c["name"]
            state_file = output / c.get("state","report.json")
            state = json.loads(state_file.read_text()) if state_file.exists() else {}
            crop = output / (name+"-widget.png")
            image = crop.name if crop.exists() else c["png"]
            properties = state.get("requested",{})
            prop_text = " · ".join(f"{key}={value}" for key,value in properties.items()
                                    if key in story["axes"] or value != story["defaults"].get(key))
            cards.append(f'<article><h3>{esc(name)}</h3><div class="preview"><a href="{esc(c["png"])}"><img src="{esc(image)}" loading="lazy" alt="{esc(name)}"></a></div>'
                         f'<p>{esc(prop_text)}</p><a href="{esc(c.get("state","report.json"))}">State JSON</a></article>')
        sections.append(f'<section id="{esc(sid)}"><h2>{esc(story["title"])} · {len(variants)} captures · {len(failures)} failed checks</h2>'
                        + ("<p class=failed>"+esc("; ".join(c["name"] for c in failures))+"</p>" if failures else "")
                        + '<div class="grid">'+"".join(cards)+"</div></section>")
    status = "PASS" if report.get("passed") else "FAIL"
    (output / "components.html").write_text(
        '<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
        '<title>Phenix component review</title><style>body{background:#1e1e2e;color:#cdd6f4;font:14px system-ui;margin:24px}'
        'a{color:#89b4fa}nav{display:flex;gap:12px;flex-wrap:wrap}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(230px,1fr));gap:12px}'
        'article{background:#181825;padding:12px;border:1px solid #45475a;border-radius:8px;min-width:0}h3{font-size:13px;overflow-wrap:anywhere}'
        '.preview{display:grid;place-items:center;min-height:100px;background:#313244;border-radius:4px;padding:8px}img{max-width:100%;height:auto}'
        'p{overflow-wrap:anywhere;color:#bac2de}.failed{color:#f38ba8}section{margin:28px 0}</style>'
        f'<h1>Native component review — {status}</h1><p>{len(captures)} captures · {len(checks)} checks · <a href="report.json">Full report</a></p>'
        '<nav>'+"".join(nav)+'</nav>'+"".join(sections),encoding="utf-8")
