"""檢查文字表：四種語言都有、{0} 一致、程式用到的都在、沒有多的、原始碼裡沒有漏掉的介面文字"""
import glob, json, os, re, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
w = json.load(open('Resources/words.json')); src = {p: open(p).read() for p in glob.glob('Sources/*.swift')}; bad = []
for k, v in w.items():
    if len(v) != 4 or not all(v): bad.append(f'{k}: needs four texts')
    if len({x.count('{0}') for x in v}) > 1 or len({x.count(chr(10)) for x in v}) > 1: bad.append(f'{k}: different placeholders')
used = set()
for p, s in src.items():
    code = '\n'.join(re.sub(r'(^|\s)//.*$', '', l) for l in s.split('\n'))
    used |= {i for i in re.findall(r'"([a-zA-Z]+(?:\.[a-zA-Z0-9]+)?)"', code) if i in w}
    for i in re.findall(r'T\("([^"\\\\]+)"', code):
        if i not in w: bad.append(f'{p}: {i} is not in the table')
    for t in re.findall(r'"([^"]*[\u3040-\u30ff\u4e00-\u9fff][^"]*)"', code):
        if t != '字': bad.append(f'{p}: still has {t}')
made = [('act.', 'Prefs'), ('tool.', 'Mark'), ('tab.', 'Settings'), ('scroll.', 'Scroller')]   # 這幾組的編號是組出來的
for k in w:
    if k not in used and not any(k.startswith(a) for a, _ in made): bad.append(f'{k}: never used')
print('\n'.join(bad) or f'ok: {len(w)} texts in 4 languages'); sys.exit(bool(bad))
