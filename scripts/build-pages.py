#!/usr/bin/env python3
"""Render README.md (English) and README.ms.md (Bahasa Melayu) into a static GitHub Pages site."""

from pathlib import Path
import html
import re
import markdown

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "_site"

TEMPLATE = """<!DOCTYPE html>
<html lang="{lang}">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0" />
  <title>{title}</title>
  <style>
    :root {{
      --bg: #0b1120;
      --surface: #111827;
      --border: #1f2937;
      --text: #e5e7eb;
      --muted: #9ca3af;
      --accent: #38bdf8;
      --accent-soft: rgba(56, 189, 248, 0.14);
      --code-bg: #0f172a;
    }}
    * {{ box-sizing: border-box; }}
    body {{
      margin: 0;
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Inter, sans-serif;
      background: var(--bg);
      color: var(--text);
      line-height: 1.68;
    }}
    header.topbar {{
      position: sticky;
      top: 0;
      z-index: 20;
      backdrop-filter: blur(10px);
      background: rgba(11, 17, 32, 0.88);
      border-bottom: 1px solid var(--border);
    }}
    .topbar-inner {{
      max-width: 980px;
      margin: 0 auto;
      padding: 0.75rem 1.25rem;
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 0.75rem;
    }}
    .brand {{
      font-weight: 700;
      color: #fff;
      text-decoration: none;
      letter-spacing: -0.01em;
    }}
    nav.links {{
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 0.5rem;
    }}
    nav.links a {{
      color: var(--text);
      text-decoration: none;
      font-size: 0.9rem;
      padding: 0.35rem 0.75rem;
      border-radius: 6px;
      border: 1px solid var(--border);
      transition: border-color 0.15s, background 0.15s;
    }}
    nav.links a:hover {{
      border-color: var(--accent);
      background: var(--accent-soft);
      color: #fff;
    }}
    nav.links a.lang-active {{
      border-color: var(--accent);
      background: var(--accent-soft);
      color: var(--accent);
      font-weight: 600;
    }}
    main {{
      max-width: 980px;
      margin: 2rem auto 4rem;
      padding: 2rem 2.25rem;
      background: var(--surface);
      border: 1px solid var(--border);
      border-radius: 14px;
    }}
    @media (max-width: 640px) {{
      main {{ margin: 1rem; padding: 1.25rem; }}
    }}
    h1, h2, h3 {{ color: #f9fafb; line-height: 1.3; }}
    h1 {{ font-size: 2rem; margin-top: 0; border-bottom: 1px solid var(--border); padding-bottom: 0.6rem; }}
    h2 {{ font-size: 1.4rem; margin-top: 2.25rem; border-bottom: 1px solid var(--border); padding-bottom: 0.35rem; }}
    h3 {{ font-size: 1.1rem; margin-top: 1.5rem; color: var(--accent); }}
    a {{ color: var(--accent); text-decoration: none; }}
    a:hover {{ text-decoration: underline; }}
    hr {{ border: 0; border-top: 1px solid var(--border); margin: 1.75rem 0; }}
    table {{
      width: 100%;
      border-collapse: collapse;
      margin: 1rem 0 1.5rem;
      font-size: 0.94rem;
      display: block;
      overflow-x: auto;
    }}
    th, td {{
      padding: 0.65rem 0.85rem;
      border: 1px solid var(--border);
      text-align: left;
    }}
    th {{ background: var(--code-bg); color: #f3f4f6; }}
    code {{
      font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
      font-size: 0.88em;
      background: var(--code-bg);
      padding: 0.15rem 0.38rem;
      border-radius: 5px;
      color: #bae6fd;
    }}
    pre {{
      background: var(--code-bg);
      border: 1px solid var(--border);
      border-radius: 10px;
      padding: 1rem 1.15rem;
      overflow-x: auto;
    }}
    pre code {{
      background: transparent;
      padding: 0;
      color: #e2e8f0;
    }}
    .mermaid {{
      background: #0f172a;
      border: 1px solid var(--border);
      border-radius: 10px;
      padding: 1rem;
      margin: 1.25rem 0;
      text-align: center;
      overflow-x: auto;
    }}
    footer {{
      max-width: 980px;
      margin: 0 auto 2.5rem;
      text-align: center;
      color: var(--muted);
      font-size: 0.85rem;
    }}
  </style>
</head>
<body>
  <header class="topbar">
    <div class="topbar-inner">
      <a class="brand" href="{home_href}">DevOps Bootcamp — Final Project</a>
      <nav class="links">
        <a href="https://web.illyashakim.my" target="_blank" rel="noopener">Live App</a>
        <a href="https://monitoring.illyashakim.my" target="_blank" rel="noopener">Grafana</a>
        <a href="https://github.com/illyashakim/devops-final-project" target="_blank" rel="noopener">GitHub</a>
        <a href="{en_href}" class="{en_cls}">English</a>
        <a href="{ms_href}" class="{ms_cls}">Bahasa Melayu</a>
      </nav>
    </div>
  </header>
  <main>
    {body}
  </main>
  <footer>
    Auto-published from README.md &amp; README.ms.md via GitHub Actions &bull; illyashakim
  </footer>
  <script type="module">
    import mermaid from 'https://cdn.jsdelivr.net/npm/mermaid@11/dist/mermaid.esm.min.mjs';
    mermaid.initialize({{ startOnLoad: true, theme: 'dark' }});
  </script>
</body>
</html>
"""


