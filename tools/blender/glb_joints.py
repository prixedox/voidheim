# Puts a glb's skin joints in a given order. The engine's BodyMesh reads bones by index, in its own order
# (pilot_engine.ENGINE_BONES); Blender's glTF exporter writes them in its own, which has changed between
# versions. Rewrites the skin's joint list, the node order, its inverse bind matrices and every
# JOINTS_0 index in place.
import json
import struct

SIZES = {5121: 1, 5123: 2, 5125: 4}
FORMATS = {5121: "B", 5123: "H", 5125: "I"}


def reorder_joints(path, order):
    data = bytearray(open(path, "rb").read())
    json_len = struct.unpack_from("<I", data, 12)[0]
    gltf = json.loads(data[20:20 + json_len])
    bin_start = 20 + json_len + 8
    skin = gltf["skins"][0]
    names = [gltf["nodes"][j]["name"] for j in skin["joints"]]
    assert sorted(names) == sorted(order), "joints %s are not %s" % (names, order)
    new_index = {old: order.index(name) for old, name in enumerate(names)}

    def view_of(accessor):
        acc = gltf["accessors"][accessor]
        view = gltf["bufferViews"][acc["bufferView"]]
        return acc, bin_start + view.get("byteOffset", 0) + acc.get("byteOffset", 0), view.get("byteStride")

    acc, at, _ = view_of(skin["inverseBindMatrices"])
    mats = [bytes(data[at + 64 * i:at + 64 * (i + 1)]) for i in range(acc["count"])]
    for old, m in enumerate(mats):
        data[at + 64 * new_index[old]:at + 64 * (new_index[old] + 1)] = m
    skin["joints"] = [skin["joints"][names.index(name)] for name in order]
    # Godot numbers the skeleton's bones as it walks the node tree in node-index order, so the joints become
    # the first nodes, in order, and every reference to a node is renumbered.
    joints = skin["joints"]
    perm = joints + [i for i in range(len(gltf["nodes"])) if i not in joints]
    renum = {old: new for new, old in enumerate(perm)}
    gltf["nodes"] = [gltf["nodes"][i] for i in perm]
    for node in gltf["nodes"]:
        if "children" in node:
            node["children"] = sorted(renum[c] for c in node["children"])
    for scene in gltf.get("scenes", []):
        scene["nodes"] = [renum[n] for n in scene["nodes"]]
    for sk in gltf["skins"]:
        sk["joints"] = [renum[j] for j in sk["joints"]]
        if "skeleton" in sk:
            sk["skeleton"] = renum[sk["skeleton"]]
    assert not gltf.get("animations"), "reorder_joints does not renumber animation targets"

    done = set()
    for mesh in gltf["meshes"]:
        for prim in mesh["primitives"]:
            a = prim["attributes"].get("JOINTS_0")
            if a is None or a in done:
                continue
            done.add(a)
            acc, at, stride = view_of(a)
            size, fmt = SIZES[acc["componentType"]], FORMATS[acc["componentType"]]
            stride = stride or size * 4
            for i in range(acc["count"]):
                for k in range(4):
                    p = at + i * stride + k * size
                    struct.pack_into("<" + fmt, data, p, new_index[struct.unpack_from("<" + fmt, data, p)[0]])

    text = json.dumps(gltf, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    out = data[:12] + struct.pack("<II", len(text), 0x4E4F534A) + text + data[20 + json_len:]
    struct.pack_into("<I", out, 8, len(out))
    open(path, "wb").write(out)
