"""One command: build + deploy the web app to Vercel, then build the APK.

  python tool/deploy.py

The APK is saved in the project folder as FitNova-latest.apk (nothing is
written outside it). Run `git push` before or after; the web step always
redeploys from a fresh build, so Vercel never serves unbuilt source.
"""
import os
import shutil
import subprocess
import sys
import time
import urllib.request

ADDRESS = "https://fitnova-xi.vercel.app"
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
os.chdir(ROOT)
py = sys.executable
npx = shutil.which("npx")
env = dict(os.environ, PYTHONIOENCODING="utf-8")


def run(*cmd, **kw):
    subprocess.run(list(cmd), check=True, **kw)


def clean():
    shutil.rmtree("build", ignore_errors=True)


# 1. Web build and Vercel deployment.
clean()
run(py, "tool/release.py", "web", ADDRESS)
time.sleep(10)
run(npx, "--yes", "vercel@latest", "deploy", "--prod", "--yes",
    cwd="build/web", env=env)
for path in ("/", "/main.dart.js", "/assets/.env"):
    code = urllib.request.urlopen(ADDRESS + path).status
    print(path, code)
    assert code == 200
assert b"AIza" not in urllib.request.urlopen(ADDRESS + "/main.dart.js").read()

# 2. APK, kept inside the project folder.
clean()
run(py, "tool/release.py", "apk", ADDRESS)
shutil.copyfile("build/app/outputs/flutter-apk/app-release.apk",
                "FitNova-latest.apk")
clean()
print("APK:", os.path.abspath("FitNova-latest.apk"))
