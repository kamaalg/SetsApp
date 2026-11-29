from pathlib import Path
import textwrap

from reportlab.lib.pagesizes import A4
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas

base = Path(__file__).resolve().parent.parent
md_path = base / 'REMAINING_WORK.md'
pdf_path = base / 'REMAINING_WORK.pdf'

pdfmetrics.registerFont(TTFont('Body', '/System/Library/Fonts/Supplemental/Arial Unicode.ttf'))

page_width, page_height = A4
left, top, bottom = 42, 50, 50
usable = page_width - 2 * left
c = canvas.Canvas(str(pdf_path), pagesize=A4)
c.setTitle('HSE App - SETS Integration: Remaining Work')
y = page_height - top

for raw in md_path.read_text(encoding='utf-8').splitlines():
    size, lh, indent = 10, 14, 0
    line = raw
    if raw.startswith('# '):
        size, lh, line = 16, 24, raw[2:]
    elif raw.startswith('## '):
        size, lh, line = 12.5, 22, raw[3:]
    chars = max(30, int(usable / (size * 0.5)))
    wrapped = textwrap.wrap(line, width=chars, subsequent_indent='    ' if line[:1].isdigit() or line.startswith('- ') else '',
                            break_long_words=False, break_on_hyphens=False) or ['']
    if raw.startswith('## '):
        y -= 6
    for w in wrapped:
        if y <= bottom:
            c.showPage()
            y = page_height - top
        c.setFont('Body', size)
        c.drawString(left + indent, y, w)
        y -= lh
c.save()
print(pdf_path)
