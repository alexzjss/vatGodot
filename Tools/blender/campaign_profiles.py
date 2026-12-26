"""Campaign art direction: VRoid base and independently painted modular silhouettes."""

from dataclasses import dataclass


@dataclass(frozen=True)
class Profile:
    name: str
    base: str
    hair: str
    hair_cut: str
    skin: str
    eyes: str
    top: str
    under: str
    legs: str
    boots: str
    accent: str
    outfit: str
    width: float = 1.0
    stern: float = .20
    sleeves: float = 1.0
    coat_end: float = 0.0


PROFILES = {
    "caim": Profile("Caim", "Male", "665850", "swept", "d9a88c", "84804f", "d9d0bd", "bbad93",
                    "3a3f4c", "3b2a20", "8d8884", "henley", 1.06, .29, .76),
    "ekklai": Profile("Ekklai", "Male", "211e28", "fringe", "efd0bb", "544853", "4d5058", "33323d",
                      "2b2a33", "29232a", "74737e", "street", .93, .08, .45),
    "musashi": Profile("Musashi", "Male", "ded7c7", "wild", "f0d2bd", "937353", "353c4c", "191b29",
                      "24232c", "242026", "a08765", "swordsman", .99, .32, .76, .80),
    "mizu": Profile("Mizu", "Female", "281c1c", "choppy", "e8bd98", "62a167", "e07a1f", "b95819",
                    "38272c", "3a2e2c", "4196b8", "tee", 1, .10, .37),
    "andromeda": Profile("Andromeda", "Female", "e6e6ee", "shoulder", "f4d9cc", "bb273b", "242026", "16151b",
                        "302c35", "211f29", "b5a080", "scarf", .95, .12, 1, .86),
    "kenny": Profile("Kenny", "Male", "e4d3a5", "spikes", "eec3a2", "626076", "2b53a2", "171820",
                     "23242c", "23202a", "a0adb9", "harness", 1.03, .40),
    "snape": Profile("Snape", "Male", "99938d", "bald", "c9a794", "7d745c", "b0a184", "7c725e",
                     "2e2b28", "2c2019", "5a3a28", "apron", .97, .31, .67),
    "manto": Profile("HomemDeManto", "Male", "694329", "swept", "dcae90", "6b5441", "26232b", "3c3743",
                     "201e25", "2a201a", "544450", "cloak", 1.03, .15, 1, .37),
    "newt": Profile("Newt", "Male", "805234", "waves", "efc6a8", "718168", "273757", "5c6458",
                    "35302e", "38261b", "b48a57", "tailcoat", .98, .12, 1, .65),
    "oren": Profile("OrenWinchester", "Male", "523526", "nape", "d6a285", "6a785f", "716b70", "1e1c25",
                    "2c3850", "4a3222", "807267", "flannel", 1.07, .27, .66),
    "barone": Profile("Barone", "Male", "4c454a", "temples", "c28a6c", "6e583c", "25242b", "17161e",
                      "1f1d25", "201b25", "c9a24e", "boxer", 1.16, .38, .71),
    "yamanaka": Profile("ReiYamanaka", "Female", "4a326f", "long", "f2d0bc", "8158a5", "e8e2e6", "282033",
                        "31204a", "201928", "c9a24e", "court", .99, .15, 1, .18),
    "seraphine": Profile("Seraphine", "Female", "98b9d7", "ice", "f4d6c6", "6fadc7", "273a6a", "e9edf5",
                         "20283c", "1a1c28", "b9c4d8", "armor", 1.02, .25, 1, .60),
    "john": Profile("John", "Male", "d6c3a0", "none", "d6c3a0", "ee832b", "292125", "322125",
                    "2a2227", "35231c", "79747d", "duster", 1.08, .3, 1, .48),
}
