# Extract an LHA archive: python3 -I unlha.py archive.lha outdir
import sys, os, lhafile
a = lhafile.LhaFile(sys.argv[1])
for i in a.infolist():
    n = i.filename.replace('\\', '/')
    if n.endswith('/'): continue
    p = os.path.join(sys.argv[2], n)
    os.makedirs(os.path.dirname(p) or '.', exist_ok=True)
    open(p, 'wb').write(a.read(i.filename))
    print(n, i.file_size)
