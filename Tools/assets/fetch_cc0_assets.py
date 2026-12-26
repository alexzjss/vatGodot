"""List or download CC0 PBR textures from ambientCG and Poly Haven."""

import argparse
import json
from pathlib import Path
import re
import shutil
from urllib.parse import parse_qs, unquote, urlencode, urlparse
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[2]
USER_AGENT = "VAT asset pipeline (asset development)"
LICENSE = "https://creativecommons.org/publicdomain/zero/1.0/"
PROVIDERS = {
    "ambientcg": ("https://ambientcg.com/view?id=", "https://docs.ambientcg.com/license/"),
    "polyhaven": ("https://polyhaven.com/a/", "https://polyhaven.com/license"),
}
POLY_MAPS = ("Diffuse", "nor_gl", "Rough", "Metal", "AO", "Displacement")


def request(url):
    if urlparse(url).scheme != "https":
        raise ValueError(f"URL não usa HTTPS: {url}")
    return urlopen(Request(url, headers={"User-Agent": USER_AGENT}), timeout=60)


def get_json(url):
    with request(url) as response:
        return json.load(response)


def ambient_files(asset):
    query = urlencode({"id": asset, "include": "downloadData"})
    data = get_json(f"https://ambientcg.com/api/v2/full_json?{query}")
    match = next(
        (item for item in data["foundAssets"] if item["assetId"].casefold() == asset.casefold()),
        None,
    )
    if match is None or match.get("dataType") != "Material":
        raise ValueError("material ambientCG não encontrado")
    zips = []
    for folder in match.get("downloadFolders", {}).values():
        for item in folder.get("downloadFiletypeCategories", {}).get("zip", {}).get("downloads", []):
            if re.fullmatch(r"[1-9][0-9]*K-(JPG|PNG)", item.get("attribute", "")):
                zips.append((item["attribute"], item["fullDownloadPath"], item["size"]))
    return zips


def poly_haven_files(asset):
    data = get_json(f"https://api.polyhaven.com/files/{asset}")
    files = []
    for channel in POLY_MAPS:
        for resolution, formats in data.get(channel, {}).items():
            for extension, item in formats.items():
                if extension in {"jpg", "png"}:
                    files.append((f"{resolution.upper()}-{extension.upper()}/{channel}", item["url"], item["size"]))
    return files


def download(output, url, size):
    name = Path(unquote(urlparse(url).path)).name
    if urlparse(url).netloc == "ambientcg.com":
        name = parse_qs(urlparse(url).query)["file"][0]
    if not re.fullmatch(r"[A-Za-z0-9_.-]+\.(zip|jpg|png)", name, re.IGNORECASE):
        raise ValueError(f"nome de arquivo inesperado: {name}")
    target = output / name
    if target.is_file() and target.stat().st_size == size:
        return name
    temporary = target.with_suffix(target.suffix + ".part")
    try:
        with request(url) as response, temporary.open("wb") as handle:
            shutil.copyfileobj(response, handle)
        if temporary.stat().st_size != size:
            raise ValueError(f"tamanho inesperado: {name}")
        temporary.replace(target)
    finally:
        temporary.unlink(missing_ok=True)
    return name


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("provider", choices=PROVIDERS)
    parser.add_argument("asset")
    parser.add_argument("--resolution", type=str.upper, default="1K")
    parser.add_argument("--format", choices=("jpg", "png"), default="jpg")
    parser.add_argument("--out", type=Path, default=ROOT / "AssetDownloads")
    parser.add_argument("--list", action="store_true")
    args = parser.parse_args()
    if re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]*", args.asset) is None:
        parser.error("ID inválido")
    try:
        source, terms = PROVIDERS[args.provider]
        files = (ambient_files if args.provider == "ambientcg" else poly_haven_files)(args.asset)
        if not files:
            raise ValueError("nenhum mapa PBR encontrado")
        print(f"{source}{args.asset} | CC0 1.0 | {terms}")
        if args.list:
            print(" ".join(sorted({variant for variant, _, _ in files})))
            return

        variant = f"{args.resolution}-{args.format.upper()}"
        selected = [entry for entry in files if entry[0].split("/", 1)[0] == variant]
        if not selected:
            raise ValueError(f"variante {variant} indisponível; consulte --list")
        output = args.out / args.provider / args.asset / variant
        output.mkdir(parents=True, exist_ok=True)
        origins = []
        for _, url, size in selected:
            name = download(output, url, size)
            origins.append({"file": name, "url": url, "bytes": size})
            print(f"{name}: {size} bytes")
        provenance = {
            "asset": args.asset,
            "provider": args.provider,
            "source": source + args.asset,
            "license": "CC0-1.0",
            "licenseUrl": LICENSE,
            "providerTerms": terms,
            "files": origins,
        }
        (output / "source.json").write_text(json.dumps(provenance, indent=2) + "\n", encoding="utf-8")
        print(f"Origem: {output / 'source.json'}")
    except (OSError, ValueError, KeyError) as error:
        parser.exit(1, f"Erro ao obter material: {error}\n")


if __name__ == "__main__":
    main()
