import re, sys
# usage: strs.py <regex> <files...>  -> unique printable strings (len>=6) matching regex
pat = re.compile(sys.argv[1])
for f in sys.argv[2:]:
    data = open(f, 'rb').read()
    hits = sorted({m.decode('ascii') for m in re.findall(rb'[\x20-\x7e]{6,}', data) if pat.search(m.decode('ascii'))})
    print(f'== {f} ({len(hits)})')
    for h in hits[:int(__import__("os").environ.get("LIM", "15"))]:
        print('  ' + h[:140])
