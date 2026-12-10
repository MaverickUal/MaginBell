"""Update your local Marginbell project. Run from the folder containing pubspec.yaml."""
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile

root = Path.cwd()
if not (root / 'pubspec.yaml').is_file():
    sys.exit('Copy the extracted update files beside Marginbell pubspec.yaml and try again.')
(widget_edits, widget_files), feature_edits = json.loads(Path(__file__).with_name('payload.json').read_text(encoding='utf-8'))
pending = {}
def read(name):
    return pending[name] if name in pending else (root/name).read_text(encoding='utf-8-sig')
def merge(edits):
    for name, chunks in edits.items():
        original = read(name)
        text = original
        for old, new in chunks:
            if new in text:
                continue
            if text.count(old) != 1:
                sys.exit('Could not safely merge local changes in ' + name + '. No project files were changed.')
            text = text.replace(old, new, 1)
        if text != original:
            pending[name] = text

if not (root/'lib/src/home_widget.dart').exists():
    merge(widget_edits)
    for name,text in widget_files.items():
        if (root/name).exists() and read(name) != text:
            sys.exit('Existing native widget files differ. No project files were changed.')
        pending[name] = text
merge(feature_edits)
if not pending:
    print('These features are already installed.')
    sys.exit(0)
with tempfile.TemporaryDirectory() as temporary:
    backup = Path(temporary)
    for name in pending:
        if (root/name).exists():
            (backup/name).parent.mkdir(parents=True,exist_ok=True)
            shutil.copy2(root/name,backup/name)
    with tempfile.NamedTemporaryFile(prefix='marginbell-before-features-',suffix='.zip',dir=root,delete=False) as f:
        archive = Path(f.name)
    import zipfile
    with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED) as z:
        for p in backup.rglob('*'):
            if p.is_file(): z.write(p,p.relative_to(backup))
    written = []
    try:
        for name, text in pending.items():
            p = root/name
            p.parent.mkdir(parents=True,exist_ok=True)
            with tempfile.NamedTemporaryFile(mode='w',encoding='utf-8',dir=p.parent,delete=False) as f:
                f.write(text)
            os.replace(f.name,p)
            written.append(name)
    except BaseException:
        for name in reversed(written):
            if (backup/name).exists(): shutil.copy2(backup/name,root/name)
            else: (root/name).unlink()
        raise
print('Features installed. Previous files:',archive.name)
