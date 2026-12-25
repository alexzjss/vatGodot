import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { dequantize } from '@gltf-transform/functions';
import { MeshoptDecoder } from 'meshoptimizer';
import sharp from 'sharp';

const [source, destination] = process.argv.slice(2);
if (!source || !destination) {
  throw new Error('Uso: node normalize_glb.mjs ENTRADA.glb SAÍDA.glb');
}

await MeshoptDecoder.ready;
const io = new NodeIO()
  .registerExtensions(ALL_EXTENSIONS)
  .registerDependencies({ 'meshopt.decoder': MeshoptDecoder });
const document = await io.read(source);
const root = document.getRoot();
for (const texture of root.listTextures()) {
  if (texture.getMimeType() === 'image/webp') {
    texture.setImage(await sharp(texture.getImage()).png().toBuffer()).setMimeType('image/png');
  }
}
await document.transform(dequantize());
const legacyExtensions = new Set(['EXT_meshopt_compression', 'EXT_texture_webp', 'KHR_mesh_quantization']);
for (const extension of root.listExtensionsUsed()) {
  if (legacyExtensions.has(extension.extensionName)) extension.dispose();
}
await io.write(destination, document);
console.log('GLB compatível com Blender: meshopt e quantização decodificados, WebP convertido para PNG.');
