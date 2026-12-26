class_name ItemIcons
extends RefCounted

const Stencil := preload("res://scripts/ui/stencil_texture.gd")
const DRAWING := "translate(48 48) scale(.8) translate(-48 -48)"
const OUTFIT := "translate(9.6 9.6) scale(1.6)"

# Caminhos vetoriais de src/ui/items/ e as marcas planas de trajes de src/ui/icons.js.
const ART := {
	"raijin": """
<path d="M4 34H32M2 50H24M8 66H30" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="translate(58 50) scale(1.22)">
<ellipse cx="12" cy="-23" rx="7.6" ry="8.4" fill="#000000"/>
<path d="M3-15L14-9 8 6 20 17 14 34 6 33 10 21-4 14-14 28-31 31-30 24-19 21-8 4-7-5-16 3-19 14-24 12-21-5-6-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-10L22-1 30-8 33-2 22 9 8 2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M62 34L56 46 64 46 54 62" fill="none" stroke="#ffffff" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M72 6 L62 20 L74 20 L66 30" fill="none" stroke="#000000" stroke-width="4" stroke-linejoin="miter" stroke-miterlimit="6"/>
<path d="M8 14 L28 24 L22 30 L40 40" fill="none" stroke="#000000" stroke-width="4" stroke-linejoin="miter" stroke-miterlimit="6"/>
""",
	"raijinS": """
<path d="M6 66C0 28 22 6 46 8C58 9 66 14 68 22" fill="none" stroke="#000000" stroke-width="4.4" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="translate(30 26) rotate(38) scale(.72)">
<ellipse cx="12" cy="-23" rx="7.6" ry="8.4" fill="#000000"/>
<path d="M3-15L14-9 8 6 20 17 14 34 6 33 10 21-4 14-14 28-31 31-30 24-19 21-8 4-7-5-16 3-19 14-24 12-21-5-6-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-10L22-1 30-8 33-2 22 9 8 2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="translate(66 74) scale(1.05)">
<path d="M-6-8C-14-10-16-16-14-21C-11-16-8-15-5-16C-2-19 2-19 5-16C8-15 11-16 14-21C16-16 14-10 6-8L7-3 15 1 18 18H-18L-15 1-7-3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5-11L-2-9M5-11L2-9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<g transform="translate(57 45) rotate(-40)">
<path d="M-4.6-16H4.6V16L0 30-4.6 16Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-10-22H10V-15H-10Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M86 60L70.7 61.7L77 69.3L68.5 64.3L69.5 79.7L65.1 64.9L58.8 72.5L62.2 63.2L47.2 66.8L61 60L52.5 55.1L62.2 56.8L56 42.7L65.1 55.1L68.5 45.8L68.5 55.7L81.3 47.1L70.7 58.3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M66 60 L84 46 L80 40 L94 28" fill="none" stroke="#000000" stroke-width="3.4" stroke-linejoin="miter" stroke-miterlimit="6"/>
<path d="M66 60 L42 64 L46 72 L24 82" fill="none" stroke="#000000" stroke-width="3.4" stroke-linejoin="miter" stroke-miterlimit="6"/>
""",
	"spin": """
<path d="M13.5 76.9A45 45 0 1 1 87 25.5A46.2 46.2 0 0 0 13.5 76.9Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M88.4 28.3A45 45 0 0 1 46.4 93A68.8 68.8 0 0 0 88.4 28.3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<g transform="translate(48 48) rotate(122) scale(.9)">
<ellipse cx="12" cy="-23" rx="7.6" ry="8.4" fill="#000000"/>
<path d="M3-15L14-9 8 6 20 17 14 34 6 33 10 21-4 14-14 28-31 31-30 24-19 21-8 4-7-5-16 3-19 14-24 12-21-5-6-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-10L22-1 30-8 33-2 22 9 8 2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="translate(66 66) rotate(128)">
<path d="M-4.4 6V-22L0-34 4.4-22V6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-10 6H10V12H-10Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-3.6 12H3.6V24H-3.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
""",
	"cinetico": """
<path d="M8 14C32 30 72 27.6 88 10C72 36.6 28 39 8 14Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M17.6 28C34.8 41.2 67.8 39.2 83.6 24C67.8 47.2 31.5 49.2 17.6 28Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M19.4 42C37.6 52.4 63.6 50.8 71.4 38C63.6 57.8 35 59.4 19.4 42Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M29.1 56C40.4 63.6 59.4 62.5 67.1 52C59.4 68.5 38.5 69.6 29.1 56Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M38.6 70C43.2 74.8 55.2 74.1 62.6 66C55.2 79.1 42 79.8 38.6 70Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M40.4 84C46 86 51 85.7 50.4 80C51 89.7 45.5 90 40.4 84Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M66 2 L52 22 L68 26 L52 50" fill="none" stroke="#000000" stroke-width="5" stroke-linejoin="miter" stroke-miterlimit="6"/>
<circle cx="12" cy="56" r="5" fill="#000000"/>
<circle cx="11" cy="55" r="1.6" fill="#ffffff"/>
<path d="M82 50C92 60 90 70 82 72C74 70 74 62 80 58C80 62 82 63 83 63C86 58 80 56 82 50Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="24" cy="76" r="3.4" fill="#000000"/>
<path d="M30 93H66" fill="none" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"genjutsu": """
<g transform="translate(64 56) scale(1.55)">
<path d="M-6-8C-14-10-16-16-14-21C-11-16-8-15-5-16C-2-19 2-19 5-16C8-15 11-16 14-21C16-16 14-10 6-8L7-3 15 1 18 18H-18L-15 1-7-3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5-11L-2-9M5-11L2-9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<circle cx="64" cy="39" r="9" fill="#ffffff"/>
<path d="M64 39c2 0 2 3 0 3c-4 0-5-6 0-6c6 0 6 10-1 10c-8 0-9-13 0-13" fill="none" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M2 62L22 42C28 36 40 34 46 33L58 30C64 30 62 36 58 38L46 42C54 44 52 50 46 49L36 52 30 62 14 76Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M46 42L36 43M45 49L36 47" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M70 12c8-4 16 2 14 10M58 8c2-4 6-6 10-6" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"ventania": """
<path d="M8 78C16 24 52 2 82 22" fill="none" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M90 30L72 28 86 12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<g transform="translate(44 36) rotate(-24)">
<ellipse cx="12" cy="-23" rx="7.6" ry="8.4" fill="#000000"/>
<path d="M3-15L14-9 8 6 20 17 14 34 6 33 10 21-4 14-14 28-31 31-30 24-19 21-8 4-7-5-16 3-19 14-24 12-21-5-6-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-10L22-1 30-8 33-2 22 9 8 2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M33 76L20.6 77.9L24.7 84.7L17.9 80.6L16 93L14.1 80.6L7.3 84.7L11.4 77.9L-1 76L11.4 74.1L7.3 67.3L14.1 71.4L16 59L17.9 71.4L24.7 67.3L20.6 74.1Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M2 92c8-8 15 4 23 0s15 4 23 0s15 5 23 0s13 3 21-1" fill="none" stroke="#000000" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M50 92L58 70 66 82 74 66 82 92Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
""",
	"shukoudan": """
<path d="M56 24L96 0V44L58 32Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M62 26L96 12V30L62 30Z" fill="#ffffff"/>
<path d="M71 29L62.6 31.4L64.3 35.9L59.5 35.1L58.6 43.8L54.8 35.9L50.6 38.4L50.6 33.5L41.9 34.1L49 29L45.9 25.3L50.6 24.5L48.5 16L54.8 22.1L57.9 18.4L59.5 22.9L67.5 19.4L62.6 26.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="56" cy="29" r="4" fill="#ffffff"/>
<g transform="translate(-10 3)">
<path d="M2 66L30 52 44 72 14 90Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M28 52L46 40 68 32C74 30 77 38 71 40L58 45C66 47 64 54 58 54C62 58 58 63 52 62C54 67 48 71 42 68L40 72Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M58 45L47 50M58 54L47 56M52 62L45 62" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M20 56L30 43 41 46 50 62 43 81 34 82Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M30 52L43 52M33 61L46 60M36 70L47 69" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
</g>
""",
	"socoaura": """
<path d="M104 48L83.2 52.9L89 63.2L77.4 60.9L79.1 82.2L68 64L60 72.7L58.6 60.9L38.9 69.2L52.8 52.9L42.1 48L52.8 43.1L38.9 26.8L58.6 35.1L60 23.3L68 32L79.1 13.8L77.4 35.1L89 32.8L83.2 43.1Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<ellipse cx="66" cy="48" rx="9" ry="33" fill="none" stroke="#000000" stroke-width="3.4"/>
<g transform="translate(34 50) scale(1.3)">
<path d="M-22-11L-6-16 9-18C16-19 22-14 23-8L24 8C24 15 18 18 12 18L-4 17-22 11Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-15L12-6M16-12L17-4M11-5C16-6 20-5 24-3M12 3C16 3 20 4 24 5M12 10C15 10 19 11 22 12" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6-4C2-8 12-6 13 0C13 5 6 6 0 4L-8 9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-26-13L-13-15-13 14-26 12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-24-6L-15-9M-24 1L-15-2M-24 8L-15 5" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M2 18C20 22 30 28 36 36M2 84C20 80 30 74 36 66" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"rastro": """
<circle cx="14" cy="78" r="12" fill="#000000"/>
<circle cx="30" cy="68" r="14" fill="#000000"/>
<circle cx="44" cy="76" r="11" fill="#000000"/>
<circle cx="22" cy="88" r="9" fill="#000000"/>
<circle cx="36" cy="86" r="8" fill="#000000"/>
<circle cx="26" cy="68" r="4" fill="#ffffff"/>
<circle cx="40" cy="76" r="2.6" fill="#ffffff"/>
<circle cx="15" cy="76" r="3" fill="#ffffff"/>
<g transform="translate(66 58) scale(1.2)">
<path d="M-6-8C-14-10-16-16-14-21C-11-16-8-15-5-16C-2-19 2-19 5-16C8-15 11-16 14-21C16-16 14-10 6-8L7-3 15 1 18 18H-18L-15 1-7-3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5-11L-2-9M5-11L2-9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M43.5 2.5A54 54 0 0 1 87.4 72.7A164.4 164.4 0 0 0 43.5 2.5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M52 84.52C53.36 88.6 55.4 89.96 55.4 92a3.4 3.4 0 1 1-6.8 0C48.6 89.96 50.64 88.6 52 84.52Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M10 44.519999999999996C11.36 48.6 13.4 49.96 13.4 52a3.4 3.4 0 1 1-6.8 0C6.6 49.96 8.64 48.6 10 44.519999999999996Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
""",
	"veneno": """
<path d="M4 66L48 45 62 33C66 22 80 16 89 23C96 30 93 45 84 49L72 55 66 69 22 95Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M73 25L82 36M67 30L76 42M82 23L90 31" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M8 83L28 70 40 73 54 56 68 50 78 37M28 70L35 57 50 52M40 73L50 76 60 66M54 56L57 43 68 33M68 50L82 46" fill="none" stroke="#ffffff" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M80 71.88C81.84 77.4 84.6 79.24 84.6 82a4.6 4.6 0 1 1-9.2 0C75.4 79.24 78.16 77.4 80 71.88Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
""",
	"derreter": """
<g transform="translate(48 36) scale(1.5)">
<path d="M-6-8C-14-10-16-16-14-21C-11-16-8-15-5-16C-2-19 2-19 5-16C8-15 11-16 14-21C16-16 14-10 6-8L7-3 15 1 18 18H-18L-15 1-7-3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5-11L-2-9M5-11L2-9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M27 40H69V46H27Z" fill="#ffffff"/>
<path d="M24 44H72C70 52 74 64 67 64C61 64 66 54 60 54C54 54 57 78 48 78C40 78 47 58 41 58C35 58 39 70 32 70C27 70 29 54 24 44Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M48 83.32C49.76 88.6 52.4 90.36 52.4 93a4.4 4.4 0 1 1-8.8 0C43.6 90.36 46.24 88.6 48 83.32Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M68 72.52C69.36 76.6 71.4 77.96 71.4 80a3.4 3.4 0 1 1-6.8 0C64.6 77.96 66.64 76.6 68 72.52Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<g transform="translate(-6 8)">
<path d="M2 58L14 40C11 30 13 22 20 22C25 22 24 31 23 37L27 20C29 13 37 15 35 23L32 37 38 27C42 21 49 26 44 33L33 54 24 68 12 76Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="translate(96 0) scale(-1 1)">
<g transform="translate(-6 8)">
<path d="M2 58L14 40C11 30 13 22 20 22C25 22 24 31 23 37L27 20C29 13 37 15 35 23L32 37 38 27C42 21 49 26 44 33L33 54 24 68 12 76Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
</g>
<path d="M4 70L14 56 19 46M92 70L82 56 77 46" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"alvorada": """
<path d="M2 36H24M4 52H18M6 70H30" fill="none" stroke="#000000" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="translate(36 54) scale(1.1)">
<ellipse cx="12" cy="-23" rx="7.6" ry="8.4" fill="#000000"/>
<path d="M3-15L14-9 8 6 20 17 14 34 6 33 10 21-4 14-14 28-31 31-30 24-19 21-8 4-7-5-16 3-19 14-24 12-21-5-6-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-10L22-1 30-8 33-2 22 9 8 2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="translate(76 58) scale(1.05)">
<path d="M-6-8C-14-10-16-16-14-21C-11-16-8-15-5-16C-2-19 2-19 5-16C8-15 11-16 14-21C16-16 14-10 6-8L7-3 15 1 18 18H-18L-15 1-7-3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5-11L-2-9M5-11L2-9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M44 39A30 30 0 0 1 99.5 48.8A39.7 39.7 0 0 0 44 39Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M100.3 67.6A28 28 0 0 1 49.8 72A39.7 39.7 0 0 0 100.3 67.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M76 14L78 22 86 24 78 26 76 34 74 26 66 24 74 22Z" fill="#000000"/>
""",
	"feixesol": """
<g transform="translate(20 56) scale(.86)">
<ellipse cx="12" cy="-23" rx="7.6" ry="8.4" fill="#000000"/>
<path d="M3-15L14-9 8 6 20 17 14 34 6 33 10 21-4 14-14 28-31 31-30 24-19 21-8 4-7-5-16 3-19 14-24 12-21-5-6-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-10L22-1 30-8 33-2 22 9 8 2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M51.2 16.1A40 40 0 0 1 51.2 83.9A320 320 0 0 0 51.2 16.1Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M36 28H56M34 50H52M36 72H56" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="translate(82 52) scale(.95)">
<path d="M-6-8C-14-10-16-16-14-21C-11-16-8-15-5-16C-2-19 2-19 5-16C8-15 11-16 14-21C16-16 14-10 6-8L7-3 15 1 18 18H-18L-15 1-7-3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5-11L-2-9M5-11L2-9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M84 50L75.7 51.5L78.1 56.1L73.5 53.7L72 62L70.5 53.7L65.9 56.1L68.3 51.5L60 50L68.3 48.5L65.9 43.9L70.5 46.3L72 38L73.5 46.3L78.1 43.9L75.7 48.5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="72" cy="50" r="3" fill="#ffffff"/>
""",
	"graca": """
<g transform="rotate(0 48 46)">
<path d="M45.4 21L48 1 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(22.5 48 46)">
<path d="M45.4 21L48 8.200000000000003 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(45 48 46)">
<path d="M45.4 21L48 1 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(67.5 48 46)">
<path d="M45.4 21L48 8.200000000000003 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(90 48 46)">
<path d="M45.4 21L48 1 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(112.5 48 46)">
<path d="M45.4 21L48 8.200000000000003 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(135 48 46)">
<path d="M45.4 21L48 1 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(157.5 48 46)">
<path d="M45.4 21L48 8.200000000000003 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(180 48 46)">
<path d="M45.4 21L48 1 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(202.5 48 46)">
<path d="M45.4 21L48 8.200000000000003 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(225 48 46)">
<path d="M45.4 21L48 1 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(247.5 48 46)">
<path d="M45.4 21L48 8.200000000000003 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(270 48 46)">
<path d="M45.4 21L48 1 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(292.5 48 46)">
<path d="M45.4 21L48 8.200000000000003 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(315 48 46)">
<path d="M45.4 21L48 1 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(337.5 48 46)">
<path d="M45.4 21L48 8.200000000000003 50.6 21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<circle cx="48" cy="46" r="26" fill="#000000"/>
<circle cx="48" cy="46" r="21" fill="#ffffff"/>
<g transform="translate(48 60)">
<path d="M-9-14H9L13 12 7 13 6 4 9 30 2 30 0 12-2 30-9 30-6 4-7 13-13 12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<ellipse cx="0" cy="-22" rx="7" ry="7.6" fill="#000000" stroke="#ffffff" stroke-width="1.2"/>
<path d="M-8-28C-2-36 10-32 12-20C8-24 4-24 2-22C2-26-2-28-8-28Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M52 52L62 34 68 37 58 58Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M62 30L68 2 74 6 68 32Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M65 28L70 8" fill="none" stroke="#ffffff" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M57 28L73 33 72 37 56 32Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="64" cy="36" r="4" fill="#000000"/>
<path d="M20 73L21.4 78.6 27 80 21.4 81.4 20 87 18.6 81.4 13 80 18.6 78.6Z" fill="#000000"/>
<path d="M78 73L79.4 78.6 85 80 79.4 81.4 78 87 76.6 81.4 71 80 76.6 78.6Z" fill="#000000"/>
""",
	"indra": """
<g transform="translate(48 48) rotate(45) scale(0.96)">
<path d="M-3 18 L-13 4 L-5 -4 L-16 -20 L-7 -26 L-10 -46 L0 -64" fill="none" stroke="#000000" stroke-width="3.4" stroke-linejoin="miter" stroke-miterlimit="6"/>
<path d="M4 16 L14 2 L7 -6 L17 -22 L8 -30 L12 -44" fill="none" stroke="#000000" stroke-width="3.4" stroke-linejoin="miter" stroke-miterlimit="6"/>
<path d="M-5 18V-40L0-54 5-40V18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0-44L2-28-2-18 2-4 0 12" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-14 17H14V25H-14Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5 25H5V50H-5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5 31L5 37M-5 40L5 46" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="56" r="6.4" fill="#000000"/>
</g>
""",
	"manto": """
<path d="M20 30C8 24 14 9 29 11C32 0 54-1 61 9C74 3 89 16 80 28C88 36 80 44 72 40H26C14 44 10 34 20 30Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M38 44a11 11 0 0 1 20 0l8 8 18 36-12-6-6 12-10-12-8 14-8-14-10 12-6-12-12 6 18-36Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M42 46a6.6 7 0 0 1 12 0l-6 9Z" fill="#ffffff"/>
<path d="M38 62L28 82M58 62L68 82" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M52 58L42 72 52 72 44 86" fill="none" stroke="#ffffff" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M14 44 L22 52 L14 56 L20 66" fill="none" stroke="#000000" stroke-width="3" stroke-linejoin="miter" stroke-miterlimit="6"/>
<path d="M82 44 L74 52 L82 56 L76 66" fill="none" stroke="#000000" stroke-width="3" stroke-linejoin="miter" stroke-miterlimit="6"/>
""",
	"passo": """
<g transform="translate(20 56) scale(.78)">
<g fill="none" stroke="#000000" stroke-width="2" stroke-dasharray="3 3">
<ellipse cx="12" cy="-23" rx="7.6" ry="8.4"/>
<path d="M3-15L14-9 8 6 20 17 14 34 6 33 10 21-4 14-14 28-31 31-30 24-19 21-8 4-7-5-16 3-19 14-24 12-21-5-6-15Z"/>
</g>
</g>
<path d="M22 62 L46 34 L44 52 L66 40" fill="none" stroke="#000000" stroke-width="6" stroke-linejoin="miter" stroke-miterlimit="6"/>
<g transform="translate(72 50) scale(.92)">
<ellipse cx="12" cy="-23" rx="7.6" ry="8.4" fill="#000000"/>
<path d="M3-15L14-9 8 6 20 17 14 34 6 33 10 21-4 14-14 28-31 31-30 24-19 21-8 4-7-5-16 3-19 14-24 12-21-5-6-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-10L22-1 30-8 33-2 22 9 8 2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M6 86H34M56 86H92" fill="none" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"cintila": """
<g transform="translate(30 54) rotate(-24) scale(.95)">
<ellipse cx="12" cy="-23" rx="7.6" ry="8.4" fill="#000000"/>
<path d="M3-15L14-9 8 6 20 17 14 34 6 33 10 21-4 14-14 28-31 31-30 24-19 21-8 4-7-5-16 3-19 14-24 12-21-5-6-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-10L22-1 30-8 33-2 22 9 8 2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M80.1 19.8A54 54 0 0 1 55.4 87.7A136.5 136.5 0 0 0 80.1 19.8Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M4 76H22M6 86H34" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M44 0L47.6 14.4 62 18 47.6 21.6 44 36 40.4 21.6 26 18 40.4 14.4Z" fill="#000000"/>
<circle cx="44" cy="18" r="3" fill="#ffffff"/>
<path d="M46 20 L66 30 L60 38 L84 50" fill="none" stroke="#000000" stroke-width="5" stroke-linejoin="miter" stroke-miterlimit="6"/>
<path d="M97 52L87.7 53.5L90.6 58.6L85.5 55.7L84 65L82.5 55.7L77.4 58.6L80.3 53.5L71 52L80.3 50.5L77.4 45.4L82.5 48.3L84 39L85.5 48.3L90.6 45.4L87.7 50.5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
""",
	"absorve": """
<path d="M92 6 L72 16 L78 24 L54 42" fill="none" stroke="#000000" stroke-width="5" stroke-linejoin="miter" stroke-miterlimit="6"/>
<path d="M4 8 L22 22 L16 28 L42 42" fill="none" stroke="#000000" stroke-width="5" stroke-linejoin="miter" stroke-miterlimit="6"/>
<path d="M88 68 L76 62 L74 70 L58 54" fill="none" stroke="#000000" stroke-width="3.6" stroke-linejoin="miter" stroke-miterlimit="6"/>
<g transform="translate(45 52) rotate(-45)">
<path d="M-6 24V-24L0-40 6-24V24Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-13 24H13V31H-13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-4.6 31H4.6V50H-4.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M64 49L53.5 51.3L56.1 57.1L50.3 54.5L48 65L45.7 54.5L39.9 57.1L42.5 51.3L32 49L42.5 46.7L39.9 40.9L45.7 43.5L48 33L50.3 43.5L56.1 40.9L53.5 46.7Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="48" cy="49" r="3.6" fill="#ffffff"/>
<circle cx="32" cy="87" r="5.4" fill="#000000"/>
<circle cx="32" cy="87" r="1.8" fill="#ffffff"/>
<circle cx="48" cy="87" r="5.4" fill="#000000"/>
<circle cx="48" cy="87" r="1.8" fill="#ffffff"/>
<circle cx="64" cy="87" r="5.4" fill="#000000"/>
<circle cx="64" cy="87" r="1.8" fill="#ffffff"/>
""",
	"dual": """
<path d="M48 0L52.3 32.7L67.5 19.2L59.3 37.8L91.8 31.8L62 46L79.5 56.3L59.3 54.2L75 83.2L52.3 59.3L48 79.1L43.7 59.3L20.9 83.2L36.7 54.2L16.5 56.2L34 46L4.3 31.8L36.7 37.8L28.6 19.2L43.7 32.7Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<g transform="translate(23 49)">
<path d="M-22-11L-6-16 9-18C16-19 22-14 23-8L24 8C24 15 18 18 12 18L-4 17-22 11Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-15L12-6M16-12L17-4M11-5C16-6 20-5 24-3M12 3C16 3 20 4 24 5M12 10C15 10 19 11 22 12" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6-4C2-8 12-6 13 0C13 5 6 6 0 4L-8 9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-26-13L-13-15-13 14-26 12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-24-6L-15-9M-24 1L-15-2M-24 8L-15 5" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<g transform="translate(96 0) scale(-1 1)">
<g transform="translate(23 49)">
<path d="M-22-11L-6-16 9-18C16-19 22-14 23-8L24 8C24 15 18 18 12 18L-4 17-22 11Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-15L12-6M16-12L17-4M11-5C16-6 20-5 24-3M12 3C16 3 20 4 24 5M12 10C15 10 19 11 22 12" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6-4C2-8 12-6 13 0C13 5 6 6 0 4L-8 9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-26-13L-13-15-13 14-26 12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-24-6L-15-9M-24 1L-15-2M-24 8L-15 5" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
</g>
<path d="M48 30L51.4 43.6 65 47 51.4 50.4 48 64 44.6 50.4 31 47 44.6 43.6Z" fill="#ffffff"/>
""",
	"brothers": """
<path d="M9.2 27.3A44 44 0 0 1 86.8 27.3A63.2 63.2 0 0 0 9.2 27.3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M86.8 68.7A44 44 0 0 1 9.2 68.7A63.2 63.2 0 0 0 86.8 68.7Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<g transform="translate(48 48) rotate(45) scale(0.84)">
<path d="M-6 14V-42L0-56 6-42V14Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-2.4 8V-38L0-44 2.4-38V8Z" fill="#ffffff"/>
<path d="M-15 14H15V21H-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-4.6 21H4.6V39H-4.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="0" cy="44" r="6" fill="#000000"/>
</g>
<g transform="translate(48 48) rotate(-45) scale(0.84)">
<path d="M-6 14V-42L0-56 6-42V14Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0-44V8" fill="none" stroke="#ffffff" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-15 14H15V21H-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-4.6 21H4.6V39H-4.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="0" cy="44" r="6" fill="#000000"/>
</g>
<path d="M48 33L51 45 63 48 51 51 48 63 45 51 33 48 45 45Z" fill="#ffffff"/>
<path d="M48 39L49.8 46.2 57 48 49.8 49.8 48 57 46.2 49.8 39 48 46.2 46.2Z" fill="#000000"/>
""",
	"disparo": """
<g transform="rotate(-14 48 48)">
<path d="M2 44H44V54H2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M2 56H30L24 70H2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M10 34H36V42H10Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M4 49H42" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M71 36L58.6 38.4L62.5 44.8L55.5 42.1L55.3 54.7L50.8 42.9L45.2 47.8L46.6 40.5L34.1 42.5L45 36L39.1 31.3L46.6 31.5L42.5 19.5L50.8 29.1L54.4 22.5L55.5 29.9L66.6 23.8L58.6 33.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M66 25C78 24 87 27 95 31C87 37 79 40 68 40Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M46 16 L60 22 L56 26 L74 14" fill="none" stroke="#000000" stroke-width="3.4" stroke-linejoin="miter" stroke-miterlimit="6"/>
<path d="M56 46 L70 52 L66 58 L84 64" fill="none" stroke="#000000" stroke-width="3.4" stroke-linejoin="miter" stroke-miterlimit="6"/>
<path d="M60 33 L66 30 L64 36 L70 34" fill="none" stroke="#000000" stroke-width="2" stroke-linejoin="miter" stroke-miterlimit="6"/>
""",
	"tsukuyomi": """
<circle cx="48" cy="30" r="25" fill="#000000"/>
<path d="M48 17a13 13 0 1 0 .1 0Z" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="48" cy="30" r="5" fill="#ffffff"/>
<circle cx="48" cy="30" r="2" fill="#000000"/>
<g transform="rotate(0 48 30)">
<path d="M48 12a3.6 3.6 0 1 1-.1 0C54 13 56 19 52 23C53 18 51 17 48 19Z" fill="#ffffff"/>
</g>
<g transform="rotate(120 48 30)">
<path d="M48 12a3.6 3.6 0 1 1-.1 0C54 13 56 19 52 23C53 18 51 17 48 19Z" fill="#ffffff"/>
</g>
<g transform="rotate(240 48 30)">
<path d="M48 12a3.6 3.6 0 1 1-.1 0C54 13 56 19 52 23C53 18 51 17 48 19Z" fill="#ffffff"/>
</g>
<g transform="translate(48 74) scale(.95)">
<path d="M-6-8C-14-10-16-16-14-21C-11-16-8-15-5-16C-2-19 2-19 5-16C8-15 11-16 14-21C16-16 14-10 6-8L7-3 15 1 18 18H-18L-15 1-7-3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5-11L-2-9M5-11L2-9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M26 56C36 64 30 76 40 80M70 56C60 64 66 76 56 80M14 92C30 86 66 86 82 92" fill="none" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M8 30H18M78 30H88M18 8L25 15M78 8L71 15" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"caca": """
<path d="M38 56L82 2 98 16 48 68Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M46 56L86 9 90 13 50 60Z" fill="#ffffff"/>
<path d="M46 28 L58 34 L54 20 L70 14" fill="none" stroke="#000000" stroke-width="3" stroke-linejoin="miter" stroke-miterlimit="6"/>
<path d="M60 60 L66 46 L76 54 L88 30" fill="none" stroke="#000000" stroke-width="3" stroke-linejoin="miter" stroke-miterlimit="6"/>
<path d="M55 66L43.5 69.1L46.2 74.9L39.9 74.1L40.5 86L34 76L29.3 80.4L28.1 74.1L17 78.3L24.5 69.1L18.9 66L24.5 62.9L17 53.7L28.1 57.9L29.3 51.6L34 56L40.5 46L39.9 57.9L46.2 57.1L43.5 62.9Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="34" cy="66" r="6" fill="#ffffff"/>
<path d="M2 70C8 54 18 50 25 55L20 64 29 66C33 71 28 77 22 75L19 84 6 96Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M44 94C58 90 64 81 61 72L50 74 52 66C50 59 43 61 41 68L35 72 30 90Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
""",
	"azrael": """
<g transform="translate(48 48) rotate(45) scale(0.9)">
<path d="M-6 14C-30 16-42-8-34-44C-30-28-26-24-20-24C-24-14-20-8-14-8C-18 0-12 6-6 6ZM6 14C30 16 42-8 34-44C30-28 26-24 20-24C24-14 20-8 14-8C18 0 12 6 6 6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-6 16L-8-42 0-66 8-42 6 16Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0 8V-50" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-11 14H11V22H-11Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-4.6 22H4.6V46H-4.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="0" cy="51" r="6" fill="#000000"/>
</g>
<path d="M48 8L88 34M62 70L90 76M8 34L22 60" fill="none" stroke="#000000" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"chute": """
<path d="M87.4 40.1A58 58 0 0 1 17.9 88.7A262.9 262.9 0 0 0 87.4 40.1Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M4 20L30 12 50 40 68 54 75 46C82 52 88 62 95 76L83 86C76 77 68 72 60 70L36 56Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M18 24L44 56 62 66M62 52L76 70" fill="none" stroke="#ffffff" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M84 88L97 74 99 79 87 93Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M32 68.12C34.16 74.6 37.4 76.76 37.4 80a5.4 5.4 0 1 1-10.8 0C26.6 76.76 29.84 74.6 32 68.12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M50 84.52C51.36 88.6 53.4 89.96 53.4 92a3.4 3.4 0 1 1-6.8 0C46.6 89.96 48.64 88.6 50 84.52Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M14 56.08C15.44 60.4 17.6 61.84 17.6 64a3.6 3.6 0 1 1-7.2 0C10.4 61.84 12.56 60.4 14 56.08Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
""",
	"suplex": """
<path d="M22 58C8 30 26 8 48 8" fill="none" stroke="#000000" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M44 1L62 9 45 19Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M55 6L63 4 68 34 74 4 82 6 76 40 80 46 78 68H54L52 46 58 40Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M54 66H78L84 74 74 76 72 72H60L58 76 48 74Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="66" cy="80" r="10" fill="#000000"/>
<path d="M60 79L64 81M72 79L68 81" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M4 44C20 40 38 44 56 48L82 46C88 48 86 56 80 57L58 59C40 60 22 58 6 62Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M10 53C30 50 46 54 80 51M70 47V57M76 47V56" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M10 90H88" fill="none" stroke="#000000" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M50 90L36 80M80 90L92 80M42 90L24 96" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"esquivaD": """
<path d="M4 82c0-12 44-12 44 0s-44 12-44 0Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M12 82c0-5 26-6 28 0" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M14 58.519999999999996C15.36 62.6 17.4 63.96 17.4 66a3.4 3.4 0 1 1-6.8 0C10.6 63.96 12.64 62.6 14 58.519999999999996Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M30 57.88C31.84 63.4 34.6 65.24 34.6 68a4.6 4.6 0 1 1-9.2 0C25.4 65.24 28.16 63.4 30 57.88Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="26" cy="52" r="2" fill="#000000"/>
<g transform="translate(64 42) rotate(14) scale(1.08)">
<ellipse cx="12" cy="-23" rx="7.6" ry="8.4" fill="#000000"/>
<path d="M3-15L14-9 8 6 20 17 14 34 6 33 10 21-4 14-14 28-31 31-30 24-19 21-8 4-7-5-16 3-19 14-24 12-21-5-6-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-10L22-1 30-8 33-2 22 9 8 2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M6 26H36M2 40H28M26 56L40 54" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"incons": """
<path d="M94 40L73.4 45.4L78.3 53.5L69 55.3L78.8 74.2L61 62.5L58.2 71.5L50.7 65.9L43.2 85.7L40 64.7L31.4 68.7L30.6 59.3L10.8 67L24.2 50.6L15.6 46.9L22 40L3 30.4L24.2 29.4L21.2 20.5L30.6 20.7L25 0.2L40 15.3L44.5 7.1L50.7 14.1L62.2 -3.7L61 17.5L70.2 15.4L69 24.7L90 21.3L73.4 34.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<g transform="translate(48 36) scale(.9) translate(-47 -40)">
<path d="M40 66L40 57C28 51 23 36 27 24C33 7 62 5 71 21C76 33 73 48 64 57L63 66Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M29 28L34 33 38 22 43 34 50 20 56 34 62 23 66 35 71 26" fill="none" stroke="#ffffff" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M34 45C38 50 44 50 47 45M54 45C57 50 63 50 66 45" fill="none" stroke="#ffffff" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<g transform="translate(27 72) rotate(-52) scale(.82)">
<path d="M-22-11L-6-16 9-18C16-19 22-14 23-8L24 8C24 15 18 18 12 18L-4 17-22 11Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-15L12-6M16-12L17-4M11-5C16-6 20-5 24-3M12 3C16 3 20 4 24 5M12 10C15 10 19 11 22 12" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6-4C2-8 12-6 13 0C13 5 6 6 0 4L-8 9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-26-13L-13-15-13 14-26 12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-24-6L-15-9M-24 1L-15-2M-24 8L-15 5" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<g transform="translate(96 0) scale(-1 1)">
<g transform="translate(27 72) rotate(-52) scale(.82)">
<path d="M-22-11L-6-16 9-18C16-19 22-14 23-8L24 8C24 15 18 18 12 18L-4 17-22 11Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-15L12-6M16-12L17-4M11-5C16-6 20-5 24-3M12 3C16 3 20 4 24 5M12 10C15 10 19 11 22 12" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6-4C2-8 12-6 13 0C13 5 6 6 0 4L-8 9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-26-13L-13-15-13 14-26 12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-24-6L-15-9M-24 1L-15-2M-24 8L-15 5" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
</g>
""",
	"clareza": """
<g transform="translate(48 26) scale(.72) translate(-48 -48)">
<path d="M5 48C20 23 36 17 48 17C62 17 78 25 91 48C78 71 62 79 48 79C34 79 20 73 5 48Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M14 48C26 32 36 27 48 27C62 27 72 34 82 48C72 62 62 69 48 69C35 69 26 64 14 48Z" fill="#ffffff"/>
<circle cx="48" cy="48" r="18" fill="#000000"/>
<circle cx="55" cy="41" r="5" fill="#ffffff"/>
</g>
<g transform="translate(34 68) rotate(50)">
<path d="M-5 26V-20L0-32 5-20V26Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-11 26H11V32H-11Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="translate(64 70) rotate(-58)">
<path d="M-5 26V-20L0-32 5-20V26Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-11 26H11V32H-11Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M64 62L52.7 63.5L56.6 69.6L50.5 65.7L49 77L47.5 65.7L41.4 69.6L45.3 63.5L34 62L45.3 60.5L41.4 54.4L47.5 58.3L49 47L50.5 58.3L56.6 54.4L52.7 60.5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="49" cy="62" r="3" fill="#ffffff"/>
""",
	"corrente": """
<path d="M31 18C49.6 30.4 80.6 28.5 93 14C80.6 37.5 46.5 39.4 31 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M39.3 33C51.9 43.1 77.2 41.6 89.8 29C77.2 49.4 49.4 50.9 39.3 33Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M39.9 48C54.2 55.8 73.7 54.6 78.9 44C73.7 61.1 52.3 62.3 39.9 48Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M48.3 63C56.5 68.5 70.3 67.7 75.8 59C70.3 73 55.1 73.8 48.3 63Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M56.6 78C58.8 81.2 66.8 80.7 72.6 74C66.8 84.7 58 85.2 56.6 78Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<g transform="translate(63 48) rotate(32) scale(.8)">
<path d="M-6-8C-14-10-16-16-14-21C-11-16-8-15-5-16C-2-19 2-19 5-16C8-15 11-16 14-21C16-16 14-10 6-8L7-3 15 1 18 18H-18L-15 1-7-3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5-11L-2-9M5-11L2-9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M37.2 79.5A30 30 0 1 1 37.2 20.5A30.1 30.1 0 0 0 37.2 79.5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<g transform="translate(22 50) rotate(58)">
<path d="M-4 18V-20L0-30 4-20V18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-10 18H10V24H-10Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-3.6 24H3.6V36H-3.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M6 86C20 80 34 82 46 90M50 90H86" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"tentaculo": """
<g transform="translate(68 34) scale(1.05)">
<path d="M-6-8C-14-10-16-16-14-21C-11-16-8-15-5-16C-2-19 2-19 5-16C8-15 11-16 14-21C16-16 14-10 6-8L7-3 15 1 18 18H-18L-15 1-7-3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5-11L-2-9M5-11L2-9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M2 92C22 58 40 74 52 54C60 42 66 46 90 46" fill="none" stroke="#ffffff" stroke-width="11" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M2 92C22 58 40 74 52 54C60 42 66 46 88 45C100 42 94 30 80 34C64 40 50 34 56 22" fill="none" stroke="#000000" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M4 76C10 46 26 48 30 30C34 16 46 6 62 6M14 96C34 82 44 90 62 74C72 64 82 66 94 58" fill="none" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M22 72C32 68 40 62 48 56" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"canhao": """
<path d="M34 42L96 18V78L34 54Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M38 45L96 36V60L38 51Z" fill="#ffffff"/>
<ellipse cx="60" cy="48" rx="6" ry="21" fill="none" stroke="#000000" stroke-width="3"/>
<ellipse cx="79" cy="48" rx="7" ry="29" fill="none" stroke="#000000" stroke-width="3.4"/>
<circle cx="31" cy="48" r="14" fill="#000000"/>
<circle cx="31" cy="48" r="6" fill="#ffffff"/>
<path d="M2 20L18 16C24 14 36 22 40 30C42 35 37 37 33 34L27 29 29 37C29 42 22 43 21 38L12 34 2 36Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<g transform="translate(0 96) scale(1 -1)">
<path d="M2 20L18 16C24 14 36 22 40 30C42 35 37 37 33 34L27 29 29 37C29 42 22 43 21 38L12 34 2 36Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
""",
	"canhaoG": """
<g transform="translate(20 24) rotate(16) scale(.68)">
<ellipse cx="12" cy="-23" rx="7.6" ry="8.4" fill="#000000"/>
<path d="M3-15L14-9 8 6 20 17 14 34 6 33 10 21-4 14-14 28-31 31-30 24-19 21-8 4-7-5-16 3-19 14-24 12-21-5-6-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-10L22-1 30-8 33-2 22 9 8 2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M32 26L46 18 82 66 66 76Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M38 27L44 24 78 66 72 70Z" fill="#ffffff"/>
<path d="M32 92L46 66 54 82 68 56 78 78 88 66 96 92Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M68 60L72 88M46 70L48 88" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M22 93H96" fill="none" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M80 16L82 24 90 26 82 28 80 36 78 28 70 26 78 24Z" fill="#000000"/>
<path d="M22 58L23.6 64.4 30 66 23.6 67.6 22 74 20.4 67.6 14 66 20.4 64.4Z" fill="#000000"/>
""",
	"alice": """
<g transform="translate(33 52) scale(.82) translate(-48 -46)">
<path d="M38 32C35 14 61 14 58 32C62 44 70 48 76 46C70 58 59 54 57 42L52 44 61 55 70 80 53 71 48 84 43 71 26 80 35 55 44 44 39 42C37 52 27 56 20 52C31 50 36 42 38 32Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="48" cy="30" r="6" fill="#ffffff"/>
<path d="M40 28C39 17 57 17 56 28C52 23 44 23 40 28Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="translate(76 40) rotate(214) scale(0.9)">
<path d="M-5 24V-24L0-38 5-24V24Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-12 24H12V31H-12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-4 31H4V46H-4Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M76 76C92 66 94 46 86 34M60 8C44 0 20 6 12 22" fill="none" stroke="#000000" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M6 30L8 14 20 24Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M58 84L74 92" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"tornado": """
<ellipse cx="16" cy="48" rx="6" ry="40" fill="none" stroke="#000000" stroke-width="6"/>
<ellipse cx="30" cy="48" rx="7.6" ry="34" fill="none" stroke="#000000" stroke-width="5.3"/>
<ellipse cx="44" cy="48" rx="9.2" ry="28" fill="none" stroke="#000000" stroke-width="4.6"/>
<ellipse cx="58" cy="48" rx="10.8" ry="22" fill="none" stroke="#000000" stroke-width="3.9000000000000004"/>
<path d="M2 22C30 6 54 20 76 36M2 74C28 92 58 80 76 62" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="translate(68 49) scale(1.05)">
<path d="M-22-11L-6-16 9-18C16-19 22-14 23-8L24 8C24 15 18 18 12 18L-4 17-22 11Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-15L12-6M16-12L17-4M11-5C16-6 20-5 24-3M12 3C16 3 20 4 24 5M12 10C15 10 19 11 22 12" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6-4C2-8 12-6 13 0C13 5 6 6 0 4L-8 9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-26-13L-13-15-13 14-26 12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-24-6L-15-9M-24 1L-15-2M-24 8L-15 5" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
""",
	"dente": """
<ellipse cx="48" cy="74" rx="43" ry="18" fill="none" stroke="#000000" stroke-width="6"/>
<ellipse cx="48" cy="74" rx="27" ry="10" fill="none" stroke="#000000" stroke-width="2.6"/>
<path d="M48 74V38" fill="none" stroke="#ffffff" stroke-width="6.199999999999999" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M48 74V38" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="48" cy="30" r="5" fill="#000000"/>
<g transform="translate(48 17) rotate(0)">
<path d="M0 0L-5.1 -2.9M0 0L-2.9 -5.1M0 0L0.0 -5.9M0 0L2.9 -5.1M0 0L5.1 -2.9M0 0V5.8500000000000005" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="7.8500000000000005" r="2.2" fill="#000000"/>
</g>
<g transform="translate(57.19102607907288 20.806249970017547) rotate(45)">
<path d="M0 0L-5.1 -2.9M0 0L-2.9 -5.1M0 0L0.0 -5.9M0 0L2.9 -5.1M0 0L5.1 -2.9M0 0V5.8500000000000005" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="7.8500000000000005" r="2.2" fill="#000000"/>
</g>
<g transform="translate(60.9999994292378 29.99614775172272) rotate(90)">
<path d="M0 0L-5.1 -2.9M0 0L-2.9 -5.1M0 0L0.0 -5.9M0 0L2.9 -5.1M0 0L5.1 -2.9M0 0V5.8500000000000005" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="7.8500000000000005" r="2.2" fill="#000000"/>
</g>
<g transform="translate(57.1964731735928 39.18830132110326) rotate(135)">
<path d="M0 0L-5.1 -2.9M0 0L-2.9 -5.1M0 0L0.0 -5.9M0 0L2.9 -5.1M0 0L5.1 -2.9M0 0V5.8500000000000005" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="7.8500000000000005" r="2.2" fill="#000000"/>
</g>
<g transform="translate(38.81442424368713 39.19919550966481) rotate(225)">
<path d="M0 0L-5.1 -2.9M0 0L-2.9 -5.1M0 0L0.0 -5.9M0 0L2.9 -5.1M0 0L5.1 -2.9M0 0V5.8500000000000005" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="7.8500000000000005" r="2.2" fill="#000000"/>
</g>
<g transform="translate(35.00000513685947 30.011556743478778) rotate(270)">
<path d="M0 0L-5.1 -2.9M0 0L-2.9 -5.1M0 0L0.0 -5.9M0 0L2.9 -5.1M0 0L5.1 -2.9M0 0V5.8500000000000005" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="7.8500000000000005" r="2.2" fill="#000000"/>
</g>
<g transform="translate(38.798082962040574 20.817150615058956) rotate(315)">
<path d="M0 0L-5.1 -2.9M0 0L-2.9 -5.1M0 0L0.0 -5.9M0 0L2.9 -5.1M0 0L5.1 -2.9M0 0V5.8500000000000005" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="7.8500000000000005" r="2.2" fill="#000000"/>
</g>
<g transform="translate(15 38) rotate(-22)">
<path d="M0 0L-7.8 -4.5M0 0L-4.5 -7.8M0 0L0.0 -9.0M0 0L4.5 -7.8M0 0L7.8 -4.5M0 0V9" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="11" r="2.2" fill="#000000"/>
</g>
<g transform="translate(81 28) rotate(26)">
<path d="M0 0L-7.8 -4.5M0 0L-4.5 -7.8M0 0L0.0 -9.0M0 0L4.5 -7.8M0 0L7.8 -4.5M0 0V9" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="11" r="2.2" fill="#000000"/>
</g>
<g transform="translate(23 14) rotate(-40)">
<path d="M0 0L-6.1 -3.5M0 0L-3.5 -6.1M0 0L0.0 -7.0M0 0L3.5 -6.1M0 0L6.1 -3.5M0 0V7" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="9" r="2.2" fill="#000000"/>
</g>
<g transform="translate(76 55) rotate(14)">
<path d="M0 0L-6.1 -3.5M0 0L-3.5 -6.1M0 0L0.0 -7.0M0 0L3.5 -6.1M0 0L6.1 -3.5M0 0V7" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="9" r="2.2" fill="#000000"/>
</g>
<g transform="translate(20 62) rotate(-10)">
<path d="M0 0L-5.2 -3.0M0 0L-3.0 -5.2M0 0L0.0 -6.0M0 0L3.0 -5.2M0 0L5.2 -3.0M0 0V6" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="8" r="2.2" fill="#000000"/>
</g>
""",
	"hound": """
<path d="M4 30H24M2 44H18" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="translate(56 36) scale(.78) translate(-48 -48)">
<path d="M4 66C12 56 16 44 24 38L19 7 39 26C47 24 54 26 60 32L94 46C96 52 92 58 86 58L68 58 84 66 76 73 56 68C48 76 40 82 40 95L32 84 22 94 22 80 6 88 14 74 3 74 12 68Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M50 36L64 40 52 45Z" fill="#ffffff"/>
<path d="M70 58L73 68 77 58ZM80 57L82 64 86 57Z" fill="#ffffff"/>
</g>
<g transform="translate(40 70) rotate(-52)">
<path d="M-4.6 30V-26L0-40 4.6-26V30Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-11 30H11V36H-11Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="translate(20 70) scale(.62)">
<g>
<ellipse cx="12" cy="-23" rx="7.6" ry="8.4" fill="#000000"/>
<path d="M3-15L14-9 8 6 20 17 14 34 6 33 10 21-4 14-14 28-31 31-30 24-19 21-8 4-7-5-16 3-19 14-24 12-21-5-6-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-10L22-1 30-8 33-2 22 9 8 2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
</g>
<path d="M60 84H88M52 92H74" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"dandelion": """
<g transform="translate(48 48) rotate(45)">
<path d="M-6 22V-34L0-50 6-34V22Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0-38V14" fill="none" stroke="#ffffff" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-13 22H13V29H-13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-4.6 29H4.6V50H-4.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M20 80C44 92 60 70 40 66C26 62 34 46 52 54C72 62 76 40 58 40C46 40 52 24 70 30C82 34 90 22 84 14" fill="none" stroke="#000000" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="translate(22 30) rotate(-40)">
<path d="M0 0L-8.7 -5.0M0 0L-5.0 -8.7M0 0L0.0 -10.0M0 0L5.0 -8.7M0 0L8.7 -5.0M0 0V10" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="12" r="2.2" fill="#000000"/>
</g>
<g transform="translate(40 16) rotate(-10)">
<path d="M0 0L-7.8 -4.5M0 0L-4.5 -7.8M0 0L0.0 -9.0M0 0L4.5 -7.8M0 0L7.8 -4.5M0 0V9" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="11" r="2.2" fill="#000000"/>
</g>
<g transform="translate(80 56) rotate(70)">
<path d="M0 0L-8.7 -5.0M0 0L-5.0 -8.7M0 0L0.0 -10.0M0 0L5.0 -8.7M0 0L8.7 -5.0M0 0V10" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="12" r="2.2" fill="#000000"/>
</g>
<g transform="translate(70 78) rotate(140)">
<path d="M0 0L-7.8 -4.5M0 0L-4.5 -7.8M0 0L0.0 -9.0M0 0L4.5 -7.8M0 0L7.8 -4.5M0 0V9" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="11" r="2.2" fill="#000000"/>
</g>
<g transform="translate(16 54) rotate(-80)">
<path d="M0 0L-6.1 -3.5M0 0L-3.5 -6.1M0 0L0.0 -7.0M0 0L3.5 -6.1M0 0L6.1 -3.5M0 0V7" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="9" r="2.2" fill="#000000"/>
</g>
""",
	"windblade": """
<path d="M47.5 2.4A50 50 0 0 1 47.5 97.6A112.5 112.5 0 0 0 47.5 2.4Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M64 20C78 36 78 64 64 80" fill="none" stroke="#ffffff" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M50 10C24-2 2 18 8 42" fill="none" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0 36L8 52 17 36Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M12 62H36M6 74H32M22 85H40" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"wakaze": """
<path d="M8 94L23 78C29 68 35 70 45 73L70 71C79 71 81 79 72 80L56 82 67 85C71 91 60 93 53 91L30 98Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M23 78L16 66C14 59 24 57 27 64L37 74Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="52" cy="38" r="22" fill="#000000"/>
<path d="M42 28C52 22 67 30 63 43C59 55 42 51 45 42C47 35 58 37 55 43" fill="none" stroke="#ffffff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="rotate(0 52 38)">
<path d="M66.2 6A35 35 0 0 1 78.8 60.5A81.6 81.6 0 0 0 66.2 6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(120 52 38)">
<path d="M66.2 6A35 35 0 0 1 78.8 60.5A81.6 81.6 0 0 0 66.2 6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(240 52 38)">
<path d="M66.2 6A35 35 0 0 1 78.8 60.5A81.6 81.6 0 0 0 66.2 6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
""",
	"wakazeG": """
<path d="M8 94L23 78C29 68 35 70 45 73L70 71C79 71 81 79 72 80L56 82 67 85C71 91 60 93 53 91L30 98Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M23 78L16 66C14 59 24 57 27 64L37 74Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<g transform="translate(52 38) scale(.74)">
<g transform="rotate(0 0 0)">
<path d="M-7-26L0-50 7-26 0-18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0-34L-11-46M0-34L11-46" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<g transform="rotate(60 0 0)">
<path d="M-7-26L0-50 7-26 0-18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0-34L-11-46M0-34L11-46" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<g transform="rotate(120 0 0)">
<path d="M-7-26L0-50 7-26 0-18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0-34L-11-46M0-34L11-46" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<g transform="rotate(180 0 0)">
<path d="M-7-26L0-50 7-26 0-18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0-34L-11-46M0-34L11-46" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<g transform="rotate(240 0 0)">
<path d="M-7-26L0-50 7-26 0-18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0-34L-11-46M0-34L11-46" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<g transform="rotate(300 0 0)">
<path d="M-7-26L0-50 7-26 0-18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0-34L-11-46M0-34L11-46" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M0-22L19-11V11L0 22-19 11V-11Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-19-11L0 0 19-11M0 0V22" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M4 24H18M2 40H16" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"thousand": """
<path d="M6.6 57.3A42 42 0 0 1 62.4 10.5A65.6 65.6 0 0 0 6.6 57.3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M79.7 65A38 38 0 0 1 25 84.9A94.9 94.9 0 0 0 79.7 65Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M64.3 12.2A36 36 0 0 1 83.2 64A80.7 80.7 0 0 0 64.3 12.2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M4 26L44 40M92 28L58 46M12 84L40 62M86 80L60 66M2 56L28 52M94 56L66 54" fill="none" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M62 2L38 42 56 44 34 94" fill="none" stroke="#ffffff" stroke-width="13" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M62 2 L39 42 L56 45 L34 94" fill="none" stroke="#000000" stroke-width="8" stroke-linejoin="miter" stroke-miterlimit="6"/>
""",
	"doentio": """
<path d="M105.8 51.8L82.1 53L90.8 63.1L78.2 59L86.4 81.3L71.9 62.5L68.6 75.4L64.7 62.6L51 82L58.3 59.4L45.8 64L54.1 53.6L30.4 53.4L53.1 46.5L42.2 38.8L55.5 39.7L42.2 20.1L60.8 34.9L60.9 21.6L67.7 33L76.3 10.9L74.7 34.6L85.7 27.1L80.2 39.2L103.2 33.8L82.8 45.9Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<g transform="translate(36 50) scale(1.45)">
<path d="M-22-11L-6-16 9-18C16-19 22-14 23-8L24 8C24 15 18 18 12 18L-4 17-22 11Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-15L12-6M16-12L17-4M11-5C16-6 20-5 24-3M12 3C16 3 20 4 24 5M12 10C15 10 19 11 22 12" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6-4C2-8 12-6 13 0C13 5 6 6 0 4L-8 9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-26-13L-13-15-13 14-26 12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-24-6L-15-9M-24 1L-15-2M-24 8L-15 5" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M22 46L34 40 40 48 52 42 58 50M34 40L38 30M40 48L44 60 54 62" fill="none" stroke="#ffffff" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M84 15C86 21 89 23 89 26a5 5 0 1 1-10 0C79 23 82 21 84 15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M90 71.2C91.6 76 94 77.6 94 80a4 4 0 1 1-8 0C86 77.6 88.4 76 90 71.2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M66 86.08C67.44 90.4 69.6 91.84 69.6 94a3.6 3.6 0 1 1-7.2 0C62.4 91.84 64.56 90.4 66 86.08Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M68 7.3999999999999995C69.2 11 71 12.2 71 14a3 3 0 1 1-6 0C65 12.2 66.8 11 68 7.3999999999999995Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M4 14C18 18 28 24 34 30M4 88C18 84 28 78 34 72" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"aurora": """
<g transform="translate(46 46) rotate(45) scale(0.9)">
<path d="M-5.5 16C-7-10-4-38 10-64C10-42 8-14 5.5 16Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M1 12C0-12 2-34 7-52" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6 15H6V21H-6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<g transform="rotate(0 0 27)">
<path d="M-2.6 18L0 10 2.6 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(36 0 27)">
<path d="M-2.6 18L0 12.72 2.6 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(72 0 27)">
<path d="M-2.6 18L0 10 2.6 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(108 0 27)">
<path d="M-2.6 18L0 12.72 2.6 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(144 0 27)">
<path d="M-2.6 18L0 10 2.6 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(180 0 27)">
<path d="M-2.6 18L0 12.72 2.6 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(216 0 27)">
<path d="M-2.6 18L0 10 2.6 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(252 0 27)">
<path d="M-2.6 18L0 12.72 2.6 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(288 0 27)">
<path d="M-2.6 18L0 10 2.6 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(324 0 27)">
<path d="M-2.6 18L0 12.72 2.6 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M0 17a10 10 0 1 0 .1 0Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="0" cy="27" r="3.4" fill="#ffffff"/>
<path d="M-4.6 36H4.6V58H-4.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-4.6 40L4.6 46M-4.6 46L4.6 52M4.6 40L-4.6 46" fill="none" stroke="#ffffff" stroke-width="1.3" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6 58H6V63H-6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M2 62C10 68 2 72 9 80" fill="none" stroke="#000000" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
""",
	"solcruz": """
<g transform="rotate(0 26 30)">
<path d="M23.4 13L26 1 28.6 13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(30 26 30)">
<path d="M23.4 13L26 5.640000000000001 28.6 13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(60 26 30)">
<path d="M23.4 13L26 1 28.6 13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(90 26 30)">
<path d="M23.4 13L26 5.640000000000001 28.6 13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(120 26 30)">
<path d="M23.4 13L26 1 28.6 13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(150 26 30)">
<path d="M23.4 13L26 5.640000000000001 28.6 13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(180 26 30)">
<path d="M23.4 13L26 1 28.6 13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(210 26 30)">
<path d="M23.4 13L26 5.640000000000001 28.6 13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(240 26 30)">
<path d="M23.4 13L26 1 28.6 13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(270 26 30)">
<path d="M23.4 13L26 5.640000000000001 28.6 13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(300 26 30)">
<path d="M23.4 13L26 1 28.6 13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(330 26 30)">
<path d="M23.4 13L26 5.640000000000001 28.6 13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<circle cx="26" cy="30" r="18" fill="#000000"/>
<circle cx="26" cy="30" r="12" fill="#ffffff"/>
<circle cx="26" cy="30" r="6" fill="#000000"/>
<g transform="translate(20 70) scale(.62)">
<ellipse cx="12" cy="-23" rx="7.6" ry="8.4" fill="#000000"/>
<path d="M3-15L14-9 8 6 20 17 14 34 6 33 10 21-4 14-14 28-31 31-30 24-19 21-8 4-7-5-16 3-19 14-24 12-21-5-6-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-10L22-1 30-8 33-2 22 9 8 2Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="translate(62 60) scale(1.3)">
<path d="M-6-8C-14-10-16-16-14-21C-11-16-8-15-5-16C-2-19 2-19 5-16C8-15 11-16 14-21C16-16 14-10 6-8L7-3 15 1 18 18H-18L-15 1-7-3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5-11L-2-9M5-11L2-9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M58 2L66 2 63 92 61 92Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M16 49L96 54 96 59 16 56Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M62 6V86M22 52.6L92 56" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M77 55L66.6 56.9L69.6 62.6L63.9 59.6L62 70L60.1 59.6L54.4 62.6L57.4 56.9L47 55L57.4 53.1L54.4 47.4L60.1 50.4L62 40L63.9 50.4L69.6 47.4L66.6 53.1Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="62" cy="55" r="4" fill="#ffffff"/>
""",
	"katana": """
<g transform="translate(48 48) rotate(45) scale(0.98)">
<path d="M-6 18C-8-10-5-36 9-62C10-42 9-12 6 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M1 14C0-10 1-32 6-50" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6 17H6V23H-6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-13 25a13 5 0 1 0 26 0a13 5 0 1 0-26 0Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5.5 30H5.5V54H-5.5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5.5 33L5.5 38M5.5 33L-5.5 38M-5.5 39L5.5 44M5.5 39L-5.5 44M-5.5 45L5.5 50M5.5 45L-5.5 50" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6 54H6V61H-6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
""",
	"drill": """
<g transform="translate(48 48) rotate(45) scale(0.86)">
<path d="M-10 28H10L13 56H-13Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-12 40H12" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-23 14C-25 24-19 31-10 31H10C19 31 25 24 23 14L16 8H-16Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-25 6H25V15H-25Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="-16" cy="10.5" r="2" fill="#ffffff"/>
<circle cx="-5" cy="10.5" r="2" fill="#ffffff"/>
<circle cx="6" cy="10.5" r="2" fill="#ffffff"/>
<circle cx="17" cy="10.5" r="2" fill="#ffffff"/>
<path d="M-19 6L0-66 19 6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-16-5C-4-3 8-9 15-11M-12-22C-2-20 7-25 11-27M-8-37C-1-35 5-39 7-41M-4-50C0-49 3-51 4-52M-18 4C-6 7 8 0 17-1" fill="none" stroke="#ffffff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M70 6C80 8 90 18 90 28M60 4C76-4 98 16 94 36" fill="none" stroke="#000000" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"hatchet": """
<g transform="translate(48 48) rotate(40) scale(0.98)">
<path d="M0-30V50" fill="none" stroke="#ffffff" stroke-width="10.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0-30V50" fill="none" stroke="#000000" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6 26H6V52H-6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-6 29L6 34M6 29L-6 34M-6 35L6 40M6 35L-6 40M-6 41L6 46M6 41L-6 46M-6 47L6 52M6 47L-6 52" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6-28L-23-34-4-42Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-8-46L6-52C13-55 15-60 16-64C19-57 23-53 30-51C39-40 40-23 32-8C29-15 25-20 21-22C19-17 15-17 12-19C10-26 6-28-8-28Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M28-48C34-38 34-25 30-16" fill="none" stroke="#ffffff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="0" cy="-39" r="3" fill="#ffffff"/>
<path d="M8-44C15-40 13-31 19-29C13-27 9-33 6-32Z" fill="#ffffff"/>
</g>
<circle cx="72" cy="62" r="3.6" fill="#000000"/>
<circle cx="64" cy="74" r="2.4" fill="#000000"/>
""",
	"rapier": """
<g transform="translate(48 48) rotate(45) scale(0.9)">
<path d="M-3.4 10L-2.4-44 2-66 4-44 3.6 10Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-24 4C-14 12-6 9 0 9C8 9 14 5 24 9" fill="none" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-2 11C-22 13-24 36-6 46" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M2 11C22 13 24 36 6 46" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-13 16C-6 33 9 32 16 21" fill="none" stroke="#000000" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-3.6 14H3.6V42H-3.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-3.6 17L3.6 22M3.6 17L-3.6 22M-3.6 23L3.6 28M3.6 23L-3.6 28M-3.6 29L3.6 34M3.6 29L-3.6 34M-3.6 35L3.6 40M3.6 35L-3.6 40" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0 42a8 8 0 1 0 .1 0Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M6 46L17 51 6 55Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="1.6" cy="48" r="1.8" fill="#ffffff"/>
<path d="M-7 57L-8 66-3 61 0 67 3 61 8 66 7 57Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
""",
	"karate": """
<path d="M8 82L24 60 42 78 26 94Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M17 71L34 86" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M26 60L40 46 66 14C71 8 80 14 76 20L66 35 81 19C87 13 94 21 89 27L68 52 57 69 42 77Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M66 35L52 50M74 40L60 55M40 46C50 46 55 56 50 62" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M10 40C16 24 30 12 48 8" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M18 48C24 34 34 24 48 20" fill="none" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"brawl": """
<path d="M98 32L81.4 35.4L86.3 44L77 40.7L76.5 57.6L70.3 41.8L62.6 48.2L64.3 38.4L47.6 40.9L62 32L54.4 25.6L64.3 25.6L59 9.5L70.3 22.2L75.3 13.6L77 23.3L91.9 15.3L81.4 28.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<g transform="translate(40 56) rotate(-30) scale(1.4)">
<path d="M-22-11L-6-16 9-18C16-19 22-14 23-8L24 8C24 15 18 18 12 18L-4 17-22 11Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-15L12-6M16-12L17-4M11-5C16-6 20-5 24-3M12 3C16 3 20 4 24 5M12 10C15 10 19 11 22 12" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6-4C2-8 12-6 13 0C13 5 6 6 0 4L-8 9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-26-13L-13-15-13 14-26 12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-24-6L-15-9M-24 1L-15-2M-24 8L-15 5" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M14 82C32 92 58 88 74 72" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"sambo": """
<path d="M2 30H28M0 48H18M6 66H30" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="translate(58 48) scale(1.45)">
<path d="M-22-11L-6-16 9-18C16-19 22-14 23-8L24 8C24 15 18 18 12 18L-4 17-22 11Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-15L12-6M16-12L17-4M11-5C16-6 20-5 24-3M12 3C16 3 20 4 24 5M12 10C15 10 19 11 22 12" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-6-4C2-8 12-6 13 0C13 5 6 6 0 4L-8 9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-26-13L-13-15-13 14-26 12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-24-6L-15-9M-24 1L-15-2M-24 8L-15 5" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-9-16L4-17 5 17-8 16Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-8-8L4-11M-8 2L4-1M-8 11L4 8" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M88 26C96 38 96 58 88 70" fill="none" stroke="#000000" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"kazerehai": """
<path d="M10 58C2 44 20 36 28 44C34 51 25 58 20 53" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M12 70C30 82 54 70 66 52C74 40 88 40 88 50C88 58 76 58 77 50" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M30 18C42 6 58 14 52 22C48 28 40 22 45 18" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="translate(48 48) rotate(40) scale(0.94)">
<path d="M-7 16C-11-14-8-42 12-64C15-44 12-14 8 16Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M4 12C7-16 8-38 11-58" fill="none" stroke="#ffffff" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-4 4C-1-2-7-8-3-13C1-18-4-24 0-29C4-34 0-40 4-44" fill="none" stroke="#ffffff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-16 16C-20 4-8 2-7 10L0 6 7 10C8 2 20 4 16 16C22 24 14 33 6 27H-6C-14 33-22 24-16 16Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="-7" cy="18" r="2.8" fill="#ffffff"/>
<circle cx="7" cy="18" r="2.8" fill="#ffffff"/>
<path d="M-8 25L-4 22 0 26 4 22 8 25" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-5.5 29H5.5V54H-5.5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5 34L5 39M5 34L-5 39M-5 44L5 49M5 44L-5 49" fill="none" stroke="#ffffff" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0 53a7 7 0 1 0 .1 0Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
""",
	"lancara": """
<g transform="translate(48 48) rotate(45) scale(0.88)">
<path d="M0-12V62" fill="none" stroke="#ffffff" stroke-width="7.3999999999999995" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0-12V62" fill="none" stroke="#000000" stroke-width="4.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0 54L7 61 0 70-7 61Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-2-4C-18 2-8 22-24 36C-14 32-6 22-4 10ZM3-2C16 8 6 22 16 30C8 30 0 16 0 6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-3-6C-24-8-30-28-24-42C-22-32-18-30-14-30C-20-26-10-16-3-18ZM3-6C24-8 30-28 24-42C22-32 18-30 14-30C20-26 10-16 3-18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-6-24L-14-33-7-38-9-49 0-68 9-49 7-38 14-33 6-24Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0-60L3-42 0-29-3-42Z" fill="#ffffff"/>
<circle cx="0" cy="-18" r="4" fill="#ffffff"/>
</g>
""",
	"lancaserp": """
<g transform="translate(48 48) rotate(45) scale(0.88)">
<path d="M0-12V52" fill="none" stroke="#ffffff" stroke-width="7.3999999999999995" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0-12V52" fill="none" stroke="#000000" stroke-width="4.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0 50V66M-10 49C-10 59-4 59 0 56C4 59 10 59 10 49" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-4-20C-23-17-28-38-15-54C-18-37-13-30-4-30ZM4-20C23-17 28-38 15-54C18-37 13-30 4-30Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5-22L-9-42 0-68 9-42 5-22Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M9-8C-18-16-11-24 4-27C17-30 13-38-2-40C-13-42-9-50 3-52" fill="none" stroke="#ffffff" stroke-width="8.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M9-8C-18-16-11-24 4-27C17-30 13-38-2-40C-13-42-9-50 3-52" fill="none" stroke="#000000" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0-57C9-59 15-55 15-50C10-46 4-46 0-48Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="8" cy="-53" r="1.7" fill="#ffffff"/>
<path d="M15-50L21-49 25-53M21-49L25-46" fill="none" stroke="#000000" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<ellipse cx="0" cy="-12" rx="4" ry="4" fill="none" stroke="#000000" stroke-width="3"/>
</g>
""",
	"rubra": """
<g transform="translate(48 48) rotate(45) scale(0.94)">
<path d="M-10 18L-15-4-9-22-16-40-8-50 0-62 8-50 10-38 16-22 11-6 12 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0-58L1-30-1 16M1-30L-13-40M1-30L13-22M-1-4L-12-4M0-6L11-10M-8-50L1-44 8-50" fill="none" stroke="#ffffff" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-20 15L-8 18 0 12 8 18 20 10 16 25 6 23H-6L-19 28Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="0" cy="20" r="3" fill="#ffffff"/>
<path d="M-5 25H5V50H-5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5 28L5 33M5 28L-5 33M-5 34L5 39M5 34L-5 39M-5 40L5 45M5 40L-5 45" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0 49L9 57 0 66-9 57Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-4 57H4" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
""",
	"maul": """
<g transform="translate(48 48) rotate(45) scale(0.92)">
<path d="M0-28V54" fill="none" stroke="#ffffff" stroke-width="9.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0-28V54" fill="none" stroke="#000000" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-5 30H5V54H-5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5 33L5 38M5 33L-5 38M-5 39L5 44M5 39L-5 44M-5 45L5 50M5 45L-5 50" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-7 54H7V62H-7Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-22-56H22V-26H-22Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-31-59H-21V-23H-31ZM21-59H31V-23H21Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-21-50H21M-21-32H21" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="-12" cy="-41" r="2.6" fill="#ffffff"/>
<circle cx="0" cy="-41" r="2.6" fill="#ffffff"/>
<circle cx="12" cy="-41" r="2.6" fill="#ffffff"/>
</g>
""",
	"cacadora": """
<g transform="translate(48 48) rotate(45) scale(0.9)">
<path d="M-8 16C-10-10-7-34 10-58C12-36 10-8 8 16Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5 8C-2 5-2 0-5-3ZM-6-14C-1-13-2-22-6-24ZM-4-33C1-31 2-39-1-42ZM7 4C3 2 3-4 8-7ZM8-24C5-26 5-30 8-33Z" fill="#ffffff"/>
<circle cx="1" cy="-14" r="1.8" fill="#ffffff"/>
<circle cx="-1" cy="0" r="1.3" fill="#ffffff"/>
<circle cx="4" cy="-30" r="1.2" fill="#ffffff"/>
<path d="M0 14a14 11 0 1 0 .1 0Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="-8" cy="25" r="2.6" fill="#ffffff"/>
<circle cx="8" cy="25" r="2.6" fill="#ffffff"/>
<circle cx="0" cy="18" r="2" fill="#ffffff"/>
<path d="M-5 36H5V54H-5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5 39L5 44M5 39L-5 44M-5 45L5 50M5 45L-5 50" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0 56C12 58 6 66 14 68" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M11 64L22 68 17 74 9 70Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
""",
	"saqueadora": """
<path d="M16 88C12 60 58 70 44 46C36 30 78 30 72 8" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="translate(48 48) rotate(45) scale(0.94)">
<path d="M-14 8L-14-4-24-8-13-13-23-22-13-27-22-36-13-40-14-46 2-64 10-56 19-42 14-22 17 8Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M11-52L12-42 9-22 11 6" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0-42V-32M-3-24L3-20-3-16M0-10V2M-3-37H3M-3-4H3" fill="none" stroke="#ffffff" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-25 8C-27-4-19-6-18 2L-9 8H9L18 2C19-6 27-4 25 8L15 18H-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="0" cy="13" r="4.4" fill="#ffffff"/>
<path d="M-5.5 18H5.5V48H-5.5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5.5 21L5.5 26M5.5 21L-5.5 26M-5.5 27L5.5 32M5.5 27L-5.5 32M-5.5 33L5.5 38M5.5 33L-5.5 38M-5.5 39L5.5 44M5.5 39L-5.5 44" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<ellipse cx="0" cy="56" rx="7" ry="7" fill="none" stroke="#000000" stroke-width="5"/>
</g>
<path d="M8 72C32 86 28 52 50 46C72 40 62 22 88 18" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"hook": """
<path d="M36 62C14 66 8 82 22 87C38 93 54 82 42 74C30 68 14 76 20 84C28 93 62 92 88 72" fill="none" stroke="#000000" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="translate(55 40) rotate(45) scale(0.88)">
<path d="M0-18V24" fill="none" stroke="#ffffff" stroke-width="8.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0-18V24" fill="none" stroke="#000000" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>
<ellipse cx="0" cy="30" rx="6" ry="6" fill="none" stroke="#000000" stroke-width="3.6"/>
<path d="M0-18C-4-42-30-36-26-6" fill="none" stroke="#ffffff" stroke-width="7.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0-18C-4-42-30-36-26-6" fill="none" stroke="#000000" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0-18C4-42 30-36 26-6" fill="none" stroke="#ffffff" stroke-width="7.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0-18C4-42 30-36 26-6" fill="none" stroke="#000000" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-32-12L-21-10-25 6ZM32-12L21-10 25 6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0-18V-34" fill="none" stroke="#ffffff" stroke-width="7.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0-18V-34" fill="none" stroke="#000000" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-7-32L0-48 7-32Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-8-21H8V-12H-8Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
""",
	"picareta": """
<g transform="translate(46 52) rotate(45) scale(0.94)">
<path d="M0-30V54" fill="none" stroke="#ffffff" stroke-width="9.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0-30V54" fill="none" stroke="#000000" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-3 32H3M-3 39H3M-3 46H3" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-7-45C12-50 32-42 43-14C27-30 14-32-7-30Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-7-45C-18-45-26-39-30-33L-39-37-34-21-20-24C-18-29-14-31-7-31Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-9-49H9V-27H-9Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="0" cy="-38" r="3" fill="#ffffff"/>
</g>
""",
	"botas": """
<path d="M30 8H64L62 56C72 60 86 62 90 74V82H28L32 50Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M28 8H66V18H28Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M38 24L56 24 54 52 40 52Z" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M31 34H63M32 46H62" fill="none" stroke="#000000" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M31 30H63M32 50H62" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M62 64C72 66 84 70 84 82M30 72H60" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M22 83H92V92H22Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="34" cy="87.5" r="2" fill="#ffffff"/>
<circle cx="48" cy="87.5" r="2" fill="#ffffff"/>
<circle cx="62" cy="87.5" r="2" fill="#ffffff"/>
<circle cx="76" cy="87.5" r="2" fill="#ffffff"/>
<circle cx="86" cy="87.5" r="2" fill="#ffffff"/>
<path d="M64 30L76 34 72 52 62 48Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M69 37L77 20" fill="none" stroke="#ffffff" stroke-width="5.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M69 37L77 20" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"carretel": """
<path d="M62 46C86 40 90 62 74 70C62 76 50 70 40 82" fill="none" stroke="#000000" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M56 8c8 0 14 13 14 30s-6 30-14 30-14-13-14-30S48 8 56 8Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M28 17H56C63 27 63 49 56 59H28Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M36 18C43 30 43 46 36 58M43 18C50 30 50 46 43 58M50 18C57 30 57 46 50 58" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M28 8c8 0 15 13 15 30S36 68 28 68 13 55 13 38 20 8 28 8Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M28 14V62M18 24L38 52M38 24L18 52" fill="none" stroke="#ffffff" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="28" cy="38" r="6" fill="#ffffff"/>
<path d="M28 38L9 42V56" fill="none" stroke="#ffffff" stroke-width="6.199999999999999" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M28 38L9 42V56" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M48 72H56L52 95Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<ellipse cx="52" cy="69" rx="4.6" ry="4.6" fill="none" stroke="#000000" stroke-width="3"/>
<path d="M63 72H71L67 95Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<ellipse cx="67" cy="69" rx="4.6" ry="4.6" fill="none" stroke="#000000" stroke-width="3"/>
<path d="M78 72H86L82 95Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<ellipse cx="82" cy="69" rx="4.6" ry="4.6" fill="none" stroke="#000000" stroke-width="3"/>
""",
	"retalhadora": """
<g transform="translate(48 48) rotate(45) scale(0.94)">
<path d="M-6 14C-8-10-5-34 12-62C11-50 9-45 9-39C18-38 17-28 9-27C18-24 17-13 9-14C18-11 16-1 8-2C15 2 13 10 7 14Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0 8C-1-18 2-36 8-50M9-39C4-38 4-34 6-32M9-27C4-26 4-22 6-20M9-14C4-13 4-9 6-7" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-13 14C-18 6-12 0-7 5C-8-4 3-6 4 6C10 2 17 9 12 15C19 19 13 30 5 25L-6 27C-15 29-20 18-13 14Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="-4" cy="14" r="2.6" fill="#ffffff"/>
<circle cx="5" cy="14" r="2.6" fill="#ffffff"/>
<path d="M-7 21L-3 19 0 22 3 19 7 21M-9 8C-13 6-15 8-15 11" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-5 28H5V52H-5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5 31L5 36M5 31L-5 36M-5 37L5 42M5 37L-5 42M-5 43L5 48M5 43L-5 48" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0 51a7 7 0 1 0 .1 0Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-3 58C-1 54 5 56 2 60" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M58 76C76 76 86 66 78 60C71 55 66 65 74 67" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"starcutter": """
<g transform="translate(48 48) rotate(45) scale(0.94)">
<path d="M-9 8L-10-20-18-28-9-32-9-48 3-64 12-46 10-10 17 0 9 3 9 8Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-4 4L-5-44 3-56 6-42 4 4Z" fill="#ffffff"/>
<path d="M0 0L2-14-1-22 1-44" fill="none" stroke="#000000" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-10 8H10L12 20H-12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-24-2L-12 12-5 12-5 19H-15L-22 9ZM24-2L12 12 5 12 5 19H15L22 9Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5.5 20H5.5V46H-5.5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5.5 23L5.5 28M5.5 23L-5.5 28M-5.5 29L5.5 34M5.5 29L-5.5 34M-5.5 35L5.5 40M5.5 35L-5.5 40M-5.5 41L5.5 46M5.5 41L-5.5 46" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-8 46H8L0 62Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<ellipse cx="10" cy="26" rx="3.6" ry="4.4" fill="none" stroke="#000000" stroke-width="2.2"/>
<ellipse cx="13.564829440245742" cy="33" rx="2" ry="4.4" fill="none" stroke="#000000" stroke-width="2.2"/>
<ellipse cx="13.23398561527836" cy="40" rx="3.6" ry="4.4" fill="none" stroke="#000000" stroke-width="2.2"/>
<ellipse cx="9.369017223427006" cy="47" rx="2" ry="4.4" fill="none" stroke="#000000" stroke-width="2.2"/>
</g>
""",
	"escudo": """
<g transform="rotate(0 48 48)">
<path d="M37 21C37 10 46 3 58 1L69 4C59 9 57 14 59 22Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(45 48 48)">
<path d="M37 21C37 10 46 3 58 1L69 4C59 9 57 14 59 22Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(90 48 48)">
<path d="M37 21C37 10 46 3 58 1L69 4C59 9 57 14 59 22Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(135 48 48)">
<path d="M37 21C37 10 46 3 58 1L69 4C59 9 57 14 59 22Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(180 48 48)">
<path d="M37 21C37 10 46 3 58 1L69 4C59 9 57 14 59 22Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(225 48 48)">
<path d="M37 21C37 10 46 3 58 1L69 4C59 9 57 14 59 22Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(270 48 48)">
<path d="M37 21C37 10 46 3 58 1L69 4C59 9 57 14 59 22Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<g transform="rotate(315 48 48)">
<path d="M37 21C37 10 46 3 58 1L69 4C59 9 57 14 59 22Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M34 15H62L81 34V62L62 81H34L15 62V34Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M37 23H59L73 37V59L59 73H37L23 59V37Z" fill="none" stroke="#ffffff" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="rotate(45 48 48)">
<path d="M44.5 35L48 24 51.5 35Z" fill="#ffffff"/>
</g>
<g transform="rotate(135 48 48)">
<path d="M44.5 35L48 24 51.5 35Z" fill="#ffffff"/>
</g>
<g transform="rotate(225 48 48)">
<path d="M44.5 35L48 24 51.5 35Z" fill="#ffffff"/>
</g>
<g transform="rotate(315 48 48)">
<path d="M44.5 35L48 24 51.5 35Z" fill="#ffffff"/>
</g>
<circle cx="48" cy="48" r="12" fill="#ffffff"/>
<path d="M48 35L55 48 48 61 41 48Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="48" cy="28" r="2.4" fill="#ffffff"/>
<circle cx="68" cy="48" r="2.4" fill="#ffffff"/>
<circle cx="48" cy="68" r="2.4" fill="#ffffff"/>
<circle cx="28" cy="48" r="2.4" fill="#ffffff"/>
""",
	"teia": """
<path d="M10 86L58 38" fill="none" stroke="#000000" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M58 38L92 6" fill="none" stroke="#000000" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M58 38L94 38" fill="none" stroke="#000000" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M58 38L58 2" fill="none" stroke="#000000" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M58 38L28 8" fill="none" stroke="#000000" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M58 38L90 68" fill="none" stroke="#000000" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M58 16Q68 24 75 21Q72 31 82 38Q70 44 75 57Q63 53 58 59M58 16Q50 24 42 21Q46 31 34 38M58 28Q63 32 67 29Q67 34 70 38Q64 42 68 50Q61 47 58 49M58 28Q54 32 49 29Q50 34 46 38" fill="none" stroke="#000000" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="58" cy="38" r="4.6" fill="#000000"/>
<circle cx="10" cy="86" r="7" fill="#000000"/>
<circle cx="10" cy="86" r="2.6" fill="#ffffff"/>
<path d="M18 66 L32 66 L27 76 L40 74" fill="none" stroke="#000000" stroke-width="2.8" stroke-linejoin="miter" stroke-miterlimit="6"/>
""",
	"sal": """
<ellipse cx="48" cy="69" rx="39" ry="19" fill="none" stroke="#000000" stroke-width="8" stroke-dasharray="13 3 5 3 9 3"/>
<circle cx="24" cy="88" r="2" fill="#000000"/>
<circle cx="52" cy="93" r="2" fill="#000000"/>
<circle cx="80" cy="82" r="2" fill="#000000"/>
<circle cx="90" cy="60" r="2" fill="#000000"/>
<circle cx="8" cy="60" r="2" fill="#000000"/>
<path d="M31 30L44 8 63 13 72 34 60 61 40 59 27 44Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M44 8L50 36 63 13M50 36L60 61M50 36L27 44" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M44 13L48 33 32 41 34 30Z" fill="#ffffff"/>
<circle cx="51" cy="73" r="2.6" fill="#000000"/>
<circle cx="43" cy="66" r="1.8" fill="#000000"/>
""",
	"frasco": """
<path d="M39 22H57V32L74 46V76L61 90H35L22 76V46L39 32Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M29 49L40 40V80L29 72Z" fill="#ffffff"/>
<path d="M48 40L59 58 48 80 37 58ZM48 40V80M37 58H59" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M22 68C40 76 58 76 74 68" fill="none" stroke="#ffffff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M36 17H60V24H36Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M40 4H56L53 17H43Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M80 12L82 20 90 22 82 24 80 32 78 24 70 22 78 20Z" fill="#000000"/>
<path d="M14 24L15.2 28.8 20 30 15.2 31.2 14 36 12.8 31.2 8 30 12.8 28.8Z" fill="#000000"/>
""",
	"oleo": """
<path d="M36 34H60C78 40 88 54 86 68C84 85 68 92 48 92C28 92 12 85 10 68C8 54 18 40 36 34Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M22 56C24 48 30 43 36 41" fill="none" stroke="#ffffff" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M34 25H62V36H34Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M39 24C34 10 48 12 52 2C57 10 70 12 57 25Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M12 66C34 77 62 77 84 66" fill="none" stroke="#ffffff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M47 36C55 44 52 52 57 61C59 68 50 72 47 65C46 56 43 46 39 36Z" fill="#ffffff"/>
<path d="M51 76C57 83 55 87 50 87C45 87 45 82 51 76Z" fill="#ffffff"/>
""",
	"isca": """
<path d="M70 14C78 18 82 24 82 32M72 4C86 6 94 18 93 30" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M58 15C69 13 78 20 75 31C71 53 56 83 10 90C30 77 40 62 40 46C40 30 46 17 58 15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<ellipse cx="62" cy="22" rx="12" ry="6" transform="rotate(24 62 22)" fill="#000000" stroke="#ffffff" stroke-width="2.6"/>
<path d="M43 36C50 44 61 48 72 45" fill="none" stroke="#ffffff" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M40 50C48 58 57 60 64 59M37 64C42 68 48 70 55 70" fill="none" stroke="#ffffff" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M46 30C20 24 14 54 30 70" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"lampiao": """
<path d="M36 20C32 0 64 0 60 20" fill="none" stroke="#000000" stroke-width="4.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M27 28L48 13 69 28Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M24 27H72V34H24Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M28 34H68L71 74H25Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M32 38H64L66 70H30Z" fill="#ffffff"/>
<path d="M48 42C58 54 57 62 48 69C39 62 38 54 48 42Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M48 53C52 58 51 62 48 64C45 62 44 58 48 53Z" fill="#ffffff"/>
<path d="M40 34L38 74M56 34L58 74" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M22 73H74V81H22Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M32 81H64L58 91H38Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M6 50H16M80 50H90M9 30L18 35M87 30L78 35M9 70L18 65M87 70L78 65" fill="none" stroke="#000000" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"trio": """
<g transform="rotate(0 48 52)">
<path d="M48 34L42 20 43 4 48 0 53 4 54 20Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M48 6V28" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M37 1H59V8H37Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M28 8L36 26M68 8L60 26" fill="none" stroke="#000000" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<g transform="rotate(120 48 52)">
<path d="M48 34L42 20 43 4 48 0 53 4 54 20Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M48 6V28" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M37 1H59V8H37Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M28 8L36 26M68 8L60 26" fill="none" stroke="#000000" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<g transform="rotate(240 48 52)">
<path d="M48 34L42 20 43 4 48 0 53 4 54 20Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M48 6V28" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M37 1H59V8H37Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M28 8L36 26M68 8L60 26" fill="none" stroke="#000000" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<ellipse cx="48" cy="52" rx="40" ry="40" fill="none" stroke="#000000" stroke-width="2.4"/>
<g transform="translate(48 52) scale(.92)">
<path d="M-6-8C-14-10-16-16-14-21C-11-16-8-15-5-16C-2-19 2-19 5-16C8-15 11-16 14-21C16-16 14-10 6-8L7-3 15 1 18 18H-18L-15 1-7-3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5-11L-2-9M5-11L2-9" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
</g>
""",
	"traje": """
<g fill="#000000">
<path d="M17 6h14l4 6 6 30-9-4-8 5-8-5-9 4 6-30z"/>
<path d="m27 14-9 13h6l-3 11 10-14h-6z" fill="#ffffff"/>
</g>
""",
	"original": """
<g fill="#000000">
<path d="M16 6h6l2 12 2-12h6l12 9-4 11-5-2v18H13V24l-5 2-4-11z"/>
<path d="M19 8l5 16 5-16-5 6z" fill="#ffffff"/>
<path d="M13 31h22v4H13z" fill="#ffffff"/>
</g>
""",
	"akademia": """
<g fill="#000000">
<path d="M7 10l9-6 4 2-6 38-7-4zM41 10l-9-6-4 2 6 38 7-4z"/>
<path d="M20 6h8l-2 6 4 22-6 9-6-9 4-22z"/>
</g>
""",
	"armadura": """
<g fill="#000000">
<path d="M14 5l5 4h10l5-4 10 8-5 9-4-2v11l-11 4-11-4V20l-4 2-5-9zm9 9v19h2V14z"/>
<path d="m13 35 11 4 11-4 2 9-9-2-4-3-4 3-9 2z"/>
</g>
""",
	"primeva": """
<path d="M62 17L84 14 92 30 86 45 70 40 61 29Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M62 29L77 26 84 14M77 26L86 45" fill="none" stroke="#ffffff" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
<g transform="translate(96 0) scale(-1 1)">
<path d="M62 17L84 14 92 30 86 45 70 40 61 29Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M62 29L77 26 84 14M77 26L86 45" fill="none" stroke="#ffffff" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
</g>
<path d="M28 28L40 20 48 26 56 20 68 28 72 48 63 66 67 80 48 88 29 80 33 66 24 48Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M28 28L40 44 24 48M40 44L48 26M68 28L57 46 72 48M40 44L48 66 57 46M33 66L48 66 63 66M48 66L48 88" fill="none" stroke="#ffffff" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M52 22L44 38 54 47 43 59 51 70 46 86" fill="none" stroke="#ffffff" stroke-width="4.2" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"natal": """
<g fill="#000000">
<path d="M10 33c1-13 8-25 20-25 8 0 12 7 12 17l-5-1c-1-5-3-7-5-7 4 5 5 10 5 16z"/>
<circle cx="40" cy="28" r="5"/>
<rect x="6" y="34" width="34" height="8" rx="4"/>
</g>
""",
	"vestes": """
<g fill="#000000">
<path d="M2 30c8-2 10-6 12-12 3-8 17-8 20 0 2 6 4 10 12 12-6 7-14 6-22 4-8 2-16 3-22-4z"/>
<path d="m33 18 5-13 2 9 5-5-5 14z"/>
</g>
""",
	"corpo": """
<g fill="#000000">
<circle cx="24" cy="9" r="6"/>
<path d="M15 18h18l8 16-5 2-5-9-1 8 3 11h-7l-2-9-2 9h-7l3-11-1-8-5 9-5-2z"/>
</g>
""",
	"osso": """
<g transform="translate(48 48) rotate(45) scale(0.94)">
<path d="M-5 18L-6-36C-5-48 1-56 14-62C7-52 7-42 8-30L7 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M1 14V-44" fill="none" stroke="#ffffff" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-4 10C-12 9-18 1-17 -5C-12 0-9 1-3 1Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="1" cy="6" r="2" fill="#ffffff"/>
<path d="M-4 -3C-12 -4-18 -12-17 -18C-12 -13-9 -12-3 -12Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="1" cy="-7" r="2" fill="#ffffff"/>
<path d="M-4 -16C-12 -17-18 -25-17 -31C-12 -26-9 -25-3 -25Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="1" cy="-20" r="2" fill="#ffffff"/>
<path d="M-4 -29C-12 -30-18 -38-17 -44C-12 -39-9 -38-3 -38Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="1" cy="-33" r="2" fill="#ffffff"/>
<path d="M-4 -42C-12 -43-18 -51-17 -57C-12 -52-9 -51-3 -51Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="1" cy="-46" r="2" fill="#ffffff"/>
<path d="M-24 10C-22 30-9 32 0 25C9 32 22 30 24 10L16 17 14 23 10 18 6 24 0 19-6 24-10 18-14 23-16 17Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5 29H5V48H-5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-5 32L5 37M5 32L-5 37M-5 38L5 43M5 38L-5 43" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0 46a9 9 0 0 1 9 9l-4 3v5h-10v-5l-4-3a9 9 0 0 1 9-9Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="-3.6" cy="54" r="2.4" fill="#ffffff"/>
<circle cx="3.6" cy="54" r="2.4" fill="#ffffff"/>
</g>
""",
	"geada": """
<g transform="translate(48 48) rotate(45) scale(0.92)">
<path d="M-7 14L-11-16-5-22-14-31-4-37 0-66 5-39 13-35 5-24 10-14 7 14Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M0-58V12M0-30L-8-34M0-20L7-30M0-6L-6-12" fill="none" stroke="#ffffff" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-18 17a18 5.4 0 1 0 36 0a18 5.4 0 1 0-36 0Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-4 22H4V48H-4Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-4 25L4 30M4 25L-4 30M-4 31L4 36M4 31L-4 36M-4 37L4 42M4 37L-4 42M-4 43L4 48M4 43L-4 48" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0 47L8 56 0 65-8 56Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
<path d="M72 53V71M63 62H81M65.7 55.7L78.3 68.3M78.3 55.7L65.7 68.3" fill="none" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M28 19V33M21 26H35M23.1 21.1L32.9 30.9M32.9 21.1L23.1 30.9" fill="none" stroke="#000000" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"chifre": """
<g transform="translate(48 48) rotate(45) scale(0.94)">
<path d="M0-30V52" fill="none" stroke="#ffffff" stroke-width="9.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0-30V52" fill="none" stroke="#000000" stroke-width="7" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-4 2L4 7M-4 11L4 16M-4 20L4 25M-4 29L4 34" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0 52a6 6 0 1 0 .1 0Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M2-46C18-60 38-52 40-22C35-12 29-6 24-3C28-22 21-30 2-28Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-2-46C-14-56-27-54-33-38C-23-44-15-40-2-30Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M10-50C22-50 31-40 32-27M-9-48C-17-50-23-48-27-43" fill="none" stroke="#ffffff" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-9-49H9V-26H-9Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="0" cy="-37" r="4" fill="#ffffff"/>
</g>
<path d="M72 8C84 16 74 20 82 30C68 28 70 20 72 8Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="86" cy="40" r="2.4" fill="#000000"/>
""",
	"noite": """
<path d="M16.7 59A30 30 0 1 1 59 16.7A32.6 32.6 0 0 0 16.7 59Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<g transform="translate(48 48) rotate(45) scale(0.98)">
<path d="M-5 18C-6-8-3-36 12-62C11-40 7-10 5 18Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M4 12C5-14 8-36 10-50" fill="none" stroke="#ffffff" stroke-width="1.2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-10 4C-18-10-6-18-12-32M12-8C20-20 12-26 18-40" fill="none" stroke="#000000" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M0 17a10 10 0 1 0 .1 0Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-7 25H-3V29H-7ZM3 25H7V29H3ZM-2 19H2V23H-2ZM-2 31H2V35H-2Z" fill="#ffffff"/>
<path d="M-4.6 37H4.6V58H-4.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-4.6 40L4.6 45M4.6 40L-4.6 45M-4.6 46L4.6 51M4.6 46L-4.6 51M-4.6 52L4.6 57M4.6 52L-4.6 57" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-5 58H5V63H-5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
</g>
""",
	"rifle": """
<g transform="translate(48 48) rotate(45) scale(0.94)">
<path d="M-5 14L6 12 9 30 18 60 0 63-5 40-7 26Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-3 30C2 34 4 44 8 52" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-5-24H6V14H-5Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-3-36H3V14H-3Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-2.6-70H2.6V-36H-2.6Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-4-72H4V-65H-4Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-15-30H-6V8H-15Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-18-42H-4V-30H-18ZM-16 8H-5V17H-16Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M5 2L14 9" fill="none" stroke="#ffffff" stroke-width="5.199999999999999" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M5 2L14 9" fill="none" stroke="#000000" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="15" cy="10" r="3.6" fill="#000000"/>
<path d="M6 12C16 14 16 28 6 27M8 17L10 22" fill="none" stroke="#000000" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>
</g>
""",
	"escopeta": """
<g transform="translate(48 48) rotate(45) scale(0.9)">
<path d="M-7 10H8L10 24C16 28 24 40 26 53L8 60 1 40C-1 34-6 30-7 26Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M4 24C10 30 16 40 19 52" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-13-46H-1V8H-13ZM1-46H13V8H1Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-9-42V4M5-42V4" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="-7" cy="-47" r="5" fill="#000000"/>
<circle cx="7" cy="-47" r="5" fill="#000000"/>
<circle cx="-7" cy="-47.5" r="2.4" fill="#ffffff"/>
<circle cx="7" cy="-47.5" r="2.4" fill="#ffffff"/>
<path d="M-14-22H14V4C11 10-11 10-14 4Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-14-15H14M-14-8H14M-14-1H14" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M-14 6H14V18H-14Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-7 18C-19 21-17 36-6 31M-9 21L-10 27" fill="none" stroke="#000000" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"/>
</g>
""",
	"pistola": """
<g transform="rotate(-14 48 48)">
<path d="M11 25H86L91 30V43L84 47H11L7 36Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M11 32H84" fill="none" stroke="#ffffff" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M18 36V44M24 36V44M30 36V44" fill="none" stroke="#ffffff" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M85 30H93V43H85Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="90" cy="36.5" r="2.4" fill="#ffffff"/>
<path d="M22 47H76L72 55H40Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M13 25L17 16 24 25ZM74 25L77 18 82 25Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M17 47H44L36 87 11 82Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M20 57L37 60M18 66L34 69M16 75L32 78" fill="none" stroke="#ffffff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M44 47C44 68 64 68 63 55M49 52L53 62" fill="none" stroke="#000000" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>
</g>
""",
	"steel": """
<path d="M14 56L58 40 82 52 38 70Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M14 56L38 70V82L14 68Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M38 70L82 52V64L38 82Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M38 70L82 52M14 56L38 70V82" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M26 34L66 18 84 28 44 46Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M26 34L44 46V56L26 44Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M44 46L84 28V38L44 56Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M44 46L84 28M26 34L44 46V56" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="52" cy="30" r="2.4" fill="#ffffff"/>
<circle cx="60" cy="58" r="2" fill="#ffffff"/>
<circle cx="48" cy="63" r="1.6" fill="#ffffff"/>
<path d="M36 34L44 33 46 38" fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"bone": """
<g transform="translate(48 48) rotate(45) scale(0.84)">
<path d="M-7-30C-20-26-26-40-15-44C-20-58-2-58 0-47C2-58 20-58 15-44C26-40 20-26 7-30L6 30C20 26 26 40 15 44C20 58 2 58 0 47C-2 58-20 58-15 44C-26 40-20 26-6 30Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M-2-20L3-8-3 2 2 12M-3 2L-6 7" fill="none" stroke="#ffffff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
</g>
""",
	"frost": """
<path d="M48 86L18 50 22 28 38 18 48 30 58 18 74 28 78 50Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M48 86L36 48 22 28M48 86L62 46 74 28M36 48L48 30 62 46ZM18 50L36 48M78 50L62 46" fill="none" stroke="#ffffff" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
<path d="M39 44L48 33 50 45Z" fill="#ffffff"/>
<path d="M72 5L73.8 12.2 81 14 73.8 15.8 72 23 70.2 15.8 63 14 70.2 12.2Z" fill="#000000"/>
<path d="M22 8L23.2 12.8 28 14 23.2 15.2 22 20 20.8 15.2 16 14 20.8 12.8Z" fill="#000000"/>
""",
	"horn": """
<path d="M20 84L16 68 24 72 28 62 36 70 42 64 44 78C70 68 76 42 62 14C88 26 94 68 66 82C50 90 34 90 20 84Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M46 76C54 82 56 84 58 87M58 68C68 72 72 76 76 72M66 54C76 56 80 58 86 54M68 40C76 40 80 38 83 36M66 28C70 27 73 25 75 23" fill="none" stroke="#ffffff" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"amber": """
<path d="M48 8C60 30 78 42 76 62C74 78 62 88 48 88S22 78 20 62C18 42 36 30 48 8Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M48 24C56 40 68 48 67 62C66 74 58 80 48 80S30 74 29 62C28 48 40 40 48 24Z" fill="#ffffff"/>
<path d="M48 50C54 50 56 62 48 70C40 62 42 50 48 50Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M44 56L34 50M52 56L62 50M43 62L33 66M53 62L63 66M46 50L42 42M50 50L54 42" fill="none" stroke="#000000" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
""",
	"souls": """
<path d="M50 8C54 26 76 36 74 58C72 76 62 86 48 86S22 76 22 60C22 48 30 42 34 34C36 44 40 48 44 48C40 32 44 20 50 8Z" fill="#000000" stroke="#ffffff" stroke-width="1.4" stroke-linejoin="round"/>
<circle cx="39" cy="62" r="5" fill="#ffffff"/>
<circle cx="57" cy="62" r="5" fill="#ffffff"/>
<path d="M42 74C46 70 52 70 55 74C52 80 46 80 42 74Z" fill="#ffffff"/>
""",
	"none": """
<g fill="#000000">
<path d="M14 23h20v2H14z"/>
</g>
""",
}
const FLAT := ["traje", "original", "akademia", "armadura", "natal", "vestes", "corpo", "none"]
const MATERIALS := ["steel", "bone", "frost", "horn", "amber", "souls"]

static var _cache := {}
static var _silhouettes := {}


static func silhouette_for(item_id: String) -> ImageTexture:
	if not ART.has(item_id) or item_id in FLAT:
		return null
	if not _silhouettes.has(item_id):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96" fill="none">%s</svg>' % ART[item_id]
		var image := Image.new()
		if image.load_svg_from_string(svg) == OK:
			_silhouettes[item_id] = ImageTexture.create_from_image(image)
	return _silhouettes.get(item_id)


static func texture_for(item_id: String, size: int = 64, selected: bool = false) -> ImageTexture:
	if size <= 0:
		return null
	var id := item_id
	if (id.begins_with("mat_") or id.begins_with("mat:")) and id.substr(4) in MATERIALS:
		id = id.substr(4)
	if not ART.has(id):
		id = "none"
	var key := Vector2i(size, int(selected))
	var variants: Dictionary = _cache.get_or_add(id, {})
	if not variants.has(key):
		variants[key] = Stencil.draw(ART[id], OUTFIT if id in FLAT else DRAWING, size, selected)
	return variants[key]
