export async function actorData(web, moves, fighters) {
  const [{ playerClips, stanceOf, styleOf }, { HERO_STYLE }, { FORMA }, { EASE }, { PROPS }] = await Promise.all([
    web('src/anim/playerClips.js'), web('src/anim/heroStyle.js'), web('src/anim/heroPoses.js'),
    web('src/core/math.js'), web('src/characters/props.js'),
  ]);
  const easing = new Map(Object.entries(EASE).map(([name, fn]) => [fn, name]));
  const serialize = value => {
    if (Array.isArray(value)) return value.map(serialize);
    if (!value || typeof value !== 'object') return value;
    return Object.fromEntries(Object.entries(value).flatMap(([key, v]) =>
      key === 'f' && easing.has(v) ? [['ease', easing.get(v)]] :
        typeof v === 'function' || v === undefined ? [] : [[key, serialize(v)]]));
  };
  const heroes = {};
  for (const id of fighters) {
    heroes[id] = {};
    for (const move of Object.keys(moves)) {
      const stance = stanceOf(id, move);
      const clips = playerClips(move, id);
      heroes[id][move] = { stance, style: styleOf(id, move), clips: serialize(clips) };
      if (HERO_STYLE[id]) {
        const drawings = HERO_STYLE[id].strikes(move);
        heroes[id][move].strikes = Object.keys(drawings);
        for (const key of ['riposte', 'exec']) {
          if (clips[key]) heroes[id][move].strikes.push(key);
        }
      }
    }
  }
  const props = {};
  for (const [id, make] of Object.entries(PROPS)) {
    const { geo, spin, ...metadata } = make();
    props[id] = serialize(metadata);
    geo.dispose();
    spin?.dispose();
  }
  return { forms: FORMA, heroes, props };
}
