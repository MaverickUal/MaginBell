"""Build and verify one Android classroom APK using the local project and debug key."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

ABIS = ('armeabi-v7a', 'arm64-v8a', 'x86_64')
PACKAGE = 'app.marginbell.organizer'


def verify_architectures(apk):
    with zipfile.ZipFile(apk) as archive:
        names = set(archive.namelist())
        missing = [abi for abi in ABIS if f'lib/{abi}/libflutter.so' not in names]
        if missing:
            raise ValueError('The APK is missing Flutter libraries for ' + ', '.join(missing))


def android_tools(sdk):
    root = sdk / 'build-tools'
    if not root.is_dir():
        raise ValueError('Open Android Studio SDK Manager and install Android SDK Build-Tools.')
    versions = sorted((p for p in root.iterdir() if re.fullmatch(r'\d+\.\d+\.\d+', p.name)),
                      key=lambda p: tuple(map(int, p.name.split('.'))), reverse=True)
    for folder in versions:
        if (folder/'aapt.exe').is_file() and (folder/'lib/apksigner.jar').is_file():
            return folder
    raise ValueError('Could not locate aapt.exe and apksigner.jar in Android SDK Build-Tools.')


def main():
    root = Path(__file__).resolve().parent
    if not (root/'pubspec.yaml').is_file():
        raise ValueError('Extract both files beside pubspec.yaml in your working Marginbell project.')
    os.chdir(root)
    config = root/'android/app/google-services.json'
    if not config.exists():
        print('Firebase config is missing. Add android/app/google-services.json for classmate sign-in.')
        return 1
    cfg = json.loads(config.read_text(encoding='utf-8-sig'))
    if not any(c.get('client_info', {}).get('android_client_info', {}).get('package_name') == PACKAGE
               for c in cfg.get('client', [])):
        raise ValueError('This Firebase file does not contain the Marginbell Android package.')
    local = root/'android/local.properties'
    props = {}
    if local.exists():
        for line in local.read_text(encoding='utf-8-sig').splitlines():
            k, sep, v = line.partition('=')
            if sep:
                props[k.strip()] = v.strip().replace(chr(92)*2, chr(92)).replace(chr(92)+':', ':')
    sdk = Path(props.get('sdk.dir') or os.environ.get('ANDROID_HOME') or
               str(Path(os.environ['LOCALAPPDATA'])/'Android/Sdk'))
    tools = android_tools(sdk)
    flutter = shutil.which('flutter') or str(Path(props.get('flutter.sdk', ''))/'bin/flutter.bat')
    if not Path(flutter).is_file():
        raise ValueError('Flutter was not found. Open the working project in Android Studio and run it once.')
    java = next((p for p in [
        Path(r'C:\Program Files\Java\jdk-17\bin\java.exe'),
        Path(os.environ.get('JAVA_HOME', ''))/'bin/java.exe',
        Path(shutil.which('java') or 'java.exe'),
    ] if p.is_file()), None)
    if java is None:
        raise ValueError('Could not find Java. Set JAVA_HOME to your installed JDK.')
    print('Building one debug-signed classroom APK for ARM32, ARM64 and x86-64.', flush=True)
    subprocess.run([flutter, 'build', 'apk', '--debug', '--target-platform=android-arm,android-arm64,android-x64'],
                   check=True, env=dict(os.environ, JAVA_HOME=str(java.parent.parent)))
    apk = root/'build/app/outputs/flutter-apk/app-debug.apk'
    verify_architectures(apk)
    subprocess.run([str(java), '-jar', str(tools/'lib/apksigner.jar'), 'verify', '--verbose', str(apk)], check=True)
    info = subprocess.check_output([str(tools/'aapt.exe'), 'dump', 'badging', str(apk)], encoding='utf-8', errors='replace')
    package = re.search(r"^package: name='([^']+)'", info, re.M)
    minimum = re.search(r"^sdkVersion:'(\d+)'", info, re.M)
    if not package or package[1] != PACKAGE or not minimum:
        raise ValueError('The Android package ID or minimum Android API could not be verified.')
    target = root/'class-share/Marginbell-Class.apk'
    target.parent.mkdir(exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=target.parent, delete=False) as f:
        staging = Path(f.name)
    try:
        shutil.copyfile(apk, staging)
        staging.replace(target)
    finally:
        staging.unlink(missing_ok=True)
    print('Verified signature and three Flutter architectures. Minimum API in APK:', minimum[1])
    print('Send this file to your Android classmates:', target)
    os.startfile(str(target.parent))
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main())
    except (OSError, ValueError, subprocess.CalledProcessError, zipfile.BadZipFile) as exc:
        sys.exit('Build or verification failed: ' + str(exc))
