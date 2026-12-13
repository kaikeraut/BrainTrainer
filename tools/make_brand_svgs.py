"""Writes the Avadhan brand SVGs (logo 19, "Brain sunrise") into ui/brand/ and icon.svg.

Run from the project root:  python tools/make_brand_svgs.py
Then:  godot --headless --path . --import   and   godot --headless --path . --script res://tools/export_icons.gd
The geometry is the mark chosen on 12 Dec 2026 from the "Avadhan logo marks" page.
"""
import math, os

NIGHT, AMBER = '#121634', '#F5B454'


def hemi(side, cx=36.0, cy=36.0, rx=21.0, ry=21.5, gap=1.6, n=5, k=0.62):
    x0 = cx + side * gap
    pts = [(x0 + side * rx * math.sin(math.pi * i / n), cy - ry * math.cos(math.pi * i / n)) for i in range(n + 1)]
    sweep = 1 if side > 0 else 0
    d = f'M{pts[0][0]:.2f} {pts[0][1]:.2f}'
    for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
        r = math.hypot(x2 - x1, y2 - y1) * k
        d += f'A{r:.2f} {r:.2f} 0 0 {sweep} {x2:.2f} {y2:.2f}'
    return d + 'Z'


def brain(**kw):
    return hemi(-1, **kw) + hemi(1, **kw)


def folds(cx=36.0, cy=36.0, s=1.0):
    base = [[(-16.5, -8), (-13, -11), (-9, -5), (-5.5, -8.5)],
            [(-17.5, 6), (-14, 3), (-9.5, 9), (-5.5, 5.5)]]
    out = ''
    for sign in (1, -1):
        for pts in base:
            P = [(cx + sign * x * s, cy + y * s) for x, y in pts]
            out += 'M{:.2f} {:.2f}C{:.2f} {:.2f} {:.2f} {:.2f} {:.2f} {:.2f}'.format(*[v for p in P for v in p])
    return out


BRAIN = brain(cy=47, rx=17, ry=16)
FOLDS = folds(cy=47, s=17 / 21)
RAYS = ''.join(f'M{36 + 22 * math.sin(math.radians(a)):.2f} {47 - 22 * math.cos(math.radians(a)):.2f}'
               f'L{36 + 29 * math.sin(math.radians(a)):.2f} {47 - 29 * math.cos(math.radians(a)):.2f}'
               for a in (-75, -50, -25, 0, 25, 50, 75))


def mark(ink=AMBER, cut=NIGHT, uid='a', with_folds=True):
    """The mark in a 72 x 72 box. `cut` is the colour of the folds (the ground behind)."""
    f = (f'<path d="{FOLDS}" fill="none" stroke="{cut}" stroke-width="2" stroke-linecap="round"/>' if with_folds else '')
    return (f'<defs><clipPath id="sky{uid}"><rect width="72" height="52"/></clipPath></defs>'
            f'<path d="{RAYS}" stroke="{ink}" stroke-width="2.6" stroke-linecap="round"/>'
            f'<g clip-path="url(#sky{uid})"><path d="{BRAIN}" fill="{ink}"/>{f}</g>'
            f'<path d="M11 53.5H61" stroke="{ink}" stroke-width="2.6" stroke-linecap="round"/>'
            f'<path d="M19 59H53" stroke="{ink}" stroke-width="2" stroke-linecap="round" opacity=".45"/>')


def svg(view, px, body):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{px}" height="{px}" viewBox="0 0 {view} {view}">'
            f'{body}</svg>\n')


def write(path, text):
    os.makedirs(os.path.dirname(path) or '.', exist_ok=True)
    with open(path, 'w', encoding='utf8', newline='\n') as fh:
        fh.write(text)
    print('wrote', path)


# Mark centred for a 108 dp adaptive layer: content (x 7..65, y 17..60) scaled 0.8 into the 66 dp safe circle.
ADAPT = 'translate(54 54) scale(0.8) translate(-36 -38.5)'

write('ui/brand/logo_mark.svg', svg(72, 512, mark(uid='m')))
write('ui/brand/logo_icon.svg', svg(72, 512, f'<rect width="72" height="72" rx="16" fill="{NIGHT}"/>' + mark(uid='i')))
write('icon.svg', svg(72, 128, f'<rect width="72" height="72" rx="16" fill="{NIGHT}"/>' + mark(uid='p')))
write('ui/brand/android_background.svg', svg(108, 432, f'<rect width="108" height="108" fill="{NIGHT}"/>'))
write('ui/brand/android_foreground.svg', svg(108, 432, f'<g transform="{ADAPT}">{mark(uid="f")}</g>'))
write('ui/brand/android_monochrome.svg', svg(108, 432, f'<g transform="{ADAPT}">{mark(ink="#FFFFFF", uid="o", with_folds=False)}</g>'))
write('ui/brand/android_legacy.svg', svg(72, 192, f'<circle cx="36" cy="36" r="36" fill="{NIGHT}"/><g transform="translate(36 36) scale(0.92) translate(-36 -38.5)">{mark(uid="l")}</g>'))
