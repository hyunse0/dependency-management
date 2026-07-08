import sys, zipfile, shutil, os
from pathlib import Path

def fix(whl_path):
    whl = Path(whl_path)
    tmp = whl.with_suffix('.whl.tmp')
    changed = False
    with zipfile.ZipFile(whl, 'r') as zin, zipfile.ZipFile(tmp, 'w', zipfile.ZIP_DEFLATED) as zout:
        for item in zin.infolist():
            data = zin.read(item.filename)
            if item.filename.endswith('.dist-info/METADATA'):
                text = data.decode('utf-8')
                if 'License-Expression:' in text and 'Metadata-Version: 2.1' in text:
                    text = text.replace('Metadata-Version: 2.1', 'Metadata-Version: 2.4', 1)
                    data = text.encode('utf-8')
                    changed = True
            zout.writestr(item, data)
    if changed:
        shutil.move(tmp, whl)
        print(f"FIXED: {whl.name}")
    else:
        os.remove(tmp)

for p in sys.argv[1:]:
    fix(p)
