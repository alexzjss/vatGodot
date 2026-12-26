import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { dequantize } from '@gltf-transform/functions';
import { MeshoptDecoder } from 'meshoptimizer';
import sharp from 'sharp';

const [source, destination, look] = process.argv.slice(2);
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
if (look === '--web-look') {
  for (const mesh of root.listMeshes()) {
    for (const primitive of mesh.listPrimitives()) {
      const materials = primitive.getAttribute('_MAT');
      if (!materials || primitive.getAttribute('TEXCOORD_1') || primitive.getAttribute('TEXCOORD_2')) continue;
      const count = materials.getCount();
      const kinds = new Float32Array(count * 2);
      for (let i = 0; i < count; i++) {
        // In Blender/FBX, V = 1 - glTF V. V=1 is the VAT surface channel marker.
        kinds.set([materials.getScalar(i), 0], i * 2);
      }
      const buffer = materials.getBuffer();
      const uv = (name, array) => document.createAccessor(name, buffer).setType('VEC2').setArray(array);
      if (!primitive.getAttribute('TEXCOORD_0'))
        primitive.setAttribute('TEXCOORD_0', uv('Base UV', new Float32Array(count * 2)));
      primitive.setAttribute('TEXCOORD_1', uv('VAT Surface', kinds));
    }
  }
}
for (const node of root.listNodes()) {
  const skin = node.getSkin(), mesh = node.getMesh();
  if (!skin || !mesh) continue;
  const joints = skin.getInverseBindMatrices()?.getArray();
  if (!joints || joints[0] || joints[1] || joints[2]) continue;
  const pointOnly = mesh.listPrimitives().every((primitive) => {
    const positions = primitive.getAttribute('POSITION');
    return positions && positions.getMin([]).every((value, i) => value === positions.getMax([])[i]);
  });
  if (pointOnly) {
    console.log(`Ignorando malha colapsada sem superfície: ${node.getName()}`);
    node.dispose();
    if (mesh.listParents().every((parent) => parent === root)) mesh.dispose();
    if (skin.listParents().every((parent) => parent === root)) skin.dispose();
  }
}
const legacyExtensions = new Set(['EXT_meshopt_compression', 'EXT_texture_webp', 'KHR_mesh_quantization']);
for (const extension of root.listExtensionsUsed()) {
  if (legacyExtensions.has(extension.extensionName)) extension.dispose();
}
await io.write(destination, document);
console.log('GLB compatível com Blender: meshopt e quantização decodificados, WebP convertido para PNG.');
