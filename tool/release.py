"""Builds FitNova for release without the secret keys.

  python tool/release.py web https://your-app.vercel.app
  python tool/release.py apk https://your-app.vercel.app

The address is where the Gemini server function is deployed. The web build is
written to build/web, ready for `vercel deploy`.
"""
import io
import os
import shutil
import subprocess
import sys

PUBLIC = ("SUPABASE_URL", "SUPABASE_ANON_KEY", "SERVER_CLIENT_ID")

os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
target, address = sys.argv[1], sys.argv[2].rstrip("/")
assert target in ("web", "apk") and address.startswith("https://")

with io.open(".env", "rb") as f:
    original = f.read()

lines = [
    line.strip()
    for line in original.decode("utf-8-sig").splitlines()
    if line.split("=", 1)[0].strip() in PUBLIC
]
lines.append(f"GEMINI_PROXY_URL={address}/api/gemini")

command = ["build", "web", "--release"] if target == "web" else [
    "build", "apk", "--release"]
try:
    with io.open(".env", "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    subprocess.run([shutil.which("flutter"), *command], check=True)
finally:
    with io.open(".env", "wb") as f:
        f.write(original)

if target == "web":
    shutil.copytree("vercel", "build/web", dirs_exist_ok=True,
                    ignore=shutil.ignore_patterns(".env.local"))
