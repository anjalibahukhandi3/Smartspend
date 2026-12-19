"""Wrap marked's HTML fragment with print styling and replace Mermaid blocks with SVG."""

from pathlib import Path
import re

ROOT = Path(__file__).resolve().parent.parent
source = ROOT / "PROJECT_REPORT.html"
target = ROOT / "PROJECT_REPORT.html"
fragment = source.read_text(encoding="utf-8")

screen_flow = r'''<svg class="diagram" viewBox="0 0 950 730" role="img" aria-label="SpendSmart screen flow">
<defs><marker id="arrow" markerWidth="10" markerHeight="10" refX="8" refY="3" orient="auto"><path d="M0,0 L0,6 L9,3 z" fill="#667085"/></marker></defs>
<style>.n{fill:#fff;stroke:#9aa7bd;stroke-width:2}.a{fill:#eaf5ff;stroke:#58a9db}.g{fill:#e9f8f2;stroke:#50aa83}.t{font:600 17px Arial,sans-serif;fill:#172b4d;text-anchor:middle}.s{font:14px Arial,sans-serif;fill:#475467;text-anchor:middle}.l{stroke:#667085;stroke-width:2;fill:none;marker-end:url(#arrow)}</style>
<rect class="a" x="365" y="18" width="220" height="52" rx="14"/><text class="t" x="475" y="51">Splash</text>
<path class="l" d="M475 70v24"/><rect class="n" x="325" y="94" width="300" height="58" rx="14"/><text class="t" x="475" y="119">Sign in / restore session</text><text class="s" x="475" y="140">Existing account continues here</text>
<path class="l" d="M325 123H165v43"/><text class="s" x="238" y="114">Create account</text>
<rect class="n" x="65" y="166" width="200" height="52" rx="14"/><text class="t" x="165" y="199">Register</text>
<path class="l" d="M165 218v28"/><rect class="n" x="65" y="246" width="200" height="52" rx="14"/><text class="t" x="165" y="279">Email OTP</text>
<path class="l" d="M165 298v24"/><polygon class="n" points="165,322 235,362 165,402 95,362"/><text class="t" x="165" y="368">Verified?</text>
<path class="l" d="M235 362h85"/><text class="s" x="276" y="351">Yes</text>
<rect class="a" x="320" y="336" width="190" height="52" rx="14"/><text class="t" x="415" y="369">Tutorial</text>
<path class="l" d="M95 362H25V123h300"/><text class="s" x="51" y="348">Skip returns to sign in</text>
<path class="l" d="M510 362h84v25"/><path class="l" d="M625 123h250v239h-80"/><text class="s" x="828" y="114">Returning user: setup check</text>
<polygon class="n" points="755,362 835,407 755,452 675,407"/><text class="t" x="755" y="403">Setup done?</text><text class="s" x="755" y="423">No → tutorial</text>
<path class="l" d="M755 452v30"/><rect class="a" x="650" y="482" width="210" height="52" rx="14"/><text class="t" x="755" y="515">Income + budget setup</text>
<path class="l" d="M650 508H475v40M755 534v14h-280"/><rect class="g" x="365" y="548" width="220" height="52" rx="14"/><text class="t" x="475" y="581">Main application</text>
<path class="l" d="M475 600v18H125v20M475 618v20M475 618v20M475 618h350v20"/>
<rect class="g" x="35" y="638" width="180" height="48" rx="14"/><text class="t" x="125" y="668">Home</text>
<rect class="g" x="275" y="638" width="180" height="48" rx="14"/><text class="t" x="365" y="668">Activity</text>
<rect class="g" x="495" y="638" width="180" height="48" rx="14"/><text class="t" x="585" y="668">Analytics</text>
<rect class="g" x="735" y="638" width="180" height="48" rx="14"/><text class="t" x="825" y="668">More</text>
<text class="s" x="125" y="710">Add / scan / voice</text><text class="s" x="825" y="710">Goals / budgets / settings</text>
</svg>'''

