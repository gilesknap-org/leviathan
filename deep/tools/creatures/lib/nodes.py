"""Tiny expression language over Blender shader nodes."""
import bpy


class S:
    """A socket (or constant) that understands arithmetic."""

    def __init__(self, g, v, kind="f"):
        self.g, self.v, self.kind = g, v, kind

    def _m(self, op, *o, clamp=False):
        g = self.g
        if self.kind == "v" or any(isinstance(x, S) and x.kind == "v" for x in o):
            n = g.t.nodes.new("ShaderNodeVectorMath")
            n.operation = op
            for i, x in enumerate((self,) + o):
                g.put(n.inputs[i], x, vec=True)
            return S(g, n.outputs[0], "v")
        n = g.t.nodes.new("ShaderNodeMath")
        n.operation, n.use_clamp = op, clamp
        for i, x in enumerate((self,) + o):
            g.put(n.inputs[i], x)
        return S(g, n.outputs[0])

    def __add__(s, o): return s._m("ADD", o)
    __radd__ = __add__
    def __sub__(s, o): return s._m("SUBTRACT", o)
    def __rsub__(s, o): return S(s.g, o)._m("SUBTRACT", s)
    def __mul__(s, o): return s._m("MULTIPLY", o)
    __rmul__ = __mul__
    def __truediv__(s, o): return s._m("DIVIDE", o)
    def __pow__(s, o): return s._m("POWER", o)
    def abs(s): return s._m("ABSOLUTE")
    def min(s, o): return s._m("MINIMUM", o)
    def max(s, o): return s._m("MAXIMUM", o)
    def sin(s): return s._m("SINE")
    def clamp(s): return s._m("ADD", 0.0, clamp=True)

    def step(s, a, b):
        """Smoothstep from a to b (b may be below a)."""
        n = s.g.t.nodes.new("ShaderNodeMapRange")
        n.interpolation_type = "SMOOTHSTEP"
        flip = b < a
        s.g.put(n.inputs[0], s)
        n.inputs[1].default_value, n.inputs[2].default_value = (b, a) if flip else (a, b)
        n.inputs[3].default_value, n.inputs[4].default_value = (1, 0) if flip else (0, 1)
        return S(s.g, n.outputs[0])


class Graph:
    def __init__(self, tree):
        self.t = tree

    def put(self, inp, x, vec=False):
        if isinstance(x, S):
            x = x.v
        if isinstance(x, bpy.types.NodeSocket):
            self.t.links.new(x, inp)
        elif hasattr(inp, "default_value"):
            try:
                n = len(inp.default_value)
                x = tuple(x) if hasattr(x, "__len__") else (x,) * 3
                inp.default_value = x + (1.0,) * (n - len(x))
            except TypeError:
                inp.default_value = x

    def attr(self, name, vec=False):
        n = self.t.nodes.new("ShaderNodeAttribute")
        n.attribute_name = name
        return S(self, n.outputs["Vector" if vec else "Fac"], "v" if vec else "f")

    def noise(self, p, size, detail=4, rough=0.5, distort=0.0, seed=0.0):
        """0..1, mean 0.5. size is the feature size in metres."""
        n = self.t.nodes.new("ShaderNodeTexNoise")
        n.noise_dimensions = "4D"
        self.put(n.inputs["Vector"], p)
        for k, v in dict(W=seed * 3.7, Scale=1 / size, Detail=detail, Roughness=rough, Distortion=distort).items():
            self.put(n.inputs[k], v)
        return S(self, n.outputs["Fac"])

    def veins(self, p, size, width=0.06, detail=2, seed=0.0):
        """1 on thin wandering lines."""
        return ((self.noise(p, size, detail, 0.5, 0.6, seed) - 0.5).abs()).step(width, 0.0)

    def cells(self, p, size, feature="F1", jitter=1.0):
        n = self.t.nodes.new("ShaderNodeTexVoronoi")
        n.feature = feature
        self.put(n.inputs["Vector"], p)
        self.put(n.inputs["Scale"], 1 / size)
        self.put(n.inputs["Randomness"], jitter)
        return S(self, n.outputs["Distance"])

    def mix(self, t, a, b):
        """Blend floats or colours."""
        if all(not isinstance(x, tuple) and (not isinstance(x, S) or x.kind == "f") for x in (a, b)):
            a = a if isinstance(a, S) else S(self, a)
            return a + (b - a) * t
        n = self.t.nodes.new("ShaderNodeMix")
        n.data_type = "RGBA"
        self.put(n.inputs[0], t)
        self.put(n.inputs[6], a)
        self.put(n.inputs[7], b)
        return S(self, n.outputs[2], "c")

    def tint(self, c, f):
        """Multiply a colour by a float."""
        n = self.t.nodes.new("ShaderNodeMix")
        n.data_type, n.blend_type = "RGBA", "MULTIPLY"
        n.inputs[0].default_value = 1
        self.put(n.inputs[6], c)
        self.put(n.inputs[7], f)
        return S(self, n.outputs[2], "c")
