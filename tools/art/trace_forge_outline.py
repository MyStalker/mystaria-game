"""Traces a forge outline from a piece's painted art: prints which grid cells the art covers.

Usage: python3 trace_forge_outline.py ART.png COLUMNS ROWS ART_WIDTH_CELLS X0 THRESHOLD
The art is scaled to ART_WIDTH_CELLS wide (height kept to its aspect), placed at column X0 and
centred on the rows. A cell is part of the outline when the art covers at least THRESHOLD of it.
The printed rect goes in ForgingConfig.piece_art_rect so the art draws exactly over the outline.
The pickaxe head (Dec 17): forge_piece_pickaxe_head.png 14 8 12 1 0.35
"""
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGBA")
a = im.split()[3]
W,H = im.size
cols, rows = int(sys.argv[2]), int(sys.argv[3])
wcells = float(sys.argv[4]); x0 = float(sys.argv[5]); thr = float(sys.argv[6])
hcells = wcells*H/W; y0 = (rows-hcells)/2 + float(sys.argv[7]) if len(sys.argv)>7 else (rows-hcells)/2
px = W/wcells
print("rect", x0, round(y0,3), wcells, round(hcells,3))
grid=[]
for r in range(rows):
    line=""
    for c in range(cols):
        L=(c-x0)*px; T=(r-y0)*px
        box=(int(max(0,L)),int(max(0,T)),int(min(W,L+px)),int(min(H,T+px)))
        if box[2]<=box[0] or box[3]<=box[1]: line+="."; continue
        crop=a.crop(box); hist=crop.histogram()
        cov=sum(i*n for i,n in enumerate(hist))/255/(px*px)
        line+= "#" if cov>=thr else "."
    grid.append(line)
print("\n".join(grid)); print(sum(l.count("#") for l in grid))
