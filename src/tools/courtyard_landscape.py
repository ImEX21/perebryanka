"""Fill unmarked courtyards while preserving mapped surfaces and access."""
import collections
import math
import random

CELL_SIZE = 32.0


class SpatialIndex:
    def __init__(self):
        self.cells = collections.defaultdict(list)

    def add(self, bounds, item, padding=0):
        x0, z0, x1, z1 = bounds
        for x in range(math.floor((x0-padding)/CELL_SIZE), math.floor((x1+padding)/CELL_SIZE)+1):
            for z in range(math.floor((z0-padding)/CELL_SIZE), math.floor((z1+padding)/CELL_SIZE)+1):
                self.cells[x, z].append(item)

    def near(self, point):
        return self.cells.get(tuple(math.floor(v/CELL_SIZE) for v in point), ())


def bounds(points):
    return min(x for x,z in points), min(z for x,z in points), max(x for x,z in points), max(z for x,z in points)


def segments(points):
    return zip(points, points[1:])


def distance_to_segment(point, a, b):
    dx, dz = b[0]-a[0], b[1]-a[1]
    length_squared = dx*dx + dz*dz
    if not length_squared:
        return math.dist(point, a)
    ratio = max(0, min(1, ((point[0]-a[0])*dx + (point[1]-a[1])*dz)/length_squared))
    return math.dist(point, (a[0]+dx*ratio, a[1]+dz*ratio))


def courtyard_landscape(data, reserved, inside):
    blocked = SpatialIndex()
    buildings = SpatialIndex()
    paths = SpatialIndex()
    vegetation = SpatialIndex()
    rng = random.Random(973)
    shrubs = []

    def block_polygon(ring, padding):
        if len(ring) >= 3:
            blocked.add(bounds(ring), (ring, padding), padding)

    def block_line(line, radius):
        for a,b in segments(line):
            paths.add(bounds((a,b)), (a,b,radius), radius+6.0)

    for entry in data['buildings']:
        ring = entry[2]
        block_polygon(ring, 5.6)
        if entry[0] >= 7.5 or entry[3] in ('school', 'kindergarten'):
            buildings.add(bounds(ring), ring, 68.0)
        for point,_ in entry[5]:
            vegetation.add(bounds((point,)), (point, 6.4), 6.4)
    for ring in data['water'] + reserved + [data['market_area']]:
        block_polygon(ring, 3.2)
    for width,road_type,line,*_ in data['roads']:
        paved = width*0.78/1.36 + (1.85 if road_type == 2 else 0)
        block_line(line, paved)
    for line in data['tram']:
        block_line(line, 2.0)
    for _,_,line in data['fences']:
        block_line(line, 0.55)
    for x,z,_ in data['trees']:
        vegetation.add((x,z,x,z), ((x,z), 6.4), 6.4)
    for _,x,z in data['props']:
        vegetation.add((x,z,x,z), ((x,z), 2.4), 2.4)
    vegetation.add((164,-163,164,-163), ((164,-163), 18.0), 18.0)

    def can_plant(point, shrub=False):
        x,z = point
        if abs(x)>1590 or abs(z)>1420:
            return False
        for center, radius in vegetation.near(point):
            if math.dist(point,center) < radius:
                return False
        for ring,radius in blocked.near(point):
            if inside(point,ring) or any(distance_to_segment(point,a,b) < radius for a,b in segments(ring+ring[:1])):
                return False
        for a,b,radius in paths.near(point):
            if distance_to_segment(point,a,b) < radius + (1.65 if shrub else 3.3):
                return False
        return any(any(distance_to_segment(point,a,b) < 68 for a,b in segments(ring+ring[:1]))
                   for ring in buildings.near(point))

    def plant(point, shrub=False):
        if not can_plant(point, shrub):
            return False
        x,z = (round(coordinate,2) for coordinate in point)
        spacing = 2.8 if shrub else 6.4
        size = rng.uniform(0.66, 1.28) if shrub else rng.uniform(0.73, 1.43)
        vegetation.add((x,z,x,z), ((x,z), spacing), spacing)
        (shrubs if shrub else data['courtyard_trees']).append([x,z,round(size,2)])
        return True

    data['courtyard_trees'] = []
    for x in range(-1580,1581,19):
        for z in range(-1410,1411,19):
            point = (x+rng.uniform(-8,8), z+rng.uniform(-8,8))
            if rng.random() > 0.76 or not plant(point):
                continue
            angle = rng.uniform(0,math.tau)
            distance = rng.uniform(7.5,12.0)
            plant((point[0]+math.cos(angle)*distance, point[1]+math.sin(angle)*distance))
            if rng.random() < 0.48:
                for offset in (-1.8, 1.8):
                    plant((point[0]+math.cos(angle+offset)*8.8, point[1]+math.sin(angle+offset)*8.8), True)
    data['shrubs'] = shrubs
