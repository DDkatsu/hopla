#!/usr/bin/env python3
"""ゲームの訳の抜けを調べる / Check a game's translations (lang/<code>.lua)

  python3 tools/game_lang.py games/PetalDrop

スクリプトの tr("…") と、シーンの文字のオブジェクト (type = "text") の text を集めて、
lang/<言語>.lua ごとに 訳が無い文 (MISSING) と もう使っていない文 (UNUSED) を出す。
{1} {2} の数が元の文と違う訳も (FORMAT) 知らせる。抜けが無ければ終わりの値は 0。
"""
import glob, os, re, sys

STR = r'"((?:[^"\\\n]|\\.)*)"'

def unesc(s):
    out, i = [], 0
    while i < len(s):
        c = s[i]
        if c == '\\' and i + 1 < len(s):
            n = s[i + 1]
            out.append({'n': '\n', 't': '\t', '"': '"', '\\': '\\', "'": "'"}.get(n, n)); i += 2
        else:
            out.append(c); i += 1
    return ''.join(out)

def source_keys(game):
    keys = {}
    for p in sorted(glob.glob(os.path.join(game, 'scripts', '**', '*.lua'), recursive=True)) + \
             sorted(glob.glob(os.path.join(game, '*.lua'))):
        txt = open(p, encoding='utf-8-sig').read()
        for m in re.finditer(r'\btr\(\s*' + STR, txt):
            keys.setdefault(unesc(m.group(1)), os.path.relpath(p, game))
    for p in sorted(glob.glob(os.path.join(game, 'scenes', '*.lua'))):
        txt = open(p, encoding='utf-8-sig').read()
        for line in txt.splitlines():
            if re.search(r'type\s*=\s*"text"', line):
                m = re.search(r'\btext\s*=\s*' + STR, line)
                if m and m.group(1).strip():
                    keys.setdefault(unesc(m.group(1)), os.path.relpath(p, game))
    return keys

def all_literals(game):   # スクリプトに出てくる文字 (tr(b.label) のように、あとで訳す文も「使っている」に数える)
    s = set()
    for p in glob.glob(os.path.join(game, '**', '*.lua'), recursive=True):
        if os.sep + 'lang' + os.sep in p: continue
        for m in re.finditer(STR, open(p, encoding='utf-8-sig').read()):
            s.add(unesc(m.group(1)))
    return s

def lang_keys(path):
    txt = open(path, encoding='utf-8-sig').read()
    d = {}
    for m in re.finditer(r'\[\s*' + STR + r'\s*\]\s*=\s*' + STR, txt):
        d[unesc(m.group(1))] = unesc(m.group(2))
    return d

def main():
    if len(sys.argv) < 2:
        print(__doc__); return 2
    game = sys.argv[1]
    keys = source_keys(game)
    lits = all_literals(game)
    bad = 0
    files = sorted(glob.glob(os.path.join(game, 'lang', '*.lua')))
    if not files:
        print('lang/ に訳のファイルがありません / no lang/*.lua'); return 1
    for f in files:
        code = os.path.basename(f)[:-4]
        d = lang_keys(f)
        for k in keys:
            if k not in d:
                print('MISSING\t%s\t%s\t(%s)' % (code, k.replace('\n', '\\n'), keys[k])); bad += 1
            elif sorted(re.findall(r'\{\d+\}', k)) != sorted(re.findall(r'\{\d+\}', d[k])):
                print('FORMAT\t%s\t%s' % (code, k.replace('\n', '\\n'))); bad += 1
        for k in d:
            if k not in keys and k not in lits:
                print('UNUSED\t%s\t%s' % (code, k.replace('\n', '\\n')))
    print('%s: %d 文 / %d 言語 / 抜け %d' % (os.path.basename(os.path.normpath(game)), len(keys), len(files), bad))
    return 1 if bad else 0

sys.exit(main())
