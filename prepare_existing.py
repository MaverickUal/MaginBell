"""Prepare an existing Android APK for classroom testing. No Flutter or Gradle invocation."""
import os
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

def phone_abis(apk):
    with zipfile.ZipFile(apk) as archive:
        names = set(archive.namelist())
        return [a for a in ('arm64-v8a','armeabi-v7a') if 'lib/'+a+'/libflutter.so' in names]

def tools_dir(root):
    local = root/'android/local.properties'
    properties = local.read_text(encoding='utf-8-sig') if local.exists() else ''
    match = re.search(r'^sdk\.dir\s*=\s*(.+)$', properties, re.M)
    path = match[1].strip().replace('\\\\','\\').replace('\\:',':') if match else ''
    sdk = Path(path or os.getenv('ANDROID_HOME') or Path(os.environ['LOCALAPPDATA'])/'Android/Sdk')
    dirs = (d for d in (sdk/'build-tools').iterdir() if re.fullmatch(r'\d+\.\d+\.\d+',d.name))
    for d in sorted(dirs,key=lambda p:tuple(map(int,p.name.split('.'))),reverse=True):
        if (d/'lib/apksigner.jar').exists() and (d/'aapt.exe').exists():
            return d
    raise ValueError('Android SDK Build-Tools could not be located.')

def output(command):
    return subprocess.run(command,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,errors='replace')

def main():
    root = Path(__file__).resolve().parent
    if not (root/'pubspec.yaml').exists():
        raise ValueError('Put both extracted files beside pubspec.yaml, then double-click again.')
    folder = root/'build/app/outputs/flutter-apk'
    candidates = [folder/name for name in ('app-release.apk','app-debug.apk') if (folder/name).is_file()]
    if not candidates:
        raise ValueError('No existing APK is in build/app/outputs/flutter-apk.')
    tools = tools_dir(root)
    java = next((p for p in [Path(r'C:\Program Files\Java\jdk-17\bin\java.exe'), Path(os.getenv('JAVA_HOME',''))/'bin/java.exe',Path(shutil.which('java') or 'missing-java')] if p.is_file()),None)
    if java is None: raise ValueError('Java could not be found.')
    signer = [str(java),'-jar',str(tools/'lib/apksigner.jar')]
    notes = []
    destination = root/'class-share'
    destination.mkdir(exist_ok=True)
    for source in candidates:
        print('Checking '+source.name+' ...',flush=True)
        abis = phone_abis(source)
        if 'arm64-v8a' not in abis:
            notes.append(source.name+' lacks ARM64 Flutter support.'); continue
        info = output([str(tools/'aapt.exe'),'dump','badging',str(source)])
        if info.returncode or "package: name='app.marginbell.organizer'" not in info.stdout:
            notes.append(source.name+' did not pass Android package inspection.'); continue
        with tempfile.TemporaryDirectory(dir=destination) as temp:
            ready = Path(temp)/'ready.apk'
            verify = output(signer+['verify',str(source)])
            if verify.returncode == 0:
                shutil.copyfile(source,ready)
            else:
                unsigned = any(t in verify.stdout.lower() for t in ['no signatures','no certificates','missing meta-inf/manifest.mf'])
                if not unsigned:
                    notes.append(source.name+' failed signature verification: '+verify.stdout.strip()); continue
                key = Path(os.getenv('ANDROID_USER_HOME') or Path.home()/'.android')/'debug.keystore'
                if not key.is_file():
                    notes.append(source.name+' needs signing; existing Android debug keystore was not found.'); continue
                print('Signing a separate copy with your existing Android debug key ...',flush=True)
                result = output(signer+['sign','--ks',str(key),'--ks-key-alias','androiddebugkey','--ks-pass','pass:android','--key-pass','pass:android','--out',str(ready),str(source)])
                if result.returncode:
                    notes.append(result.stdout.strip()); continue
            check = output(signer+['verify','--print-certs',str(ready)])
            if check.returncode: raise ValueError(check.stdout)
            name = destination/'Marginbell-Class.apk'
            os.replace(ready,name)
            print('Verified signed APK from',source.name,'with',', '.join(abis))
            for line in info.stdout.splitlines():
                if line.startswith('sdkVersion:'): print('Minimum Android API:',line.split(':',1)[1])
            print('Share this file:',name,flush=True)
            os.startfile(str(destination))
            return
    raise ValueError('\n'.join(notes))

if __name__ == '__main__':
    try: main()
    except (OSError,ValueError,zipfile.BadZipFile) as exc: sys.exit('Could not prepare APK: '+str(exc))
