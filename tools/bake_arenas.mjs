import { mkdir, mkdtemp, readdir, rename, rm, writeFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { dirname, join, resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const NUM = '[+-]?(?:\\d+(?:\\.\\d*)?|\\.\\d+)(?:e[+-]?\\d+)?';
const RGB = `vec3\\(\\s*(${NUM})\\s*,\\s*(${NUM})\\s*,\\s*(${NUM})\\s*\\)`;
const skyMix = new RegExp(`mix\\(\\s*${RGB}\\s*,\\s*${RGB}\\s*,\\s*(hz\\b|smoothstep\\()`, 'i');
const rgb = v => v?.isColor ? [v.r, v.g, v.b] : null;
const channel = (u, ...keys) => keys.map(k => rgb(u[k]?.value)).find(Boolean) ?? null;

function surfaceCategory(o, m, arena, three) {
  const u = m.uniforms ?? {}, f = m.fragmentShader ?? '';
  if (m.defines?.CARD) return 'cel_tree';
  if (m.defines?.SEE) return 'cel_see';
  if (u.uPhase && /attribute\s+float\s+aMat\b/.test(m.vertexShader)) return 'cel_env';
  if (m.userData.interior || (m.side === three.BackSide && o.geometry.type === 'SphereGeometry' &&
    (o.renderOrder < 0 || /varying\s+vec3\s+d\b/.test(f)))) return 'sky_dome';
  if (m.userData.effect || o.isPoints || o.isLine || o.geometry.isInstancedBufferGeometry) return 'effect';
  const hints = [o.name, m.name, ...Object.keys(arena).filter(k => {
    const v = arena[k];
    return v === o || v === m || v === u;
  })].join(' ');
  if (/lava|magma|molten/i.test(hints) || /\b(lava|magma|molten)\b/i.test(f)) return 'surface_lava';
  if (/water|river|creek|\briv\b|cascata|\bmar\b|\bwet\b/i.test(hints) || u.uSwell ||
    /\b(reflect|refract)\s*\(|\bshallow,horizon\b|\bchurn\b|\bfloat moon=smoothstep\(\.55,\.0,abs\(a-2\.6\)\)/.test(f) ||
    (arena.constructor.name === 'Within' && m === arena.floorM) ||
    (u.a?.value?.isColor && u.b?.value?.isColor && (u.v || u.s))) return 'surface_water';
  if (/cloudM|seaM|nuvens/i.test(hints) || /\*billowAt\(|\blo,hi,hz\b/.test(f)) return 'surface_cloud';
  if (m.emissive?.getHex() || m.blending === three.AdditiveBlending ||
    (m.blending === three.CustomBlending && m.blendDst === three.OneFactor)) return 'emissive';
  return m.isShaderMaterial || m.transparent ? 'effect' : 'cel_env';
}

function skyInfo(domes) {
  const m = domes.find(({ o, m }) => o.visible && m.visible)?.m ?? domes[0]?.m;
  const u = m?.uniforms ?? {}, f = m?.fragmentShader ?? '';
  const is_interior = !m || !!m.userData.interior || (u.frame !== undefined && u.deep !== undefined);
  const match = f.match(skyMix);
  const horizonFirst = match?.[7] !== 'hz';
  const a = match?.slice(1, 4).map(Number), b = match?.slice(4, 7).map(Number);
  const zenith = channel(u, 'top', 'zenith', 'c') ?? (horizonFirst ? b : a) ?? null;
  const horizon = channel(u, 'low', 'horizon', 'deep', 'c') ?? (horizonFirst ? a : b) ?? null;
  const moonStrength = u.moonK ?? u.msize;
  const has_moon = !is_interior && (moonStrength ? moonStrength.value > 0 :
    /moonFace\(n|\bfloat\s+moon\s*=|\/\/\s*(the\s+)?moon\b/i.test(f));
  const has_stars = !is_interior && (u.stars ? u.stars.value > 0 :
    /starsAt\(n|\bstars?\b|\bstella\b/i.test(f) && (!zenith || zenith[0] * .3 + zenith[1] * .55 + zenith[2] * .15 < .11));
  return { is_interior, has_moon, has_stars, zenith, horizon };
}

function sceneLights(scene, G, three) {
  const lights = [];
  scene.traverseVisible(o => {
    if (!o.isLight) return;
    const position = o.getWorldPosition(new three.Vector3());
    const direction = o.target
      ? o.target.getWorldPosition(new three.Vector3()).sub(position).normalize().toArray() : null;
    lights.push({
      type: o.type, color: rgb(o.color), intensity: o.intensity, position: position.toArray(), direction,
      distance: o.distance ?? null, ...(o.groundColor ? { ground_color: rgb(o.groundColor) } : {}),
    });
  });
  // Os cenários atuais iluminam pela cor dos uniforms do cel.js, não com nós de luz.
  const toward = G.uSunDir.value;
  for (const [role, type, key] of [
    ['sun', 'DirectionalLight', 'uSunCol'], ['shade', 'AmbientLight', 'uShade'],
    ['deep', 'AmbientLight', 'uDeep'], ['rim', 'RimLight', 'uRimCol'],
  ]) {
    lights.push({
      type, role, color: rgb(G[key].value), intensity: 1, position: null,
      direction: role === 'sun' ? toward.clone().negate().toArray() : null, distance: null,
    });
  }
  return lights;
}

function sceneFog(scene, G) {
  const fog = scene.fog;
  if (fog?.isFogExp2) return { type: 'exponential', color: rgb(fog.color), density: fog.density };
  if (fog?.isFog) return { type: 'linear', color: rgb(fog.color), near: fog.near, far: fog.far, strength: 1 };
  const [near, far, strength] = G.uFog.value.toArray();
  return { type: 'cel', color: rgb(G.uFogCol.value), near, far, strength };
}

function primitiveFor({ doc, buffer, o, material, from, mode, start, count, three }) {
  const g = o.geometry;
  if (mode === 4 && !g.getAttribute('normal')) g.computeVertexNormals();
  const { position: p, normal: n, aColor, color, aMat, uv } = g.attributes;
  const c = aColor ?? (from.vertexColors ? color : null) ??
    (/\bq\s*=\s*c\b/.test(from.vertexShader) ? g.getAttribute('c') : null);
  const tint = from.color ?? channel(from.uniforms ?? {}, 'c', 'col', 'uCol', 'lo', 'a', 'deep') ?? [1, 1, 1];
  const [r, green, b] = rgb(tint) ?? tint;
  const [cr, cg, cb] = from.color ? [r, green, b] : [1, 1, 1];
  const copies = o.isInstancedMesh ? o.count : 1;
  const size = p.count * copies;
  const positions = new Float32Array(size * 3), normals = new Float32Array(size * 3);
  const colors = new Float32Array(size * 4);
  const uvs = uv || aMat ? new Float32Array(size * 2) : null;
  const mts = aMat ? new Float32Array(size * 2) : null;
  const matrix = new three.Matrix4(), normalMatrix = new three.Matrix3(), v = new three.Vector3();
  const instanceColor = new three.Color(1, 1, 1);
  let mirrored = o.matrixWorld.determinant() < 0;
  for (let i = 0; !mirrored && o.isInstancedMesh && i < copies; i++) {
    o.getMatrixAt(i, matrix);
    mirrored = matrix.determinant() < 0;
  }
  const indexed = g.index || start !== 0 || count !== p.count || from.side === three.BackSide || mirrored;
  const Index = size > 65535 ? Uint32Array : Uint16Array;
  const indices = indexed ? new Index(count * copies) : null;
  for (let i = 0; i < copies; i++) {
    if (o.isInstancedMesh) o.getMatrixAt(i, matrix);
    else matrix.identity();
    matrix.premultiply(o.matrixWorld);
    const back = from.side === three.BackSide, mirror = matrix.determinant() < 0;
    normalMatrix.getNormalMatrix(matrix);
    if (o.instanceColor) o.getColorAt(i, instanceColor);
    for (let j = 0; j < p.count; j++) {
      const at = i * p.count + j;
      v.fromBufferAttribute(p, j).applyMatrix4(matrix).toArray(positions, at * 3);
      if (n) v.fromBufferAttribute(n, j).applyNormalMatrix(normalMatrix);
      else v.set(0, 1, 0);
      if (!v.lengthSq()) v.set(0, 1, 0);
      if (back) v.negate();
      v.toArray(normals, at * 3);
      colors[at * 4] = instanceColor.r * (c ? c.getX(j) * cr : r);
      colors[at * 4 + 1] = instanceColor.g * (c ? c.getY(j) * cg : green);
      colors[at * 4 + 2] = instanceColor.b * (c ? c.getZ(j) * cb : b);
      colors[at * 4 + 3] = c?.itemSize === 4 ? c.getW(j) : 1;
      if (uv) {
        uvs[at * 2] = uv.getX(j);
        uvs[at * 2 + 1] = 1 - uv.getY(j);
      }
      if (mts) {
        const mt = aMat.getX(j);
        if (!Number.isInteger(mt) || mt < 0 || mt > 35) throw new Error(`aMat inválido: ${mt}`);
        mts[at * 2] = mt;
      }
    }
    if (indices) {
      const flip = mode === 4 && back !== mirror;
      for (let j = 0; j < count; j++) {
        const k = start + j + (flip ? (j % 3 === 1 ? 1 : j % 3 === 2 ? -1 : 0) : 0);
        indices[i * count + j] = i * p.count + (g.index ? g.index.getX(k) : k);
      }
    }
  }
  const accessor = (type, array) => doc.createAccessor().setBuffer(buffer).setType(type).setArray(array);
  const primitive = doc.createPrimitive().setMaterial(material).setMode(mode)
    .setAttribute('POSITION', accessor('VEC3', positions))
    .setAttribute('NORMAL', accessor('VEC3', normals))
    .setAttribute('COLOR_0', accessor('VEC4', colors));
  if (uvs) primitive.setAttribute('TEXCOORD_0', accessor('VEC2', uvs));
  if (mts) primitive.setAttribute('TEXCOORD_1', accessor('VEC2', mts));
  if (indices) primitive.setIndices(accessor('SCALAR', indices));
  return primitive;
}

function exportGeometry({ Document, scene, arena, id, three, preserveNames = false }) {
  const doc = new Document(), buffer = doc.createBuffer(), stage = doc.createScene(id);
  doc.getRoot().setDefaultScene(stage);
  const materials = new Map(), textures = new Map(), domes = [];
  let mesh_count = 0;
  scene.traverse(o => {
    if (!(o.isMesh || o.isPoints || o.isLine) || !o.geometry.attributes.position?.count ||
      (o.isInstancedMesh && !o.count)) return;
    const g = o.geometry, available = g.index?.count ?? g.attributes.position.count;
    const mode = o.isPoints ? 0 : o.isLineSegments ? 1 : o.isLineLoop ? 2 : o.isLine ? 3 : 4;
    const entries = Array.isArray(o.material)
      ? g.groups.map(group => [o.material[group.materialIndex], group.start, group.count])
      : [[o.material, 0, available]];
    for (const [m, offset, length] of entries) {
      const start = Math.max(offset, g.drawRange.start);
      const count = Math.min(available, offset + length, g.drawRange.start + g.drawRange.count) - start;
      if (!m || count <= 0) continue;
      // As posições dos meteoros, fumaça e aves do pátio existem só no vertex shader.
      if (id === 'courtyard' && m.isShaderMaterial && (
        (g.isInstancedBufferGeometry && g.getAttribute('a')?.isInstancedBufferAttribute) ||
        (m.uniforms.uPhase && g.getAttribute('a')?.itemSize === 4) ||
        (g.getAttribute('o')?.itemSize === 3 && g.getAttribute('b')?.itemSize === 4)
      )) continue;
      const category = surfaceCategory(o, m, arena, three);
      if (category === 'sky_dome') domes.push({ o, m });
      if (!materials.has(m)) materials.set(m, new Map());
      const variants = materials.get(m);
      if (!variants.has(category)) {
        const material = doc.createMaterial(category)
          .setDoubleSided(m.side === three.DoubleSide).setRoughnessFactor(m.roughness ?? .94)
          .setMetallicFactor(m.metalness ?? 0).setBaseColorFactor([1, 1, 1, m.opacity ?? 1]);
        if (m.transparent) material.setAlphaMode('BLEND');
        else if (m.alphaTest > 0) material.setAlphaMode('MASK').setAlphaCutoff(m.alphaTest);
        const canvas = m.map?.image ?? Object.values(m.uniforms ?? {}).find(u => u.value?.isCanvasTexture)?.value.image;
        if (canvas?.toBuffer) {
          if (!textures.has(canvas)) textures.set(canvas, doc.createTexture(o.name || category)
            .setImage(canvas.toBuffer('image/png')).setMimeType('image/png'));
          material.setBaseColorTexture(textures.get(canvas));
        }
        variants.set(category, material);
      }
      const primitive = primitiveFor({ doc, buffer, o, material: variants.get(category), from: m, mode, start, count, three });
      if (o.name) primitive.setExtras({ source_name: o.name });
      mesh_count++;
      const name = preserveNames && o.name ? o.name : `${category}_${mesh_count}`;
      let visible = m.visible;
      for (let parent = o; parent; parent = parent.parent) visible &&= parent.visible;
      stage.addChild(doc.createNode(name).setMesh(doc.createMesh(name).addPrimitive(primitive))
        .setExtras({ category, visible, render_order: o.renderOrder,
          ...(o.isInstancedMesh ? { instances: o.count } : {}) }));
    }
  });
  return { doc, domes, mesh_count };
}

export async function bakeWildScenery({ dep, web, io, staging }) {
  const [three, { Document }, { pineS, broadS, bareS }, { vistas }, { golden }, { celEnv, celTree }] = await Promise.all([
    dep('three'), dep('@gltf-transform/core'), web('src/world/wild/trees.js'), web('src/world/wild/vistas.js'),
    web('src/world/wild/sky.js'), web('src/render/cel.js'),
  ]);
  const scene = new three.Scene(), bark = celTree(false), stone = celEnv();
  for (let kind = 0; kind < 4; kind++) for (let variant = 0; variant < 2; variant++) for (let far = 0; far < 2; far++) {
    const geometry = kind === 3 ? broadS(variant + 3, far) : kind === 2 ? bareS(variant + 5, far)
      : pineS(variant + 11 + kind * 3, far, kind === 1);
    const mesh = new three.Mesh(geometry, bark);
    mesh.name = `wood_${kind}_${variant}_${far}`;
    scene.add(mesh);
  }
  const landmarks = new three.Group();
  for (const [index, mesh] of vistas({ solid() {} }, stone).entries()) {
    mesh.name = 'Vista' + index;
    landmarks.add(mesh);
  }
  const tree = golden(), [trunk, crown, , , branches] = tree.children;
  trunk.name = 'TreeOfLight';
  branches.name = 'TreeOfLightBranches';
  landmarks.add(new three.Group().add(trunk, branches));
  trunk.parent.position.copy(tree.position);
  const card = crown.geometry.attributes.uv;
  const { CARD } = await web('src/render/tex.js');
  for (let i = 0; i < card.count; i++) card.setXY(i,
    three.MathUtils.lerp(CARD.gold[0], CARD.gold[2], card.getX(i)),
    three.MathUtils.lerp(CARD.gold[1], CARD.gold[3], card.getY(i)));
  const matrix = new three.Matrix4(), position = new three.Vector3();
  for (let i = 0; i < crown.count; i++) {
    crown.getMatrixAt(i, matrix);
    const s = matrix.elements[0];
    position.setFromMatrixPosition(matrix);
    crown.setMatrixAt(i, matrix.makeRotationY(i * 2.39996).scale(new three.Vector3(s, s, s)).setPosition(position));
  }
  crown.name = 'TreeOfLightCrown';
  crown.material = bark;
  trunk.parent.add(crown);
  for (const [id, root] of [['woods', scene], ['landmarks', landmarks]]) {
    root.updateMatrixWorld(true);
    const { doc } = exportGeometry({ Document, scene: root, arena: {}, id, three, preserveNames: true });
    await mkdir(join(staging, 'wild'), { recursive: true });
    await io.write(join(staging, 'wild', id + '.glb'), doc);
  }
}

export async function bakeArenas({ dep, web, io, staging, files }) {
  // Importa tex.js sem DOM: as fotos já entram no pipeline por seus arquivos.
  const [three, { Document, NodeIO }, { createCanvas, Path2D }, { ARENAS }, { ARENA_R },
    { MOODS, moodOf }, { SHEETS, CARD }, { G }, { enrich }] = await Promise.all([
    dep('three'), dep('@gltf-transform/core'), dep('@napi-rs/canvas'),
    web('src/world/arenas.js'), web('src/world/arena.js'), web('src/world/moods.js'),
    web('src/render/tex.js'), web('src/render/cel.js'), web('src/render/skyfx.js'),
  ]);
  io ??= new NodeIO();
  const textures = { sheets: SHEETS, card: CARD, skins: Object.fromEntries(files
    .filter(path => /^world\/tex\/c_.+\.webp$/.test(path)).sort()
    .map(path => [path.slice('world/tex/c_'.length, -'.webp'.length), `res://assets/generated/${path}`])) };
  const keys = new Map(Object.entries(MOODS).map(([k, v]) => [v, k]));
  const moods = Object.fromEntries(Object.keys(ARENAS).map(id => [id, keys.get(moodOf(id))]));
  const globals = Object.fromEntries(['document', 'window', 'Path2D'].map(key => [key, globalThis[key]]));
  const original = Object.entries(G).filter(([, u]) => typeof u.value === 'number' || u.value?.isColor ||
    u.value?.isVector2 || u.value?.isVector3).map(([, u]) => [u, u.value?.clone?.() ?? u.value]);
  const reset = () => {
    for (const [u, value] of original) {
      if (typeof value === 'number') u.value = value;
      else u.value.copy(value);
    }
  };
  const arenas = [], skipped = [], failed = [];
  await mkdir(join(staging, 'arenas'), { recursive: true });
  await mkdir(join(staging, 'data'), { recursive: true });
  try {
    globalThis.document = { createElement: tag => {
      if (tag !== 'canvas') throw new Error(`Elemento fora do bake de arenas: ${tag}`);
      return createCanvas(1, 1);
    } };
    globalThis.window = {};
    globalThis.Path2D = Path2D;
    for (const [id, [Arena, name, passage]] of Object.entries(ARENAS)) {
      if (id === 'wild') { skipped.push(id); continue; }
      try {
        reset();
        const scene = new three.Scene();
        const arena = new Arena(scene);
        enrich(scene);
        G.uFog.value.set(18, 95, .85);
        arena.eye ??= new three.Vector3(0, 3, 8);
        arena.setPhase(0, true);
        arena.update(0);
        scene.updateMatrixWorld(true);
        const { doc, domes, mesh_count } = exportGeometry({ Document, scene, arena, id, three });
        if (!mesh_count) throw new Error('Nenhuma malha encontrada');
        const path = `arenas/${id}.glb`;
        await io.write(join(staging, path), doc);
        const sky = skyInfo(domes);
        arenas.push({
          id, name, passage: !!passage, radius: arena.R || ARENA_R, mood: moods[id],
          background: rgb(scene.background) ?? sky.horizon,
          fog: sceneFog(scene, G), lights: sceneLights(scene, G, three),
          sky, mesh_count, glb: `res://assets/generated/${path}`,
        });
      } catch (error) {
        failed.push(id);
        console.error(`Arena ${id}:`, error);
      }
    }
  } finally {
    reset();
    for (const [key, value] of Object.entries(globals)) {
      if (value === undefined) delete globalThis[key];
      else globalThis[key] = value;
    }
  }
  console.log(`Arenas: ${arenas.length} geradas; ignoradas: ${skipped.join(', ') || 'nenhuma'}; falhas: ${failed.join(', ') || 'nenhuma'}.`);
  if (failed.length) throw new Error(`Não foi possível gerar ${failed.length} arena(s).`);
  for (const [name, value] of Object.entries({ arenas: { arenas }, moods: { definitions: MOODS, arenas: moods }, textures })) {
    await writeFile(join(staging, 'data', `${name}.json`), JSON.stringify(value, null, 2) + '\n');
  }
  return arenas;
}

async function standalone() {
  const root = resolve(import.meta.dirname, '..');
  const source = resolve(process.argv[2] ?? join(root, '../vatBattles'));
  const sourceRequire = createRequire(join(source, 'package.json'));
  const dep = name => import(pathToFileURL(name === 'three'
    ? join(dirname(sourceRequire.resolve(name)), 'three.module.js') : sourceRequire.resolve(name)));
  const web = name => import(pathToFileURL(join(source, name)));
  const files = (await readdir(join(source, 'world/tex'))).map(name => `world/tex/${name}`);
  const output = join(root, 'assets/generated');
  await mkdir(join(output, 'data'), { recursive: true });
  const staging = await mkdtemp(join(output, '.arena-bake-'));
  try {
    const arenas = await bakeArenas({ dep, web, staging, files });
    await rm(join(output, 'arenas'), { recursive: true, force: true });
    await rename(join(staging, 'arenas'), join(output, 'arenas'));
    for (const name of ['arenas', 'moods', 'textures']) {
      const path = `data/${name}.json`;
      await rename(join(staging, path), join(output, path));
    }
    console.log(`Exemplo (courtyard): ${JSON.stringify(arenas.find(arena => arena.id === 'courtyard'))}`);
  } finally {
    await rm(staging, { recursive: true, force: true });
  }
}

if (process.argv[1] && pathToFileURL(resolve(process.argv[1])).href === import.meta.url) await standalone();
