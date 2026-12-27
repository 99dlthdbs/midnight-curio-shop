import json
import math
import re
import unittest
from pathlib import Path


class ShopLayoutTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.world = json.loads(Path('default.project.json').read_text())['tree']['Workspace']

    def bounds(self, name, axis):
        properties = self.world[name]['$properties']
        center = properties['CFrame'][axis]
        half = properties['Size'][axis] / 2
        return center - half, center + half

    def test_owner_customer_and_door_form_a_clear_route(self):
        counter_back, counter_front = self.bounds('Counter', 2)
        spawn_back, spawn_front = self.bounds('SpawnLocation', 2)
        body = self.world['Customer']['Body']['$properties']
        customer_z = body['CFrame'][2]
        self.assertGreater(spawn_back, self.bounds('BackWall', 2)[1])
        self.assertLess(spawn_front, counter_back)
        self.assertGreater(customer_z - body['Size'][2] / 2, counter_front)
        self.assertLess(customer_z, self.bounds('FrontHeader', 2)[0])
        self.assertGreater(self.bounds('DoorRightFrame', 0)[0] - self.bounds('DoorLeftFrame', 0)[1], 5)
        self.assertLess(self.bounds('WindowLeftShelf', 0)[1], -3)
        self.assertGreater(self.bounds('WindowRightShelf', 0)[0], 3)
        self.assertGreaterEqual(self.bounds('Sidewalk', 2)[1], self.bounds('FrontHeader', 2)[1] + 5)
        spawn = self.world['SpawnLocation']['$properties']['CFrame'][:3]
        self.assertLess(math.dist(spawn, body['CFrame'][:3]), 12)
        self.assertEqual(self.world['SpawnLocation']['$properties']['CFrame'][11], -1)

    def test_windows_and_display_shelves_face_the_street(self):
        for side in ('Left', 'Right'):
            window = self.world['Front' + side + 'Window']['$properties']
            shelf = self.world['Window' + side + 'Shelf']['$properties']
            self.assertEqual(window['Material'], 'Glass')
            self.assertGreater(window['Transparency'], 0.4)
            self.assertLess(shelf['CFrame'][2], window['CFrame'][2])
            self.assertGreater(shelf['CFrame'][1], self.bounds('Front' + side + 'Sill', 1)[1])
        client = Path('src/client/CurioClient.client.luau').read_text()
        self.assertIn('replacement:PivotTo(CFrame.new(-9, 3.6, 10.4) * CFrame.Angles(0, math.pi, 0))', client)
        self.assertIn('ledge.CanCollide, ledge.CanTouch, ledge.CanQuery = false, false, false', client)
        self.assertIn('count and count > 0 and displayFolder or nil', client)
        label = re.search(r'displayAnchor\.Position = Vector3\.new\(([^)]+)\)', client)
        self.assertIsNotNone(label)
        x, y, z = [float(value.strip()) for value in label.group(1).split(',')]
        shelf = self.world['WindowLeftUpperShelf']['$properties']
        self.assertLessEqual(abs(x - shelf['CFrame'][0]), shelf['Size'][0] / 2)
        self.assertGreater(y, self.bounds('Floor', 1)[1])
        self.assertLess(y, self.bounds('WindowLeftShelf', 1)[0])
        self.assertLess(z, self.bounds('WindowLeftUpperShelf', 2)[0])
        self.assertIn('displayBillboard.AlwaysOnTop = false', client)
        self.assertIn('displayBillboard.MaxDistance = 45', client)
        for field in ('CanCollide', 'CanTouch', 'CanQuery'):
            self.assertIn(f'displayAnchor.{field} = false', client)

    def test_entry_to_customer_has_clear_walking_corridor(self):
        def check_part(name, node):
            properties = node.get('$properties', {})
            center, size = properties.get('CFrame'), properties.get('Size')
            if center and size and properties.get('CanCollide', True):
                left, right = center[0] - size[0] / 2, center[0] + size[0] / 2
                bottom, top = center[1] - size[1] / 2, center[1] + size[1] / 2
                back, front = center[2] - size[2] / 2, center[2] + size[2] / 2
                intersects = left < 1.2 and right > -1.2 and bottom < 6 and top > 0.25 and back < 18 and front > -4.4
                self.assertFalse(intersects, f'{name} blocks the entry corridor')
            for child_name, child in node.items():
                if not child_name.startswith('$') and isinstance(child, dict):
                    check_part(name + '/' + child_name, child)

        for name, node in self.world.items():
            if name not in ('Customer', 'MusicBox') and isinstance(node, dict):
                check_part(name, node)
        self.assertGreater(self.world['Sidewalk']['$properties']['CFrame'][2], self.world['FrontHeader']['$properties']['CFrame'][2])
        self.assertLess(self.world['Customer']['Body']['$properties']['CFrame'][2], self.world['FrontHeader']['$properties']['CFrame'][2])

    def test_inspection_targets_customer_and_watch_remains_on_counter(self):
        client = Path('src/client/CurioClient.client.luau').read_text()
        camera = re.search(r'CFrame\.lookAt\(Vector3\.new\(([^)]+)\),\s*Vector3\.new\(([^)]+)\)\)', client)
        self.assertIsNotNone(camera)
        eye, target = ([float(value.strip()) for value in group.split(',')] for group in camera.groups())
        customer_position = self.world['Customer']['Head']['$properties']['CFrame'][:3]
        self.assertEqual((target[0], target[2]), (customer_position[0], customer_position[2]))
        self.assertLess(eye[2], customer_position[2])
        match = re.search(r'counterWatch:PivotTo\(CFrame.new\(([^)]+)\)\)', client)
        self.assertIsNotNone(match)
        watch = [float(value.strip()) for value in match.group(1).split(',')]
        music = self.world['MusicBox']['Body']['$properties']['CFrame'][:3]
        counter = self.world['Counter']['$properties']
        self.assertEqual((watch[0], watch[2]), (music[0], music[2]))
        self.assertLess(abs(watch[0] - counter['CFrame'][0]), counter['Size'][0] / 2)
        self.assertLess(abs(watch[2] - counter['CFrame'][2]), counter['Size'][2] / 2)
        # The player can trigger from the spawn side of the counter without crossing it.
        spawn = self.world['SpawnLocation']['$properties']['CFrame'][:3]
        customer = self.world['Customer']['Body']['$properties']['CFrame'][:3]
        prompt = self.world['Customer']['Body']['InspectPrompt']['$properties']
        self.assertLess(math.dist(spawn, customer), prompt['MaxActivationDistance'])
        self.assertFalse(prompt['RequiresLineOfSight'])

    def test_customer_face_faces_the_inspection_camera(self):
        customer = self.world['Customer']
        for name, mesh in (('Head', 'HeadMesh'), ('Hair', 'HairMesh')):
            self.assertEqual(customer[name][mesh]['$className'], 'SpecialMesh')
            self.assertEqual(customer[name][mesh]['$properties']['MeshType'], 'Head')
        head = customer['Head']['$properties']
        front = head['CFrame'][2] - head['Size'][2] / 2
        for name in ('LeftEye', 'RightEye', 'Mouth'):
            part = customer[name]['$properties']
            self.assertTrue(part['Anchored'])
            self.assertFalse(part['CanCollide'])
            self.assertLess(part['CFrame'][2], front)
            self.assertLess(abs(part['CFrame'][0] - head['CFrame'][0]), head['Size'][0] / 2)
            self.assertLess(abs(part['CFrame'][1] - head['CFrame'][1]), head['Size'][1] / 2)
        self.assertLess(customer['LeftEye']['$properties']['CFrame'][0], 0)
        self.assertGreater(customer['RightEye']['$properties']['CFrame'][0], 0)

    def test_counter_decoration_does_not_interfere_with_play(self):
        counter = self.world['Counter']['$properties']
        self.assertEqual(counter['Material'], 'Wood')
        self.assertEqual(counter['TopSurface'], 'Smooth')
        trim = self.world['CounterTrim']
        inlay = trim['FrontInlay']['$properties']
        self.assertTrue(inlay['Anchored'])
        self.assertFalse(inlay['CanCollide'] or inlay['CanTouch'] or inlay['CanQuery'])
        self.assertLessEqual(abs(inlay['CFrame'][0]) + inlay['Size'][0] / 2, counter['Size'][0] / 2)
        for name in ('FrontEdge', 'BackEdge', 'LeftEdge', 'RightEdge'):
            part = trim[name]['$properties']
            self.assertTrue(part['Anchored'])
            self.assertFalse(part['CanCollide'] or part['CanTouch'] or part['CanQuery'])
            self.assertGreaterEqual(part['CFrame'][1] - part['Size'][1] / 2, 3)
            self.assertLessEqual(abs(part['CFrame'][0]) + part['Size'][0] / 2, 6)
            self.assertLessEqual(abs(part['CFrame'][2] + 9) + part['Size'][2] / 2, 2.5)


if __name__ == '__main__':
    unittest.main()
