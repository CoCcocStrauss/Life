"""Assemble the English gallery from the native capture run."""
from html import escape as h
from pathlib import Path
from shutil import copyfile
import sys

raw, boards, root = map(Path, sys.argv[1:])
gallery = root / 'Showcase'
overview = gallery / "Overview"
overview.mkdir(exist_ok=True,parents=True)
groups = [
('Glucose','Glucose in Master','Correct a reading before saving it. The chart and the seven-day average share the same seven entries.',[1,9],[1,2,3,4,41,42,43]),
('Holology','Holology','Trace an interest back to its sources and see what Master can recall. Holology is the title of this study. The app screen is called Knowledge.',[2,8],[26,27,30,40,28,29]),
('Portal','Manage Tools','Pin a query and arrange Portal. Open the project builder to assemble a tracker for film rolls.',[3,4],[20,21,22,23,24,25,47]),
('Atlas','Meetups and spending','The first question ranks people. The next uses the same person and date range to look up payments.',[5],[5,6,7,8,32]),
('Supplies','A purchase in two tools','One purchase adds three packs to Supplies. Mark one lost to see its value and the updated count.',[6],[15,16,19,48,17,18]),
('Master','Tasks and journal entries','Compare a checkbox, a linked journal entry and a purchase receipt. A two-part plan keeps its budget on the dinner task.',[7,10],[10,11,12,9,13,14]),
('Explore','More of Life','Explore the daily overview, the calendar, active tracks and project-specific views.',[],[46,34,35,44,38,31,39,36])
]
labels="Review|Correction|Saved|Trend|Ask|Rank|Follow-up|Payments|Two tasks|Task review|Task|Completed|Journal review|Journal entry|Review|Receipt|Inventory|Loss|Ledger|Portal|Manage tools|Projects|Blocks|Preview|Film rolls|Knowledge|Bookbinding|Local topic|Summary|Recall|Films|Friends|Catalog|Calendar|Tracks|Health plans|Diary|Applications|Wishlist|Photography|Ask Atlas|Average|Seven readings|Feed|Saves|Day|Atlas table|Budget".split('|')
titles=['From a message to a glucose chart','Holology','Manage Tools','A tool for a roll of film','Who did I see most often?','One purchase, two records','A task you can finish in chat','The records behind a memory','What was my seven-day average?','Three things worth keeping']
def source(folder,i):
    matches=list(folder.glob('%02d-*.png'%i))
    assert len(matches)==1,matches
    return matches[0]
def photo(path,alt):
    link=path.relative_to(gallery).as_posix()
    return f'<a href="{link}"><img src="{link}" alt="{h(alt)}" loading="lazy"><span>{h(alt)}</span></a>'
count=sum(len(g[-1]) for g in groups)
md=['# Life in use','[Project home](README.md)  /  [User guide](Docs/Guide.md)','Ten illustrated walkthroughs and %s English screens from Life Lab 0.6.1 R5. The data and conversations are staged examples in the native Mac preview. Open Showcase/index.html in your downloaded copy for the offline gallery.'%count]
html=['''<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Life — English showcase</title>
<style>
*{box-sizing:border-box}body{font:16px/1.44 -apple-system,BlinkMacSystemFont,Helvetica,Arial,sans-serif;color:#181818;margin:0 auto;padding:0 4.5vw 5em;max-width:1600px}
header{display:flex;align-items:center;justify-content:space-between;margin:2rem 0 3.8rem}header strong{font-size:1.4rem;letter-spacing:-.05em}
svg{width:28px;height:28px;vertical-align:-5px;margin-right:9px}
h1{font-size:clamp(38px,6vw,83px);font-weight:600;line-height:1;letter-spacing:-.063em;margin:0 0 .8rem}
h2{font-weight:600;font-size:clamp(26px,3vw,43px);line-height:1.1;letter-spacing:-.05em;margin:0 0 .6em}
p{font-size:1.14rem;color:#535353;max-width:720px;margin:0 0 1.65rem}nav{display:flex;gap:.7rem 1.6rem;flex-wrap:wrap}a{color:inherit;text-decoration:none;display:block}nav a{border-bottom:1px solid #aaa;padding-bottom:.2em}a:hover{color:#626262}
section{padding-top:4rem;margin-top:1rem}.grid{display:grid;gap:1.7rem 1.45rem;grid-template-columns:repeat(auto-fit,minmax(min(210px,100%),1fr));align-items:start}
img{width:100%;height:auto;display:block;border-radius:.9rem;border:1px solid #dedede}.grid img{aspect-ratio:393/800}.board{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(530px,100%),1fr));gap:1.5rem;margin:1.5em 0 2.5em}.board img{border:0}.board:has(a:only-child){max-width:1060px}
span,small{font-size:.94rem;color:#555;display:block}span{margin:.7rem 0 .1rem}.grid a{max-width:365px}footer{margin-top:4rem}
@media(max-width:600px){.grid{grid-template-columns:1fr 1fr;gap:1rem}header{margin-bottom:2rem}section{padding-top:3rem}}
</style>
<header id="top"><strong><svg viewBox="0 0 24 23"><path fill="currentColor" d="M1 12 2 3Q2 1 4 2L8 5Q12 4 16 5L20 2Q22 1 22 3L23 12C24 25 0 25 1 12Z"/><path stroke="white" stroke-width="2" stroke-linecap="round" d="M8 11v2m8-2v2"/></svg>Life</strong><small>0.6.1 &nbsp; / &nbsp; R5</small></header>
<h1>Life in use</h1>''',f'<p>10 walkthroughs and {count} full-size screens. All examples use fictional records in the native Mac preview.</p>','<nav>']
for key,title,*_ in groups:html.append(f'<a href="#{key}">{h(title)}</a>')
html.append('</nav>')
for j,(key,title,desc,pages,items) in enumerate(groups,1):
    html.append(f'<section id="{key}"><h2>{h(title)}</h2><p>{h(desc)}</p>')
    md+=['## '+title,desc]
    if pages:html.append('<div class="board">')
    for i in pages:
        f=source(boards,i)
        d=overview/f.name
        copyfile(f,d)
        html.append(photo(d,titles[i-1]))
        md.append(f'[{titles[i-1]}]({d.relative_to(root)})')
    if pages:
        html.append('</div>')
        md.append(f'![{title}]({(overview/source(boards,pages[0]).name).relative_to(root)})')
    html.append('<div class="grid">')
    dest=gallery/'Screens'/f'{j:02d}-{key}'
    dest.mkdir(exist_ok=True,parents=True)
    links=[]
    for idx,n in enumerate(items,1):
        alt=labels[n-1]
        d=dest/f'{idx:02d}-{alt.replace(" ","-")}.png'
        copyfile(source(raw,n),d)
        html.append(photo(d,alt))
        links.append(f'[{alt}]({d.relative_to(root)})')
    md.append(' / '.join(links))
    html.append('</div></section>')
html.append('<footer><a href="#top">Back to top ↑</a></footer></html>')
(gallery/'index.html').write_text('\n'.join(html)+'\n')
(root/'Gallery.md').write_text('\n\n'.join(md)+'\n')
print(len(titles), "boards,",count,"screens.")
