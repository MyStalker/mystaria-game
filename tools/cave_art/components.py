"""Find sprite components in a sheet. Usage: components.py <png> [dilate=6]"""
import sys
import numpy as np
from PIL import Image
from collections import deque

def components(path, dilate=6, thresh=8, ds=4, min_frac=0.002):
    a = np.array(Image.open(path).convert('RGBA'))[..., 3]
    h, w = a.shape
    m = a[: h // ds * ds, : w // ds * ds].reshape(h // ds, ds, w // ds, ds).max(axis=(1, 3)) > thresh
    # dilate
    d = m.copy()
    for _ in range(dilate):
        e = d.copy()
        e[1:] |= d[:-1]; e[:-1] |= d[1:]; e[:, 1:] |= d[:, :-1]; e[:, :-1] |= d[:, 1:]
        d = e
    H, W = d.shape
    lab = np.zeros((H, W), int); n = 0; boxes = []
    for y in range(H):
        for x in range(W):
            if d[y, x] and not lab[y, x]:
                n += 1; q = deque([(y, x)]); lab[y, x] = n; ys = [y, y]; xs = [x, x]
                while q:
                    cy, cx = q.popleft()
                    for ny, nx in ((cy+1,cx),(cy-1,cx),(cy,cx+1),(cy,cx-1)):
                        if 0 <= ny < H and 0 <= nx < W and d[ny, nx] and not lab[ny, nx]:
                            lab[ny, nx] = n; q.append((ny, nx))
                            ys[0] = min(ys[0], ny); ys[1] = max(ys[1], ny); xs[0] = min(xs[0], nx); xs[1] = max(xs[1], nx)
                # tight bbox from original alpha within region
                x0, y0, x1, y1 = xs[0]*ds, ys[0]*ds, (xs[1]+1)*ds, (ys[1]+1)*ds
                sub = a[y0:y1, x0:x1] > thresh
                region = (lab[ys[0]:ys[1]+1, xs[0]:xs[1]+1] == n).repeat(ds, 0).repeat(ds, 1)[: y1-y0, : x1-x0]
                sub &= region
                if sub.sum() < min_frac * h * w: continue
                yy, xx = np.nonzero(sub)
                boxes.append((x0 + xx.min(), y0 + yy.min(), x0 + xx.max() + 1, y0 + yy.max() + 1))
    # reading order: cluster rows by centre y
    boxes.sort(key=lambda b: (b[1] + b[3]) / 2)
    rows = []
    for b in boxes:
        cy = (b[1] + b[3]) / 2
        if rows and abs(cy - rows[-1][0]) < 0.12 * h:
            rows[-1][1].append(b)
        else:
            rows.append([cy, [b]])
    out = []
    for _, r in rows:
        out += sorted(r, key=lambda b: b[0])
    return out

if __name__ == '__main__':
    for i, b in enumerate(components(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 6)):
        print(i, b, b[2]-b[0], b[3]-b[1])
