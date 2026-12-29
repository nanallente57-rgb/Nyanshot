"""檢查文字表：四種語言都有、{0} 一致、程式用到的都在、沒有多的、原始碼裡沒有漏掉的介面文字"""
import glob, json, os, re, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')); sys.stdout.reconfigure(encoding='utf-8')
def read(p): return open(p, encoding='utf-8').read()
w = json.loads(read('Resources/words.json')); own = json.loads(read('windows/words.json')); src = {p: read(p) for p in glob.glob('Sources/*.swift') + glob.glob('windows/*.cs')}; bad = []
for name, table in (('', w), ('windows ', own)):   # windows/words.json 是 Windows 說法不同的，蓋過去
    for k, v in table.items():
        if len(v) != 4 or not all(v): bad.append(f'{name}{k}: needs four texts')
        if len({x.count('{0}') for x in v}) > 1 or len({x.count(chr(10)) for x in v}) > 1: bad.append(f'{name}{k}: different placeholders')
        if table is own and k in w and ('{0}' in v[0]) != ('{0}' in w[k][0]): bad.append(f'{name}{k}: {{0}} differs from the shared table')
for k, v in {**w, **own}.items():
    if any(m in x for x in v for m in ('⌘', '⌥', '⌃', '拷貝')) : own.get(k) and bad.append(f'windows {k}: Mac wording')
made = [('act.', 'Prefs'), ('tool.', 'Mark'), ('tab.', 'Settings'), ('scroll.', 'Scroller'), ('after.', 'Settings')]   # 這幾組的編號是組出來的
for mac in (True, False):
    table = w if mac else {**w, **own}; used = set()
    for p, s in src.items():
        if p.endswith('.swift') != mac: continue
        code = '\n'.join(re.sub(r'(^|\s)//.*$', '', l) for l in s.split('\n'))
        used |= {i for i in re.findall(r'"([a-zA-Z]+(?:\.[a-zA-Z0-9]+)?)"', code) if i in table}
        for i in re.findall(r'\bT\("([^"\\\\]+)"(?! \+)', code):
            if i not in table: bad.append(f'{p}: {i} is not in the table')
        for t in re.findall(r'"([^"]*[\u3040-\u30ff\u4e00-\u9fff][^"]*)"', code):
            if t != '字': bad.append(f'{p}: still has {t}')
    for k in w if mac else own:
        if k not in used and not any(k.startswith(a) for a, _ in made): bad.append(f'{"" if mac else "windows "}{k}: never used')
    if not mac:
        for k in used:   # Windows 用到的字不能是 Mac 的說法
            if any(m in x for x in table[k] for m in ('⌘', '⌥', '⌃', 'Mac', '拷貝', '選單列')) and k != 'about.credit': bad.append(f'windows {k}: Mac wording {table[k][0]}')
print('\n'.join(bad) or f'ok: {len(w)} texts in 4 languages, {len(own)} for Windows'); sys.exit(bool(bad))
