"""Assemble le guide oral (docs/slides/README.md + le texte de chaque orateur) en un PDF.
Dépendances : python3-markdown et weasyprint.
Usage, depuis la racine du dépôt : python3 scripts/build-guide-oral.py . docs/slides/guide-oral.pdf
"""
import markdown, sys, pathlib, re, datetime
from weasyprint import HTML

root = pathlib.Path(sys.argv[1]); out = pathlib.Path(sys.argv[2])
slides = root / "docs/slides"

# Ordre de passage et diapositives du diaporama commun
ORATEURS = [
    ("precieux-contexte-architecture.md", "Diapositives 1 à 4, puis 15 et 16"),
    ("marlyse-securite.md", "Diapositives 5 et 6"),
    ("kenneth-infra-collecte.md", "Diapositives 7 et 8"),
    ("jerry-vue-exploitation.md", "Diapositive 9"),
    ("klervie-vue-direction.md", "Diapositive 10"),
    ("gille-epreuve-du-feu.md", "Diapositives 11 et 12"),
    ("christ-alertes.md", "Diapositives 13 et 14"),
]

def md(text):
    text = re.sub(r"\[([^\]]+\.(?:md|pdf))\]\([^)]+\)", r"\1", text)   # liens internes → texte
    text = re.sub(r"^---\s*$", "", text, flags=re.M)                   # séparateurs de slides
    return markdown.markdown(text, extensions=["tables", "fenced_code", "sane_lists"])

parts = [f'<section class="chap">{md((slides / "README.md").read_text())}</section>',
         f'<section class="chap discours">{md((slides / "discours.md").read_text())}</section>',
         '<section class="chap annexe"><h1>Annexes : fiches par orateur</h1><p>Pour chaque orateur : '
         'ses diapositives, les chiffres à retenir et les questions probables avec leurs réponses. '
         'Chacun lit aussi les fiches des autres : les questions sont individuelles et portent sur tout le projet.</p></section>']
for fichier, diapos in ORATEURS:
    h = md((slides / fichier).read_text())
    h = h.replace("</h1>", f'</h1><p class="diapos">{diapos}</p>', 1)
    parts.append(f'<section class="chap orateur">{h}</section>')

titre = f"""
<section class="titre">
  <div class="entete">
    <img class="logo" src="../rapport/logos/uac.png" alt="Université d'Abomey-Calavi">
    <div class="etab">Université d'Abomey-Calavi<br><span>Institut de Formation et de Recherche en Informatique</span></div>
    <img class="logo" src="../rapport/logos/ifri.png" alt="IFRI">
  </div>
  <p class="genre">Guide de la soutenance</p>
  <h1 class="t">Moteur de logs et d'analyse de sécurité</h1>
  <p class="sous">OpenSearch 3.9 et Fluent Bit 5.1 · Groupe 5</p>
  <p class="note">Déroulé minuté, texte complet de la soutenance,<br>puis fiches par orateur et questions probables.</p>
  <p class="date">{datetime.date.today().strftime('%d/%m/%Y')}</p>
</section>
"""

css = """
@page { size: A4; margin: 1.6cm 1.7cm 1.8cm 1.7cm;
  @bottom-center { content: counter(page) " / " counter(pages); font-size: 8.5pt; color:#666 } }
@page :first { @bottom-center { content: none } }
body { font-family: 'DejaVu Sans', sans-serif; font-size: 9.8pt; line-height: 1.38; color:#222 }
p { margin: .35em 0 } ul, ol { margin: .3em 0; padding-left: 1.3em }
h1 { font-size: 16pt; color:#0b4f6c; border-bottom: 2px solid #0b4f6c; padding-bottom: 3px; margin: 0 0 .3em }
h2 { font-size: 12pt; color:#0b4f6c; margin: 1em 0 .3em; page-break-after: avoid }
.chap { page-break-before: always }
.discours h2 { border-top: 1px solid #c9d6df; padding-top: .4em; margin-top: 1.1em }
.discours p { font-size: 10.6pt; line-height: 1.5 }
.annexe { text-align: center; padding-top: 8cm }
.annexe h1 { border: none }
.diapos { display: inline-block; background:#0b4f6c; color:#fff; padding: 2px 10px; border-radius: 4px; font-weight: bold; margin-bottom: .5em }
table { border-collapse: collapse; width: 100%; font-size: 8.6pt; margin: .4em 0 }
th, td { border: 1px solid #bbb; padding: 3px 5px; vertical-align: top } th { background:#e8f1f5 }
tr { page-break-inside: avoid }
pre { background:#f4f4f4; padding: 5px; font-size: 7.8pt; white-space: pre-wrap; page-break-inside: avoid }
code { font-size: 8.8pt }
img { max-width: 75%; max-height: 6cm; display: block; margin: .4em auto }
.titre { text-align: center }
.titre .entete { display: flex; align-items: center; justify-content: space-between; margin-bottom: 3cm }
.titre img.logo { height: 2.9cm; width: auto; max-height: none; max-width: none; margin: 0; display: inline-block }
.titre .etab { flex: 1; font-size: 12.5pt; font-weight: bold; color:#0b4f6c; line-height: 1.5 }
.titre .etab span { font-size: 10.5pt; font-weight: normal; color:#333 }
.titre .genre { text-transform: uppercase; letter-spacing: 2px; color:#777; font-size: 10pt }
.titre .t { font-size: 25pt; border: none; color:#0b4f6c; margin: .3cm 0 .4cm; line-height: 1.25 }
.titre .sous { font-size: 13.5pt; color:#333; margin-bottom: 2cm }
.titre .note { color:#444; font-size: 11pt; line-height: 1.6 }
.titre .date { color:#555; margin-top: 2cm }
"""
doc = f"<html><head><meta charset='utf-8'><title>Guide de la soutenance, Groupe 5</title><style>{css}</style></head><body>{titre}{''.join(parts)}</body></html>"
pdf = HTML(string=doc, base_url=str(slides) + "/").render()
pdf.write_pdf(out)
print("pages:", len(pdf.pages))
