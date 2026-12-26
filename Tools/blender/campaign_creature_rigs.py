"""Anatomical bone contracts for the campaign creatures."""

CREATURES = {
    "fubuki": "wolf", "cogumelo_golem": "golem", "dragao_filhote": "dragon",
    "lobo_meianoite": "feral", "lobo_void": "wolf", "elemental_de_neve": "snow",
    "nightslasher": "demon", "john_montaria": "horse",
}

BIPEDS = {"golem", "demon"}


def hierarchy(kind):
    bones = {
        "Root": None, "Pelvis": "Root", "Spine": "Pelvis", "Chest": "Spine",
        "Neck": "Chest", "Head": "Neck", "Jaw": "Head",
    }
    for i in range(1, 5):
        bones[f"Tail_{i}"] = "Pelvis" if i == 1 else f"Tail_{i-1}"
    if kind in BIPEDS:
        for i in range(1, 5):
            del bones[f"Tail_{i}"]
    if kind == "horse":
        bones["Socket_Rider"] = "Spine"
    for side in ("L", "R"):
        if kind not in BIPEDS | {"dragon"}:
            bones[f"Ear_{side}"] = "Head"
        if kind in BIPEDS:
            chains = [("Chest", "Shoulder UpperArm LowerArm Hand"),
                      ("Pelvis", "UpperLeg LowerLeg Foot Toes")]
        else:
            chains = [("Chest", "Scapula ForeUpper ForeLower ForePaw"),
                      ("Pelvis", "HindUpper HindLower Hock HindPaw")]
        if kind == "dragon":
            chains.append(("Chest", "WingShoulder WingElbow WingWrist"))
        for parent, chain in chains:
            for part in chain.split():
                name = f"{part}_{side}"
                bones[name] = parent
                parent = name
    return bones
