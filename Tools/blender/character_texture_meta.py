"""Create stable Unity metadata for character textures."""

from uuid import NAMESPACE_URL, uuid5


def metadata(path, folder=False, normal=False, repeat=False):
    if path.exists():
        return
    asset = str(path).split("/Characters", 1)[-1]
    guid = uuid5(NAMESPACE_URL, "vat-unity:character-textures:" + asset).hex
    if folder:
        data = "folderAsset: yes\nDefaultImporter:\n  externalObjects: {}\n"
    else:
        mode = 0 if repeat else 1
        data = (
            "TextureImporter:\n  internalIDToNameTable: []\n  externalObjects: {}\n"
            f"  serializedVersion: 12\n  mipmaps:\n    enableMipMap: 1\n    sRGBTexture: {int(not normal)}\n"
            f"  textureSettings:\n    serializedVersion: 2\n    filterMode: 2\n    aniso: 4\n"
            f"    wrapU: {mode}\n    wrapV: {mode}\n    wrapW: {mode}\n"
            f"  maxTextureSize: 2048\n  textureType: {int(normal)}\n  textureShape: 1\n"
        )
    path.write_text(f"fileFormatVersion: 2\nguid: {guid}\n{data}", encoding="utf-8")
