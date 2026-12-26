import { mkdir, readFile } from 'node:fs/promises';
import { join } from 'node:path';

export async function bakeDuel({ dep, web, io, staging }) {
  const [three, { Document }, { mergeGeometries }, { Rig, BONES }, { Animator, sample },
    { playerClips, stanceOf, styleOf }, { bossClips, BS }, { Arena, ARENA_R }, { moodOf }] = await Promise.all([
    dep('three'), dep('@gltf-transform/core'), dep('three/examples/jsm/utils/BufferGeometryUtils.js'),
    web('src/characters/rig.js'), web('src/anim/pose.js'), web('src/anim/playerClips.js'),
    web('src/anim/bossClips.js'), web('src/world/arena.js'), web('src/world/moods.js'),
  ]);
  const { Matrix4, Quaternion, Scene, Vector3 } = three;
  const dir = join(staging, 'duel');
  await mkdir(dir, { recursive: true });
  const fps = 60;
  const data = { radius: ARENA_R, mood: moodOf('courtyard'), fighters: {} };

  for (const id of ['shinkai', 'thomas', 'mikhail', 'cronos']) {
    const hero = id !== 'cronos';
    const moves = hero ? JSON.parse(await readFile(join(staging, 'fighters', id, 'fighter.json'), 'utf8')).moves : null;
    const doc = await io.read(join(staging, 'fighters', id, 'model.glb'));
    const root = doc.getRoot(), buffer = root.listBuffers()[0], scene = root.listScenes()[0];
    const extras = scene.getExtras(), nodes = new Map(root.listNodes().map(node => [node.getName(), node]));
    const joints = Object.fromEntries(BONES.map(name => [name, new Vector3(...nodes.get(name).getWorldTranslation())]));
    const rig = new Rig(joints, 1, extras.lift ?? 0);
    const stance = hero ? stanceOf(id, moves) : BS;
    const style = hero ? styleOf(id, moves) : { freq: 1.35, stride: .4, lean: 10 };
    const clips = hero ? playerClips(moves, id) : bossClips;
    const names = hero
      ? Object.keys(clips).filter(name => !['idle', 'run'].includes(name) && clips[name]?.K)
      : ['intro', 'jab3', 'lunge', 'kick2', 'flurry', 'slam', 'recoil', 'broken', 'die'];
    const durations = { idle: 3, run: .7 };
    for (const name of names) durations[name] = clips[name].dur;
    const weapon = nodes.get('weapon');
    const result = data.fighters[id] = {
      scale: extras.scale ?? 1, durations, loops: ['idle', 'run', ...names.filter(name => clips[name].loop)],
    };
    if (weapon) result.blade = extras.weapon;
    const boneSet = new Set(BONES);
    const parent = BONES.map(name => nodes.get(name).getParentNode()?.getName());
    const scratch = new Matrix4(), point = new Vector3(), rotation = new Quaternion(), scale = new Vector3();
    const index = new Map(BONES.map((name, i) => [name, i]));
    for (const [name, duration] of Object.entries(durations)) {
      const frames = Math.ceil(duration * fps);
      const times = Float32Array.from({ length: frames + 1 }, (_, i) => i * duration / frames);
      const source = new Animator(stance, style);
      const tracks = [...BONES, ...(weapon ? ['weapon'] : [])].map(key => ({ key, p: [], q: [] }));
      for (const t of times) {
        const pose = name === 'idle' || name === 'run'
          ? source.loco(1 / fps, 0, name === 'run' ? (hero ? 7.6 : 3.2) : 0, hero ? 7.6 : 3.2)
          : sample(clips[name], t);
        rig.solve(pose);
        for (const [i, track] of tracks.entries()) {
          const p = parent[i];
          if (track.key === 'weapon') scratch.copy(rig.weapon.m);
          else if (boneSet.has(p)) scratch.copy(rig.mats[index.get(p)]).invert().multiply(rig.mats[i]);
          else scratch.multiplyMatrices(rig.root, rig.mats[i]);
          scratch.decompose(point, rotation, scale);
          track.p.push(...point.toArray());
          track.q.push(...rotation.toArray());
        }
      }
      const input = doc.createAccessor().setType('SCALAR').setBuffer(buffer).setArray(times);
      const animation = doc.createAnimation(name);
      for (const track of tracks) for (const [path, values] of [['translation', track.p], ['rotation', track.q]]) {
        const output = doc.createAccessor().setType(path === 'translation' ? 'VEC3' : 'VEC4').setBuffer(buffer).setArray(Float32Array.from(values));
        const sampler = doc.createAnimationSampler().setInput(input).setOutput(output);
        animation.addSampler(sampler).addChannel(doc.createAnimationChannel().setTargetNode(nodes.get(track.key)).setTargetPath(path).setSampler(sampler));
      }
    }
    await io.write(join(dir, `${id}.glb`), doc);
  }

  const scene = new Scene();
  new Arena(scene);
  const doc = new Document(), buffer = doc.createBuffer(), stage = doc.createScene('courtyard');
  doc.getRoot().setDefaultScene(stage);
  const material = doc.createMaterial('stone').setRoughnessFactor(.94);
  const geomAt = (source, transform) => {
    const geom = source.clone().applyMatrix4(transform);
    if (geom.hasAttribute('aColor')) geom.setAttribute('color', geom.getAttribute('aColor'));
    for (const name of Object.keys(geom.attributes)) {
      if (!['position', 'normal', 'color'].includes(name)) geom.deleteAttribute(name);
    }
    if (!geom.getAttribute('normal')) geom.computeVertexNormals();
    if (!geom.getAttribute('color')) geom.setAttribute('color', new three.BufferAttribute(new Float32Array(geom.getAttribute('position').count * 3).fill(.5), 3));
    return geom;
  };
  for (const mesh of scene.children) {
    if (!mesh.isMesh || mesh.material.uniforms?.uPhase === undefined || mesh.material.side === three.BackSide
      || mesh.material.transparent || mesh.geometry.isInstancedBufferGeometry) continue;
    mesh.updateMatrixWorld(true);
    const at = new Matrix4();
    const geom = mesh.isInstancedMesh ? mergeGeometries(Array.from({ length: mesh.count }, (_, i) => {
      mesh.getMatrixAt(i, at);
      return geomAt(mesh.geometry, at.premultiply(mesh.matrixWorld));
    })) : geomAt(mesh.geometry, mesh.matrixWorld);
    const primitive = doc.createPrimitive().setMaterial(material);
    for (const [from, to] of [['position', 'POSITION'], ['normal', 'NORMAL'], ['color', 'COLOR_0']]) {
      const attr = geom.getAttribute(from);
      primitive.setAttribute(to, doc.createAccessor().setBuffer(buffer).setType(`VEC${attr.itemSize}`).setArray(attr.array));
    }
    if (geom.index) primitive.setIndices(doc.createAccessor().setBuffer(buffer).setType('SCALAR').setArray(geom.index.array));
    stage.addChild(doc.createNode().setMesh(doc.createMesh().addPrimitive(primitive)));
  }
  if (!stage.listChildren().length) throw new Error('Nenhuma malha geométrica exportada para o Pátio em ruínas.');
  await io.write(join(dir, 'courtyard.glb'), doc);
  return data;
}
