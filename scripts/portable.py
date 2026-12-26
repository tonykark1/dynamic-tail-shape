from pathlib import Path
import io, re, os, posixpath
from urllib.parse import urlparse,unquote
from reportlab.pdfgen.canvas import Canvas
from reportlab.lib.pagesizes import A4
from pypdf import PdfReader,PdfWriter
from pypdf.generic import NameObject,ArrayObject,FloatObject,TextStringObject
def portable(pdf):
    pdf=Path(pdf)
    root=pdf.resolve().parent.parent
    doc=PdfWriter(clone_from=str(pdf))
    pending=[]
    for i,page in enumerate(doc.pages):
        for ref in page.get('/Annots',[]):
            obj=ref.get_object()
            a=obj.get('/A',{})
            uri=str(a.get('/URI',''))
            if not uri.startswith('file:'):continue
            local=unquote(urlparse(uri).path).replace('\\','/')
            m=re.search(r'/(expansion|transfer|docs|results|paper)/',local)
            if not m:raise ValueError(local)
            name=local[m.start()+1:].rstrip('/')
            if not (root/name).exists():raise FileNotFoundError(name)
            pending.append((i,obj,name))
    if not pending:raise ValueError('Missing source annotations')
    paths=list(dict.fromkeys(n for _,_,n in pending))
    b=io.BytesIO()
    c=Canvas(b,pagesize=A4)
    c.setFillColorRGB(.09,.34,.30);c.setFont('Times-Bold',21);c.drawString(48,768,'Evidence index')
    c.setFillColorRGB(.12,.15,.15);c.setFont('Times-Roman',11)
    c.drawString(48,744,'The paths below are relative to the project root. Open paper/manuscript.md for direct links.')
    c.drawString(48,728,'The separate forecast archive is not included. The reported estimates are in the tables listed here.')
    c.setFont('Helvetica-Bold',9);c.drawString(48,692,'PAGES');c.drawString(114,692,'PROJECT FILE OR DIRECTORY')
    ys={};step=min(31,600/max(1,len(paths)))
    for j,path in enumerate(paths):
        y=667-j*step
        assert y>50
        ys[path]=y
        c.setStrokeColorRGB(.8,.85,.82);c.line(48,y+step/2,546,y+step/2)
        c.setFont('Helvetica',9);c.drawString(48,y,', '.join(str(i) for i in sorted({i+1 for i,_,n in pending if n==path})))
        c.setFont('Courier',min(9,425/(.6*len(path))));c.drawString(114,y,path)
    c.save()
    end=doc.add_page(PdfReader(b).pages[0])
    for i,obj,path in pending:
        del obj['/A']
        obj[NameObject('/Contents')]=TextStringObject(path)
        obj[NameObject('/Dest')]=ArrayObject([end.indirect_reference,NameObject('/FitH'),FloatObject(ys[path]+26)])
    doc.add_outline_item('Evidence index',len(doc.pages)-1)
    tmp=pdf.with_suffix('.tmp')
    doc.write(str(tmp));os.replace(tmp,pdf)
if __name__=='__main__':portable(Path(__file__).resolve().parents[1]/'paper/manuscript.pdf')
