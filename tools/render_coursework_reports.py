"""Render every final PDF page for visual inspection; create document contact sheets."""
import subprocess
from pathlib import Path
from PIL import Image, ImageOps, ImageDraw
from pypdf import PdfReader
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'tmp/pdfs/coursework'
OUT.mkdir(parents=True,exist_ok=True)
import os, shutil
POPPLER=Path(os.environ.get('PDFTOPPM_PATH') or shutil.which('pdftoppm') or 'pdftoppm')
for pdf in sorted((ROOT/'交付/文档').glob('*.pdf')):
 prefix=pdf.name[:2]
 subprocess.run([str(POPPLER),'-scale-to','1400','-png',str(pdf),str(OUT/prefix)],check=True,capture_output=True)
 images=sorted(OUT.glob(prefix+'-*.png'))
 assert len(images)==len(PdfReader(pdf).pages)
 thumbW,thumbH=560,820
 sheet=Image.new('RGB',(thumbW*2,thumbH*((len(images)+1)//2)), '#DCE1D9')
 draw=ImageDraw.Draw(sheet)
 for index,source in enumerate(images):
  im=Image.open(source).convert('RGB')
  im.thumbnail((thumbW-16,thumbH-30))
  x=(index%2)*thumbW+8; y=(index//2)*thumbH+22
  sheet.paste(im,(x,y))
  draw.text((x,y-17),source.name,fill='black')
 sheet.save(OUT/f'{prefix}-contact.jpg',quality=92)
 print(f'{pdf.name}: rendered {len(images)} pages')
