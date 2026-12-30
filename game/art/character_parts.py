"""Shared Godot-space Blender primitives for the traveler and residents."""
from math import cos, sin, tau, pi
from mathutils import Vector
import bpy


class Part:
    def __init__(self):
        self.verts = []
        self.colors = []
        self.polys = []

    def ring(self, points, color):
        start = len(self.verts)
        rgb = [int(color[i:i+2], 16) / 255 for i in (0, 2, 4)]
        for x, y, z in points:
            self.verts.append((x, -z, y))
            self.colors.extend((*rgb, 1.0))
        return list(range(start, len(self.verts)))

    def surface(self, rows, color, closed=True, caps=False):
        prev = None
        for row in rows:
            ids = self.ring(row, color)
            if prev is None:
                if caps:
                    self.polys.append(tuple(ids))
            else:
                for i in range(0 if closed else 1, len(ids)):
                    self.polys.append((prev[i-1], ids[i-1], ids[i], prev[i]))
            prev = ids
        if caps:
            self.polys.append(tuple(reversed(ids)))

    def profile(self, color, levels, n=12, arc=None, warp=None):
        # Cross sections are (height, half width, half depth, [forward, side]).
        def point(level, angle):
            y, w, d, *offsets = level
            z, x = (offsets + [0, 0])[:2]
            p = (x + w*sin(angle), y, z + d*cos(angle))
            return warp(*p, angle) if warp else p

        angles = ([arc[0] + (arc[1]-arc[0])*i/n for i in range(n+1)]
                  if arc else [tau*i/n for i in range(n)])
        # sin/cos traverse the section clockwise when seen from below.
        self.surface([[point(level, -a) for a in angles] for level in levels],
                     color, not arc, not arc)

    def oval(self, color, x, y, z, w, h, d, n=9):
        levels = []
        steps = 4 if max(w, h, d) < .04 else 6
        for i in range(steps+1):
            a = (i/steps-.5)*pi
            r = max(.03, cos(a))
            levels.append((y + h*sin(a), w*r, d*r, z, x))
        self.profile(color, levels, n)

    def stroke(self, color, points, radius=.006, n=5):
        points = list(map(Vector, points))
        rows = []
        for i, p in enumerate(points):
            along = (points[min(i+1, len(points)-1)] - points[max(i-1, 0)]).normalized()
            if i == 0:
                axis = along.orthogonal()
            across = along.cross(axis).normalized()
            axis = across.cross(along).normalized()
            rows.append([p + radius * (axis*cos(tau*k/n) - across*sin(tau*k/n)) for k in range(n)])
        self.surface(rows, color, caps=True)

    def panel(self, color, path, depth):
        # Shape in the XY plane, with a curved or flat front surface.
        points = [(x, y, depth(x, y) if callable(depth) else depth) for x, y in path]
        self.polys.append(tuple(self.ring(points, color)))

    def finish(self, name, pivot=(0, 0, 0)):
        data = bpy.data.meshes.new(name)
        origin = Vector((pivot[0], -pivot[2], pivot[1]))
        data.from_pydata([Vector(p)-origin for p in self.verts], [], self.polys)
        for p in data.polygons:
            p.use_smooth = len(p.vertices) == 4
        attr = data.color_attributes.new(name="Enamel", type="BYTE_COLOR", domain="POINT")
        attr.data.foreach_set("color_srgb", self.colors)
        data.color_attributes.active_color = attr
        data.update()
        obj = bpy.data.objects.new(name, data)
        obj.location = origin
        bpy.context.scene.collection.objects.link(obj)


def band(m, color, y, w, d, h, z=0, x=0, **kwargs):
    m.profile(color, [(y, w, d, z, x), (y+h, w, d, z, x)], **kwargs)


def face(m, complexion):
    m.profile(complexion,[(1.22,.26,.27,.06),(1.31,.413,.367,.065),
                          (1.51,.437,.389,.071),(1.83,.446,.39,.063),(1.94,.364,.345)])
    # Pure black is reserved for the two eye quads. knight.gdshader
    # sizes these in whole pixel pairs around their projected centers.
    for s in (-1,1):
        x = s*.18
        m.panel("000000",[(x-.056,1.4),(x+.056,1.4),(x+.056,1.58),(x-.056,1.58)],.486)
