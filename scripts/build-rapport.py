"""Assemble docs/rapport/[1-8]-*.md en un seul PDF (page de titre, sommaire, sections).
Dépendances : python3-markdown et weasyprint (paquets Debian/Ubuntu du même nom).
Usage, depuis la racine du dépôt : python3 scripts/build-rapport.py . docs/rapport/rapport-groupe5.pdf
"""
import markdown, sys, pathlib, re, datetime
from weasyprint import HTML

root = pathlib.Path(sys.argv[1]); out = pathlib.Path(sys.argv[2])
parts = sorted(root.glob("docs/rapport/[1-8]-*.md"))

def prep(text):
    # « · 2 pages » et autres consignes de rédaction : utiles dans Git, pas dans le PDF
    text = re.sub(r"^(\*\*Rédacteurs? :[^\n]*?\*\*)[^\n]*$", r"\1", text, flags=re.M)
    return text

body, toc = [], []
for i, p in enumerate(parts):
    h = markdown.markdown(prep(p.read_text()), extensions=["tables", "fenced_code", "sane_lists"])
    def anchor(m, i=i):
        anchor.n += 1
        tag, title = m.group(1), m.group(2)
        aid = f"s{i}-{anchor.n}"
        if tag in ("h1", "h2"):
            toc.append((tag, aid, re.sub("<[^>]+>", "", title)))
        return f'<{tag} id="{aid}">{title}</{tag}>'
    anchor.n = 0
    h = re.sub(r"<(h[12])>(.*?)</\1>", anchor, h)
    body.append(f'<section class="chap">{h}</section>')

toc_html = "".join(
    f'<li class="{t}"><a href="#{a}">{x}</a></li>' for t, a, x in toc)

MEMBRES = [  # ordre alphabétique des noms
    ("AKIBODE", "Klervie", ""), ("BOUKARI", "Marlyse", ""), ("CHETANGNI", "Kenneth", ""),
    ("GANSE", "Gille-Christ", ""), ("MEDJA", "Jerry", ""), ("TOBOULA", "Christ", ""),
    ("ZANNOU", "Précieux", "chef d'équipe"),
]
membres = "".join(
    f'<li><b>{n}</b> {p}{f" <i>({r})</i>" if r else ""}</li>' for n, p, r in sorted(MEMBRES))

title = f"""
<section class="titre">
  <div class="entete">
    <img class="logo g" src="logos/uac.png" alt="Université d'Abomey-Calavi">
    <div class="etab">Université d'Abomey-Calavi<br>
      <span>Institut de Formation et de Recherche en Informatique</span></div>
    <img class="logo d" src="logos/ifri.png" alt="IFRI">
  </div>
  <p class="filiere">Licence 3 Systèmes d'information · Expertise en monitoring</p>
  <p class="genre">Rapport technique de projet</p>
  <h1 class="t">Moteur de logs et d'analyse de sécurité</h1>
  <p class="sous">OpenSearch 3.9 et Fluent Bit 5.1 · Groupe 5</p>
  <div class="prof">Sous la supervision de<br><strong>M. ODJO</strong></div>
  <div class="equipe"><p class="lbl">Réalisé par</p><ul>{membres}</ul></div>
  <p class="date">{datetime.date.today().strftime('%d/%m/%Y')}</p>
</section>
<section class="toc"><h2 class="tt">Sommaire</h2><ul>{toc_html}</ul></section>
"""

css = """
@page { size: A4; margin: 1.7cm 1.8cm 1.9cm 1.8cm;
  @bottom-center { content: counter(page) " / " counter(pages); font-size: 8.5pt; color:#666 } }
@page :first { @bottom-center { content: none } }
body { font-family: 'DejaVu Sans', sans-serif; font-size: 9.6pt; line-height: 1.35; color:#222 }
p { margin: .35em 0 } ul, ol { margin: .3em 0; padding-left: 1.3em } li { margin: .1em 0 }
h1 { font-size: 15pt; color:#0b4f6c; border-bottom: 2px solid #0b4f6c; padding-bottom:3px;
     margin: 1em 0 .4em; page-break-after: avoid }
h2 { font-size: 11.5pt; color:#0b4f6c; margin: .9em 0 .3em; page-break-after: avoid }
h3 { font-size: 10pt; margin: .7em 0 .2em }
table { border-collapse: collapse; width: 100%; font-size: 8.3pt; margin: .4em 0; page-break-inside: auto }
th, td { border: 1px solid #bbb; padding: 2px 4px; vertical-align: top } th { background:#e8f1f5 }
tr { page-break-inside: avoid }
pre { background:#f4f4f4; padding:5px; font-size: 7.6pt; line-height: 1.25; white-space: pre-wrap; page-break-inside: avoid }
code { font-size: 8.6pt }
img { max-width: 100%; max-height: 7.5cm; display:block; margin: .4em auto }
.titre { page-break-after: always; text-align:center }
.titre .entete { display: flex; align-items: center; justify-content: space-between; margin-bottom: 1.6cm }
.titre img.logo { height: 2.9cm; width: auto; max-height: none; margin: 0; display: inline-block }
.titre .etab { flex: 1; font-size: 12.5pt; font-weight: bold; color:#0b4f6c; line-height: 1.5 }
.titre .etab span { font-size: 10.5pt; font-weight: normal; color:#333 }
.titre .filiere { color:#555; font-size: 10.5pt; margin-bottom: 1.6cm }
.titre .genre { text-transform: uppercase; letter-spacing: 2px; color:#777; font-size: 9.5pt }
.titre .t { font-size: 25pt; border: none; color:#0b4f6c; margin: .3cm 0 .4cm; line-height: 1.25 }
.titre .sous { font-size: 13.5pt; color:#333; margin-bottom: 1.6cm }
.titre .prof { display: inline-block; border: 2px solid #0b4f6c; border-radius: 6px; padding: .35cm 1.2cm;
  font-size: 11pt; color:#333; line-height: 1.6 }
.titre .prof strong { font-size: 16pt; color:#0b4f6c }
.titre .equipe { margin-top: 1.5cm } .titre .equipe .lbl { color:#777; font-size: 9.5pt; text-transform: uppercase; letter-spacing: 2px }
.titre .equipe ul { list-style: none; padding: 0; margin: .3cm 0; font-size: 10.8pt; line-height: 1.75 }
.titre .date { color:#555; margin-top: 1cm }
.toc { page-break-after: always } .toc ul { list-style: none; padding: 0; columns: 2; column-gap: 1cm; font-size: 8.6pt }
.toc li.h1 { font-weight: bold; margin-top: .45em; break-after: avoid } .toc li.h2 { padding-left: .9em }
.toc a { color: #222; text-decoration: none }
.toc a::after { content: leader('.') target-counter(attr(href), page) }
"""
doc = f"<html><head><meta charset='utf-8'><title>Rapport Groupe 5</title><style>{css}</style></head><body>{title}{''.join(body)}</body></html>"
pdf = HTML(string=doc, base_url=str(root / "docs/rapport") + "/").render()
pdf.write_pdf(out)
print("pages:", len(pdf.pages))