architecture = r'''<svg class="diagram" viewBox="0 0 1000 550" role="img" aria-label="SpendSmart application architecture">
<defs><marker id="arrow2" markerWidth="10" markerHeight="10" refX="8" refY="3" orient="auto"><path d="M0,0 L0,6 L9,3 z" fill="#667085"/></marker></defs>
<style>.b{fill:#fff;stroke:#9aa7bd;stroke-width:2}.u{fill:#eaf5ff;stroke:#58a9db}.g{fill:#e9f8f2;stroke:#50aa83}.p{fill:#f1edff;stroke:#9782dd}.t{font:600 18px Arial,sans-serif;fill:#172b4d;text-anchor:middle}.s{font:14px Arial,sans-serif;fill:#475467;text-anchor:middle}.l{stroke:#667085;stroke-width:2;fill:none;marker-end:url(#arrow2)}</style>
<rect class="u" x="300" y="18" width="400" height="64" rx="14"/><text class="t" x="500" y="46">Flutter screens + reusable widgets</text><text class="s" x="500" y="68">Forms, charts, navigation, and user actions</text>
<path class="l" d="M500 82v35"/><rect class="p" x="300" y="117" width="400" height="64" rx="14"/><text class="t" x="500" y="145">Provider state (ChangeNotifier)</text><text class="s" x="500" y="167">Shared records and calculated summaries</text>
<path class="l" d="M500 181v35"/><rect class="b" x="300" y="216" width="400" height="64" rx="14"/><text class="t" x="500" y="244">Models + repositories</text><text class="s" x="500" y="266">Validation, database mapping, and CRUD</text>
<path class="l" d="M390 280L170 350M500 280v70M610 280l220 70"/>
<rect class="g" x="40" y="350" width="260" height="74" rx="14"/><text class="t" x="170" y="380">Account data cache</text><text class="s" x="170" y="404">SharedPreferences</text>
<rect class="u" x="370" y="350" width="260" height="74" rx="14"/><text class="t" x="500" y="380">Supabase services</text><text class="s" x="500" y="404">Auth · Postgres · Storage · Realtime</text>
<rect class="g" x="700" y="350" width="260" height="74" rx="14"/><text class="t" x="830" y="380">Offline write queue</text><text class="s" x="830" y="404">Retry on reconnect / resume</text>
<path class="l" d="M630 387h70M830 424v40H630v-40"/><text class="s" x="830" y="452">Failed cloud writes retry here</text>
<rect class="b" x="65" y="465" width="360" height="64" rx="14"/><text class="t" x="245" y="493">SmartAlerts → in-app inbox</text><text class="s" x="245" y="515">Budget, savings, and goal messages</text>
<rect class="b" x="575" y="465" width="360" height="64" rx="14"/><text class="t" x="755" y="493">Platform services</text><text class="s" x="755" y="515">Camera · OCR · speech · biometrics</text>
<path class="l" d="M300 150H245v315M700 50h55v415"/>
</svg>'''

diagrams = iter([screen_flow, architecture])
fragment = re.sub(
    r'<pre><code class="language-mermaid">[\s\S]*?</code></pre>',
    lambda _: next(diagrams),
    fragment,
)

styles = r'''<style>
@font-face{font-family:Jakarta;src:url("assets/fonts/PlusJakartaSans-Regular.ttf")}
@page{size:A4;margin:17mm 16mm 18mm;@bottom-right{content:"SpendSmart 3.0.0  ·  Page " counter(page);font:9px Arial;color:#667085}}
*{box-sizing:border-box}body{margin:0;color:#202b3c;font:10pt/1.55 Jakarta,Arial,sans-serif}main{max-width:100%;margin:auto}
h1{font-size:30pt;line-height:1.15;color:#172b4d;margin:38mm 0 10mm;letter-spacing:-.5px}
h1+p{font-size:12pt;color:#52627a;margin:4mm 0}h1+p strong{color:#172b4d}
h1+p:nth-of-type(1){font-size:13pt}
h2{font-size:18pt;color:#176b9a;margin:0 0 5mm;padding-bottom:2mm;border-bottom:2px solid #d8edf8;break-after:avoid}
h2:not(:first-of-type){break-before:page}h3{font-size:12pt;color:#24597d;margin:7mm 0 2mm;break-after:avoid}
p{margin:2.5mm 0 3mm}ul,ol{padding-left:6mm;margin:2mm 0 4mm}li{padding-left:1mm;margin:1mm 0}
table{width:100%;border-collapse:collapse;margin:3mm 0 5mm;font-size:8.3pt;break-inside:auto}thead{display:table-header-group}tr{break-inside:avoid}th{background:#eaf3f8;color:#1e4561;text-align:left;font-weight:700}td,th{border:1px solid #d5dee8;padding:2.2mm;vertical-align:top}
blockquote{margin:5mm 0;padding:3mm 4mm;border-left:3px solid #46a8d4;background:#f1f8fc;color:#455468}
code{font:8.5pt Consolas,monospace;background:#f1f4f7;padding:.4mm 1mm;border-radius:2px}pre{white-space:pre-wrap;background:#f4f7fa;padding:4mm;border-radius:3mm;font:8.3pt Consolas,monospace;break-inside:avoid}
a{color:#176b9a;text-decoration:none}.diagram{width:100%;height:auto;max-height:190mm;margin:3mm 0 6mm;break-inside:avoid}
hr{border:0;border-top:1px solid #d5dee8;margin:7mm 0}.checklist{color:#667085}
h2:first-of-type{break-before:page}
</style>'''

html = "<!doctype html><html lang='en'><head><meta charset='utf-8'><title>SpendSmart Project Report — 3.0.0</title>" + styles + "</head><body><main>" + fragment + "</main></body></html>"
target.write_text(html, encoding="utf-8")
print(f"Prepared {target}")
