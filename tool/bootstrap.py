"""Install only the three standard Gradle wrapper files from your Flutter SDK."""
from pathlib import Path
from shutil import copy2, which
from subprocess import run
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[1]
wrapper = ["gradlew", "gradlew.bat", "gradle/wrapper/gradle-wrapper.jar"]
missing = [name for name in wrapper if not (root / "android" / name).is_file()]
if missing:
    flutter = which("flutter")
    if not flutter:
        raise SystemExit("Install Flutter 3.35.7 and add its bin directory to PATH.")
    with TemporaryDirectory() as tmp:
        seed = Path(tmp) / "wrapper_seed"
        run([flutter, "create", "--no-pub", "--platforms=android", str(seed)], check=True)
        for name in missing:
            dst = root / "android" / name
            dst.parent.mkdir(parents=True, exist_ok=True)
            source = seed / "android" / name
            if not source.is_file():
                cache = Path(flutter).resolve().parent / "cache" / "artifacts" / "gradle_wrapper"
                matches = list(cache.rglob(Path(name).name))
                if not matches:
                    raise SystemExit("Run flutter precache --android and retry.")
                source = matches[0]
            copy2(source, dst)
            if name == "gradlew":
                dst.chmod(dst.stat().st_mode | 0o111)
print("Android wrapper ready.")
