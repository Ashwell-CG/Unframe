import re, sys, os, json
# usage: serfields.py <jadx sources dir> <out.json>
# For each kotlinx PluginGeneratedSerialDescriptor("fq.Name", ...) collect following .addElement("field", ..) calls in same file.
root, out = sys.argv[1], sys.argv[2]
desc = re.compile(r'new [A-Za-z0-9_]+\("((?:com\.appostrophe|com\.scrl)[^"]+)", [A-Za-z0-9_]+, \d+\)')
elem = re.compile(r'\.[a-z]\("([A-Za-z_][A-Za-z0-9_]*)", (?:true|false)\)')
res = {}
for p in (l.strip() for l in sys.stdin):  # pre-filtered file list on stdin
        if not p:
            continue
        t = open(p, encoding='utf-8', errors='ignore').read()
        ms = list(desc.finditer(t))
        for i, m in enumerate(ms):
            end = ms[i + 1].start() if i + 1 < len(ms) else min(len(t), m.end() + 6000)
            fields = elem.findall(t[m.end():end])
            if fields and m.group(1) not in res:
                res[m.group(1)] = {'fields': fields, 'file': os.path.relpath(p, root)}
json.dump(res, open(out, 'w'), indent=1)
print(len(res), 'descriptors with fields')
