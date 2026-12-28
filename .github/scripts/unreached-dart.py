"""Print lib/ Dart files that lib/main.dart never reaches by import, export or part."""
import os,re,sys
root='lib'
pat=re.compile(r"""^\s*(?:import|export|part)\s+'([^']+)'""",re.M)
cond=re.compile(r"""if\s*\([^)]*\)\s*'([^']+)'""")
seen=set(); todo=['lib/main.dart']
while todo:
    f=os.path.normpath(todo.pop())
    if f in seen or not os.path.exists(f): continue
    seen.add(f)
    src=open(f,encoding='utf-8').read()
    for u in pat.findall(src)+cond.findall(src):
        if u.startswith('package:mornye/'): p='lib/'+u[len('package:mornye/'):]
        elif u.startswith('package:') or u.startswith('dart:'): continue
        else: p=os.path.join(os.path.dirname(f),u)
        todo.append(p)
for d,_,fs in os.walk(root):
    for n in fs:
        p=os.path.normpath(os.path.join(d,n))
        if n.endswith('.dart') and p not in seen and not p.startswith('lib/l10n/'): print(p)
