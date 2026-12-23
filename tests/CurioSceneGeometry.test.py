"""Analytical world-camera checks; these do not replace a Studio capture."""
import itertools
import json
import math
import re
import unittest
from pathlib import Path


def subtract(a, b):
    return tuple(x - y for x, y in zip(a, b))


def dot(a, b):
    return sum(x * y for x, y in zip(a, b))


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def unit(v):
    length = math.sqrt(dot(v, v))
    return tuple(x / length for x in v)


def segment_intersects_box(start, end, center, size):
    lo, hi = 0.0, 1.0
    for origin, destination, middle, span in zip(start, end, center, size):
        delta = destination - origin
        low, high = middle - span / 2, middle + span / 2
        if abs(delta) < 1e-9:
            if not low <= origin <= high:
                return False
            continue
        entry, exit_ = sorted(((low - origin) / delta, (high - origin) / delta))
        lo, hi = max(lo, entry), min(hi, exit_)
        if lo > hi:
            return False
    return hi >= 0 and lo <= 1


class SceneGeometryTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        world = json.loads(Path("default.project.json").read_text())["tree"]["Workspace"]
        cls.head = world["Customer"]["Head"]["$properties"]
        cls.hair = world["Customer"]["Hair"]["$properties"]
        cls.body = world["Customer"]["Body"]["$properties"]
        cls.counter = world["Counter"]["$properties"]
        client = Path("src/client/CurioClient.client.luau").read_text()
        camera = re.search(r"CFrame\.lookAt\(Vector3\.new\(([^)]+)\),\s*Vector3\.new\(([^)]+)\)\)", client)
        if not camera:
            raise AssertionError("world inspection camera not found")
        cls.eye, cls.target = (tuple(float(n.strip()) for n in group.split(",")) for group in camera.groups())
        cls.head_center = tuple(cls.head["CFrame"][:3])
        mesh_scale = world["Customer"]["Head"]["HeadMesh"]["$properties"]["Scale"]
        cls.head_size = tuple(size * scale for size, scale in zip(cls.head["Size"], mesh_scale))

    def corners(self):
        for signs in itertools.product((-1, 1), repeat=3):
            yield tuple(c + s * span / 2 for c, span, s in zip(self.head_center, self.head_size, signs))

    def test_counter_does_not_block_head_corners(self):
        center, size = self.counter["CFrame"][:3], self.counter["Size"]
        for corner in self.corners():
            self.assertFalse(segment_intersects_box(self.eye, corner, center, size))

    def test_head_projects_inside_injected_landscape_viewports(self):
        # The actual in-game FOV and rendered UI are deliberately not inferred.
        forward = unit(subtract(self.target, self.eye))
        right = unit(cross(forward, (0, 1, 0)))
        up = unit(cross(right, forward))
        tangent = math.tan(math.radians(70) / 2)
        for width, height in ((565, 338), (677, 338)):
            for corner in self.corners():
                relative = subtract(corner, self.eye)
                depth = dot(relative, forward)
                self.assertGreater(depth, 0)
                x = 0.5 + dot(relative, right) / (2 * depth * tangent * width / height)
                y = 0.5 - dot(relative, up) / (2 * depth * tangent)
                self.assertTrue(0 <= x <= 1 and 0 <= y <= 1, (width, height, x, y))
                self.assertTrue(30 <= y * height <= 140, (width, height, y))

    def test_head_is_larger_without_entering_the_bubble(self):
        # Calculated at 70°; GUI insets, actual FOV and rendering need Studio QA.
        forward = unit(subtract(self.target, self.eye))
        right = unit(cross(forward, (0, 1, 0)))
        up = unit(cross(right, forward))
        tangent = math.tan(math.radians(35))
        for width in (565, 677):
            projected = []
            for corner in self.corners():
                relative = subtract(corner, self.eye)
                depth = dot(relative, forward)
                projected.append((width / 2 + 169 * dot(relative, right) / (depth * tangent),
                                  169 - 169 * dot(relative, up) / (depth * tangent)))
            xs = [point[0] for point in projected]
            self.assertGreater(max(xs) - min(xs), 60)
            self.assertLess(max(xs), width / 2 + 70)

    def test_hair_and_upper_torso_fit_above_preview(self):
        # 70° and 58 px top inset are injected Studio dimensions, not a render.
        forward = unit(subtract(self.target, self.eye))
        up = unit(cross(unit(cross(forward, (0, 1, 0))), forward))
        tangent = math.tan(math.radians(35))
        for name, props, upper_half in (("hair", self.hair, False), ("upper torso", self.body, True)):
            center = list(props["CFrame"][:3])
            size = list(props["Size"])
            if upper_half:
                center[1] += size[1] / 4
                size[1] /= 2
            for signs in itertools.product((-1, 1), repeat=3):
                corner = tuple(c + sign * span / 2 for c, span, sign in zip(center, size, signs))
                self.assertFalse(segment_intersects_box(self.eye, corner, self.counter["CFrame"][:3], self.counter["Size"]))
                relative = subtract(corner, self.eye)
                y = 169 - 169 * dot(relative, up) / (dot(relative, forward) * tangent)
                self.assertGreaterEqual(y, 12, (name, y))
                self.assertLess(y, 58 + 130 * 280 / 338, (name, y))


if __name__ == "__main__":
    unittest.main()
