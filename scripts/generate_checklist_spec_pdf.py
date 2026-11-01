from pathlib import Path
import textwrap

from reportlab.lib.pagesizes import A4
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

base = Path('/Users/kamalgurbanov/HSE_app')
md_path = base / 'checklist_api_spesifikasiya_az.md'
pdf_path = base / 'checklist_api_spesifikasiya_az.pdf'

font_candidates = [
    '/System/Library/Fonts/Supplemental/Arial Unicode.ttf',
    '/System/Library/Fonts/Supplemental/Times New Roman.ttf',
    '/Library/Fonts/Arial Unicode.ttf',
    '/System/Library/Fonts/Supplemental/Helvetica.ttc',
]

font_path = None
for p in font_candidates:
    if Path(p).exists():
        font_path = p
        break

if not font_path:
    raise SystemExit('Unicode font tapilmadi.')

pdfmetrics.registerFont(TTFont('AzFont', font_path))

text = md_path.read_text(encoding='utf-8')
lines = text.splitlines()

page_width, page_height = A4
left = 42
right = 42
top = 50
bottom = 50
usable_width = page_width - left - right
font_size = 10
line_height = 14
chars_per_line = max(40, int(usable_width / (font_size * 0.52)))

c = canvas.Canvas(str(pdf_path), pagesize=A4)
c.setTitle('Checklist API Spesifikasiyasi (AZ)')
c.setAuthor('HSE App Team')

y = page_height - top
c.setFont('AzFont', font_size)

for raw in lines:
    wrapped = [''] if raw.strip() == '' else textwrap.wrap(
        raw,
        width=chars_per_line,
        break_long_words=False,
        break_on_hyphens=False,
    )
    if not wrapped:
        wrapped = ['']

    for w in wrapped:
        if y <= bottom:
            c.showPage()
            c.setFont('AzFont', font_size)
            y = page_height - top
        c.drawString(left, y, w)
        y -= line_height

c.save()
print(str(pdf_path))
