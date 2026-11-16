#!/usr/bin/env python3
"""CC0 에셋 다운로드 (Poly Haven / ambientCG).

tools/assets_manifest.json 에 적힌 에셋을 받아 게임에 들어가는 형태로 assets/ 에 넣는다.

  python3 tools/fetch_assets.py              # 없는 파일만 받는다
  python3 tools/fetch_assets.py --force      # 전부 다시 받는다
  python3 tools/fetch_assets.py --only asphalt_02
  python3 tools/fetch_assets.py --source-quality  # 원본(4K)도 assets_src/ 에 받는다 (커밋 금지 폴더)
  python3 tools/fetch_assets.py --check      # 네트워크 없이, 받아둔 파일이 목록과 맞는지만 검사

하는 일:
  1. 텍스처: 알베도 · 노멀(OpenGL) · ARM(AO/러프니스/메탈릭) 2K JPG → assets/textures/<id>/
     HDRI: 2K .hdr → assets/hdri/
  2. use 가 있는 텍스처마다 Godot 재질 assets/materials/<use>.tres (ORMMaterial3D, 월드 트라이플래너) 생성
  3. ASSETS_LICENSE.md 의 자동 생성 구간에 출처 · 작성자 · 라이선스 기록

표준 라이브러리만 쓴다. 받은 뒤에는 `godot --headless --path . --import` 로 임포트한다.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import sys
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MANIFEST = ROOT / "tools" / "assets_manifest.json"
LICENSE_FILE = ROOT / "ASSETS_LICENSE.md"
LICENSE_BEGIN = "<!-- fetch_assets:begin (자동 생성 — 직접 고치지 말 것) -->"
LICENSE_END = "<!-- fetch_assets:end -->"
USER_AGENT = "godot-asset-fetch/1.0"
POLYHAVEN_API = "https://api.polyhaven.com"
AMBIENTCG_API = "https://ambientcg.com/api/v2/full_json"

# 게임에 넣는 맵: (Poly Haven 키, 저장 접미사)
POLYHAVEN_MAPS = [("Diffuse", "diff"), ("nor_gl", "nor_gl"), ("arm", "arm")]
# ambientCG zip 안의 파일 접미사 → 저장 접미사
AMBIENTCG_MAPS = [("Color", "diff"), ("NormalGL", "nor_gl"), ("Roughness", "rough"), ("AmbientOcclusion", "ao")]


def http_get(url: str) -> bytes:
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(request, timeout=120) as response:
        return response.read()


def http_json(url: str) -> dict:
    return json.loads(http_get(url).decode("utf-8"))


def md5_of(path: Path) -> str:
    digest = hashlib.md5()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def download(url: str, dest: Path, md5: str | None, force: bool) -> bool:
    """파일을 받는다. 이미 있고 md5 가 맞으면 건너뛴다. 새로 받았으면 True."""
    if dest.exists() and not force and (md5 is None or md5_of(dest) == md5):
        return False
    dest.parent.mkdir(parents=True, exist_ok=True)
    data = http_get(url)
    if md5 is not None and hashlib.md5(data).hexdigest() != md5:
        raise RuntimeError(f"체크섬 불일치: {url}")
    dest.write_bytes(data)
    print(f"  받음 {dest.relative_to(ROOT)} ({len(data) / 1e6:.1f} MB)")
    return True


def texture_dir(asset: dict) -> Path:
    return ROOT / "assets" / "textures" / asset["id"]


def model_dir(asset: dict) -> Path:
    return ROOT / "assets" / "models" / asset["id"]


def expected_files(asset: dict) -> list[Path]:
    """이 에셋이 assets/ 에 남기는 파일 목록."""
    if asset["type"] == "hdri":
        return [ROOT / "assets" / "hdri" / f"{asset['id']}_{asset['resolution']}.hdr"]
    if asset["type"] == "model":
        return [model_dir(asset) / f"{asset['id']}_{asset['resolution']}.gltf"]
    suffixes = [s for _, s in (POLYHAVEN_MAPS if asset["source"] == "polyhaven" else AMBIENTCG_MAPS)]
    return [texture_dir(asset) / f"{asset['id']}_{suffix}_{asset['resolution']}.jpg" for suffix in suffixes]


# ---------- Poly Haven ----------

def fetch_polyhaven(asset: dict, force: bool, source_quality: bool) -> dict:
    asset_id, resolution = asset["id"], asset["resolution"]
    info = http_json(f"{POLYHAVEN_API}/info/{asset_id}")
    files = http_json(f"{POLYHAVEN_API}/files/{asset_id}")
    if asset["type"] == "model":
        # glTF 본체 + 딸린 파일(.bin, textures/*.jpg)을 같은 폴더 구조로 받는다.
        entry = files["gltf"][resolution]["gltf"]
        download(entry["url"], expected_files(asset)[0], entry.get("md5"), force)
        for relative, extra in entry.get("include", {}).items():
            download(extra["url"], model_dir(asset) / relative, extra.get("md5"), force)
    elif asset["type"] == "hdri":
        entry = files["hdri"][resolution]["hdr"]
        download(entry["url"], expected_files(asset)[0], entry.get("md5"), force)
        if source_quality:
            best = files["hdri"]["4k"]["exr"]
            download(best["url"], ROOT / "assets_src" / "hdri" / f"{asset_id}_4k.exr", best.get("md5"), force)
    else:
        for (key, _), dest in zip(POLYHAVEN_MAPS, expected_files(asset)):
            entry = files[key][resolution]["jpg"]
            download(entry["url"], dest, entry.get("md5"), force)
            if source_quality:
                best = files[key]["4k"]["png"]
                download(best["url"], ROOT / "assets_src" / "textures" / asset_id / Path(best["url"]).name, best.get("md5"), force)
    return {
        "name": info.get("name", asset_id),
        "authors": ", ".join(info.get("authors", {}).keys()) or "Poly Haven",
        "url": f"https://polyhaven.com/a/{asset_id}",
    }


# ---------- ambientCG ----------

def fetch_ambientcg(asset: dict, force: bool, source_quality: bool) -> dict:
    asset_id, resolution = asset["id"], asset["resolution"].upper()
    targets = expected_files(asset)
    if force or not all(path.exists() for path in targets):
        archive = zipfile.ZipFile(io.BytesIO(http_get(f"https://ambientcg.com/get?file={asset_id}_{resolution}-JPG.zip")))
        names = archive.namelist()
        for (key, _), dest in zip(AMBIENTCG_MAPS, targets):
            match = [name for name in names if name.endswith(f"_{key}.jpg")]
            if not match:
                continue  # AO 등은 없는 에셋도 있다
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(archive.read(match[0]))
            print(f"  받음 {dest.relative_to(ROOT)}")
    if source_quality:
        raw = ROOT / "assets_src" / "textures" / asset_id / f"{asset_id}_4K-PNG.zip"
        if force or not raw.exists():
            raw.parent.mkdir(parents=True, exist_ok=True)
            raw.write_bytes(http_get(f"https://ambientcg.com/get?file={asset_id}_4K-PNG.zip"))
    return {"name": asset_id, "authors": "ambientCG (Lennart Demes)", "url": f"https://ambientcg.com/a/{asset_id}"}


# ---------- Godot 재질 ----------

def write_material(asset: dict) -> Path | None:
    """use 이름으로 ORMMaterial3D(.tres)를 만든다. ambientCG 는 ARM 이 없어 StandardMaterial3D 로."""
    use = asset.get("use")
    if asset["type"] != "texture" or not use:
        return None
    by_suffix = {}
    for path in expected_files(asset):
        if path.exists():
            suffix = path.stem[len(asset["id"]) + 1: -(len(asset["resolution"]) + 1)]
            by_suffix[suffix] = "res://" + path.relative_to(ROOT).as_posix()
    scale = 1.0 / float(asset.get("tile_size", 2.0))
    lines = ['[gd_resource type="{type}" format=3]', ""]
    props = []
    index = 1
    def ext(path: str) -> str:
        nonlocal index
        lines.append(f'[ext_resource type="Texture2D" path="{path}" id="{index}"]')
        index += 1
        return f'ExtResource("{index - 1}")'
    material_type = "ORMMaterial3D" if "arm" in by_suffix else "StandardMaterial3D"
    if "diff" in by_suffix:
        props.append(f"albedo_texture = {ext(by_suffix['diff'])}")
    if "arm" in by_suffix:
        props.append(f"orm_texture = {ext(by_suffix['arm'])}")
    else:
        props.append("metallic = 0.0")
        if "rough" in by_suffix:
            props.append(f"roughness_texture = {ext(by_suffix['rough'])}")
        if "ao" in by_suffix:
            props.append("ao_enabled = true")
            props.append(f"ao_texture = {ext(by_suffix['ao'])}")
    if "nor_gl" in by_suffix:
        props.append("normal_enabled = true")
        props.append(f"normal_texture = {ext(by_suffix['nor_gl'])}")
    props += [
        f"uv1_scale = Vector3({scale:.4f}, {scale:.4f}, {scale:.4f})",
        "uv1_triplanar = true",
        "uv1_world_triplanar = true",
    ]
    lines[0] = lines[0].format(type=material_type)
    text = "\n".join(lines) + "\n\n[resource]\n" + f'resource_name = "{use}"\n' + "\n".join(props) + "\n"
    dest = ROOT / "assets" / "materials" / f"{use}.tres"
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(text, encoding="utf-8")
    return dest


# ---------- 라이선스 표 ----------

def update_license_table(rows: list[str]) -> None:
    text = LICENSE_FILE.read_text(encoding="utf-8")
    block = "\n".join([LICENSE_BEGIN, "", "| 에셋 | 출처 | 작성자 | 라이선스 | 경로 |", "|---|---|---|---|---|", *rows, "", LICENSE_END])
    if LICENSE_BEGIN in text and LICENSE_END in text:
        start = text.index(LICENSE_BEGIN)
        end = text.index(LICENSE_END) + len(LICENSE_END)
        text = text[:start] + block + text[end:]
    else:
        text = text.rstrip("\n") + "\n\n## 내려받은 에셋 (tools/fetch_assets.py)\n\n" + block + "\n"
    LICENSE_FILE.write_text(text, encoding="utf-8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--force", action="store_true", help="이미 있는 파일도 다시 받는다")
    parser.add_argument("--only", action="append", default=[], help="이 id 만 처리 (여러 번 가능)")
    parser.add_argument("--source-quality", action="store_true", help="원본(4K)도 assets_src/ 에 받는다")
    parser.add_argument("--check", action="store_true", help="받지 않고 파일이 다 있는지만 검사")
    args = parser.parse_args()

    assets = json.loads(MANIFEST.read_text(encoding="utf-8"))["assets"]
    if args.only:
        assets = [asset for asset in assets if asset["id"] in args.only]

    if args.check:
        missing = [path for asset in assets for path in expected_files(asset)
                   if not path.exists() and not path.stem.endswith(("_ao_" + asset["resolution"]))]
        for path in missing:
            print(f"없음: {path.relative_to(ROOT)}")
        print("모든 에셋이 있습니다." if not missing else f"{len(missing)}개 파일이 없습니다. tools/fetch_assets.py 를 실행하세요.")
        return 1 if missing else 0

    rows: list[str] = []
    failed: list[str] = []
    for asset in assets:
        print(f"{asset['id']} ({asset['source']}, {asset['type']})")
        try:
            fetch = fetch_polyhaven if asset["source"] == "polyhaven" else fetch_ambientcg
            meta = fetch(asset, args.force, args.source_quality)
            material = write_material(asset)
            if material is not None:
                print(f"  재질 {material.relative_to(ROOT)}")
            where = expected_files(asset)[0].parent.relative_to(ROOT).as_posix() + "/"
            rows.append(f"| {meta['name']} (`{asset['id']}`, {asset['resolution']}) | {meta['url']} | {meta['authors']} | CC0 1.0 | `{where}` |")
        except (urllib.error.URLError, KeyError, RuntimeError, zipfile.BadZipFile) as error:
            failed.append(asset["id"])
            print(f"  실패: {error}", file=sys.stderr)
    if rows and not args.only:
        update_license_table(rows)
    if failed:
        print(f"실패한 에셋: {', '.join(failed)}", file=sys.stderr)
        return 1
    print("완료. 이어서: godot --headless --path . --import")
    return 0


if __name__ == "__main__":
    sys.exit(main())
