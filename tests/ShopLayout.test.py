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
        self.assertIn('displayModel:PivotTo(CFrame.new(-9, 4.3, 13))', client)
        self.assertIn('count and count > 0 and displayFolder or nil', client)

    def test_inspection_targets_customer_and_watch_remains_on_counter(self):
        client = Path('src/client/CurioClient.client.luau').read_text()
        self.assertIn('CFrame.lookAt(Vector3.new(0, 7, -14), Vector3.new(0, 4, -5))', client)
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


if __name__ == '__main__':
    unittest.main()
