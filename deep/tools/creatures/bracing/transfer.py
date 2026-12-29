"""Use the existing GLB's rest transforms and exact animation samples, even for grounded clips."""
import json
import struct


def read(path):
    with path.open("rb") as f:
        assert f.read(8) == b"glTF\2\0\0\0"
        _, size, tag = struct.unpack("<II4s", f.read(12))
        assert tag == b"JSON"
        doc = json.loads(f.read(size))
        size, tag = struct.unpack("<I4s", f.read(8))
        assert tag == b"BIN\0"
        return doc, f.read(size)


def write(doc,binary,output):
    doc["buffers"][0]["byteLength"] = len(binary)
    raw = json.dumps(doc, separators=(",", ":")).encode()
    raw += b" " * (-len(raw) % 4)
    output.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 28 + len(raw) + len(binary), len(raw), b"JSON")
                       + raw + struct.pack("<I4s", len(binary), b"BIN\0") + binary)
