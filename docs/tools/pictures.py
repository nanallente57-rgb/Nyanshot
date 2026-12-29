# README 的圖：先跑 NYANSHOT_TEST=pictures FILM=1 ONLY=<語言>，再用這支放進 docs/images（要 Pillow）
# python3 docs/tools/pictures.py <圖的資料夾> <語言>
import json, os, sys
from PIL import Image
src, lang = sys.argv[1:]; out = os.path.join('docs/images', lang); os.makedirs(out, exist_ok=True)
for n in ('bar', 'edit', 'long', 'pins', 'record'): Image.open(f'{src}/{lang}/{n}.png').convert('RGB').save(f'{out}/{n}.png', optimize=True)
if lang == 'en': Image.open(f'{src}/cats.png').convert('RGB').save('docs/images/cats.png', optimize=True)
film = json.load(open(f'{src}/{lang}-film.json')); im = [Image.open(f'{src}/{a}.png').convert('RGB') for a, _ in film]; W, H = im[0].size
k = im[::9]; o = Image.new('RGB', (W, H // 2 * ((len(k) + 1) // 2)))   # 全片共用一個色盤，顏色才不會跳
for i, x in enumerate(k): o.paste(x.resize((W // 2, H // 2)), (i % 2 * (W // 2), i // 2 * (H // 2)))
pal = o.quantize(255, method=Image.Quantize.MEDIANCUT, kmeans=2); g = [x.quantize(palette=pal, dither=Image.Dither.NONE) for x in im]
g[0].save(f'{out}/demo.gif', save_all=True, append_images=g[1:], duration=[max(20, ms // 10 * 10) for _, ms in film], loop=0, optimize=False, disposal=1)
print(lang, len(g), 'frames', sum(ms for _, ms in film) / 1000, 's', os.path.getsize(f'{out}/demo.gif') // 1024, 'KB')
