"""Sube el APK y el instalador de Windows al bucket releases de Supabase y
registra la versión en app_versions, que la app consulta al abrirse.

Lo corre el workflow Release. Lee del entorno SUPABASE_URL, SERVICE_KEY,
VERSION y BUILD.
"""

import argparse
import hashlib
import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path

BUCKET = "releases"


def main() -> None:
    args = parse_args()
    base = os.environ["SUPABASE_URL"].rstrip("/")
    key = os.environ["SERVICE_KEY"]
    version = os.environ["VERSION"]
    build = int(os.environ["BUILD"])
    stem = f"{version}-b{build}"

    apk = publish_file(base, key, args.apk, f"android/gestor-vehiculos-{stem}.apk")
    setup = publish_file(base, key, args.setup, f"windows/GestorVehiculos_Setup-{stem}.exe")
    register_version(base, key, {
        "version": version,
        "build_number": build,
        "notes": read_notes(args.notes),
        "apk_url": apk["url"],
        "apk_sha256": apk["sha256"],
        "apk_size": apk["size"],
        "setup_url": setup["url"],
        "setup_sha256": setup["sha256"],
        "setup_size": setup["size"],
    })
    print(f"Versión {version}+{build} publicada")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("--apk", type=Path, required=True)
    parser.add_argument("--setup", type=Path, required=True)
    parser.add_argument("--notes", type=Path, required=True)
    return parser.parse_args()


def publish_file(base: str, key: str, path: Path, object_path: str) -> dict:
    """Sube el archivo y confirma que la URL pública devuelve los mismos bytes."""
    data = path.read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    send(
        f"{base}/storage/v1/object/{BUCKET}/{object_path}",
        key,
        data,
        {"Content-Type": "application/octet-stream", "x-upsert": "true"},
    )
    public_url = f"{base}/storage/v1/object/public/{BUCKET}/{object_path}"
    with urllib.request.urlopen(public_url, timeout=120) as response:
        if hashlib.sha256(response.read()).hexdigest() != digest:
            sys.exit(f"La URL pública de {object_path} no devuelve el archivo subido")
    print(f"{object_path}: {len(data)} bytes, sha256 {digest}")
    return {"url": public_url, "sha256": digest, "size": len(data)}


def register_version(base: str, key: str, row: dict) -> None:
    send(
        f"{base}/rest/v1/app_versions?on_conflict=build_number",
        key,
        json.dumps(row).encode(),
        {
            "Content-Type": "application/json",
            "Prefer": "resolution=merge-duplicates,return=minimal",
        },
    )


def read_notes(path: Path) -> str | None:
    text = path.read_text(encoding="utf-8")
    text = re.sub(r"-----BEGIN PGP SIGNATURE-----.*", "", text, flags=re.S).strip()
    return text or None


def send(url: str, key: str, body: bytes, headers: dict) -> None:
    request = urllib.request.Request(
        url,
        data=body,
        method="POST",
        headers={"apikey": key, "Authorization": f"Bearer {key}", **headers},
    )
    try:
        urllib.request.urlopen(request, timeout=300).close()
    except urllib.error.HTTPError as error:
        sys.exit(f"{url.split('?')[0]} respondió HTTP {error.code}: {error.read().decode(errors='replace')}")


if __name__ == "__main__":
    main()
