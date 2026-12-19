#!/usr/bin/env python3
# テキストファイルを C の文字列にする
#   embed.py prelude <in.lua> <out.inc>          → static const char PRELUDE[]
#   embed.py lang <out.inc> <a.lua> <b.lua> ...   → static const char *LANG_FILES[] (NULL で終わる)
import sys
def cstr(src):
    out = ''
    for line in src.split('\n'):
        out += '"' + line.replace('\\', '\\\\').replace('"', '\\"').replace('??', '?\\?') + '\\n"\n'
    return out
if sys.argv[1] == 'prelude':
    src = open(sys.argv[2], encoding='utf-8').read()
    open(sys.argv[3], 'w', encoding='utf-8').write('// generated from prelude.lua\nstatic const char PRELUDE[] =\n' + cstr(src) + ';\n')
else:
    parts = ['// generated from lang/*.lua\nstatic const char *LANG_FILES[] = {\n']
    for p in sys.argv[3:]:
        parts.append(cstr(open(p, encoding='utf-8').read()) + ',\n')
    parts.append('NULL };\n')
    open(sys.argv[2], 'w', encoding='utf-8').write(''.join(parts))