def render_markdown(md_text: str, lang: str) -> str:
    # Convert README cross-links to GitHub Pages paths
    if lang == "en":
        md_text = md_text.replace("(README.ms.md)", "(./ms/)")
    else:
        md_text = md_text.replace("(README.md)", "(../)")

    # Auto-link bare https:// URLs outside markdown links/code blocks
    def autolink(text: str) -> str:
        lines = text.splitlines()
        in_fence = False
        out = []
        url_re = re.compile(r'(?<![("=])(https://[^\s<)\]`]+)')
        for line in lines:
            if line.strip().startswith("```"):
                in_fence = not in_fence
                out.append(line)
                continue
            if not in_fence:
                line = url_re.sub(r'[\1](\1)', line)
            out.append(line)
        return "\n".join(out)

    rendered = markdown.markdown(
        autolink(md_text),
        extensions=["fenced_code", "tables", "toc", "sane_lists"],
    )

    # Convert fenced ```mermaid code blocks into <div class="mermaid"> blocks
    def replace_mermaid(match: re.Match) -> str:
        diagram = html.unescape(match.group(1))
        return f'<div class="mermaid">\n{diagram}\n</div>'

    rendered = re.sub(
        r'<pre><code class="language-mermaid">(.*?)</code></pre>',
        replace_mermaid,
        rendered,
        flags=re.DOTALL,
    )
    return rendered


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / "ms").mkdir(parents=True, exist_ok=True)

    en_body = render_markdown((ROOT / "README.md").read_text(encoding="utf-8"), "en")
    ms_body = render_markdown((ROOT / "README.ms.md").read_text(encoding="utf-8"), "ms")

    (OUT / "index.html").write_text(
        TEMPLATE.format(
            lang="en",
            title="DevOps Bootcamp — Final Project (English)",
            home_href="./",
            en_href="./",
            ms_href="./ms/",
            en_cls="lang-active",
            ms_cls="",
            body=en_body,
        ),
        encoding="utf-8",
    )

    (OUT / "ms" / "index.html").write_text(
        TEMPLATE.format(
            lang="ms",
            title="Projek Akhir — DevOps Bootcamp (Bahasa Melayu)",
            home_href="../",
            en_href="../",
            ms_href="./",
            en_cls="",
            ms_cls="lang-active",
            body=ms_body,
        ),
        encoding="utf-8",
    )

    (OUT / "CNAME").write_text("docs.illyashakim.my\n", encoding="utf-8")
    (OUT / ".nojekyll").write_text("", encoding="utf-8")
    print("Built bilingual GitHub Pages site in _site/")


if __name__ == "__main__":
    main()
