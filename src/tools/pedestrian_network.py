"""Generate walkable links and signal-controlled crossings from the map."""
import collections
import math

from courtyard_landscape import SpatialIndex, bounds, distance_to_segment, segments


def build_pedestrian_network(data, inside):
    network = {'nodes': [], 'edges': [], 'doors': [], 'crossings': []}
    buildings, roads, walk_nodes = SpatialIndex(), SpatialIndex(), SpatialIndex()
    index = {}
    graph = collections.defaultdict(set)

    def cross(a, b, c):
        return (b[0]-a[0]) * (c[1]-a[1]) - (b[1]-a[1]) * (c[0]-a[0])

    def touches(a, b, c, d):
        if any(max(min(a[i],b[i]), min(c[i],d[i])) >
               min(max(a[i],b[i]), max(c[i],d[i])) + 1e-5 for i in (0,1)):
            return False
        return (cross(a,b,c) * cross(a,b,d) <= 1e-7 and
                cross(c,d,a) * cross(c,d,b) <= 1e-7)

    def interpolated(a,b,t):
        return tuple(x + (y-x)*t for x,y in zip(a,b))

    def checked_footway(a,b):
        midpoint = interpolated(a,b,0.5)
        if any(touches(a,b,c,d) for c,d in roads.near(midpoint)):
            return False
        for p in (a,midpoint,b):
            if any(inside(p,ring) for ring in buildings.near(p)):
                return False
        return True

    def node(point):
        key = tuple(round(value*2) for value in point)
        if key not in index:
            index[key] = len(network['nodes'])
            network['nodes'].append([round(v,2) for v in point])
        return index[key]

    def join(a,b,axis=-1):
        if a == b or b in graph[a]:
            return
        graph[a].add(b)
        graph[b].add(a)
        network['edges'].append([a,b,axis])

    for entry in data['buildings']:
        buildings.add(bounds(entry[2]), entry[2], 2)
    for width, road_type, line, *_ in data['roads']:
        if road_type == 2 or (road_type == 1 and width >= 5.4):
            for a,b in segments(line):
                roads.add(bounds((a,b)), (a,b), 16)
    for line in data['tram']:
        for a,b in segments(line):
            roads.add(bounds((a,b)), (a,b), 16)

    for _,kind,line,*_ in data['roads']:
        if kind != 0:
            continue
        for a,b in segments(line):
            count = max(1, math.ceil(math.dist(a,b)/7))
            for part in range(count):
                p,q = interpolated(a,b,part/count), interpolated(a,b,(part+1)/count)
                if checked_footway(p,q):
                    join(node(p),node(q))
    for i,p in enumerate(network['nodes']):
        if graph[i]:
            walk_nodes.add(bounds((p,)), i, 16)

    def nearby_anchor(at, max_distance, side=None, origin=None):
        candidates = []
        for i in walk_nodes.near(at):
            p = network['nodes'][i]
            if side and sum((v-w)*z for v,w,z in zip(p,origin,side)) < 0.75:
                continue
            distance = math.dist(p,at)
            if distance <= max_distance and checked_footway(at,p):
                candidates.append((distance,i))
        return min(candidates, default=(None,None))[1]

    for width,center,heading,*_ in data['crossings']:
        if not any(math.dist(center,signal[1]) < 7.5 for signal in data['signals']):
            continue
        normal = (math.cos(heading),-math.sin(heading))
        half = width*.78/.68*.5+1.0
        ends = [tuple(v+sign*half*w for v,w in zip(center,normal)) for sign in (-1,1)]
        anchors = [nearby_anchor(p,14,tuple(sign*w for w in normal),center)
                   for sign,p in zip((-1,1),ends)]
        if None in anchors or anchors[0] == anchors[1]:
            continue
        a,b = map(node,ends)
        road_axis = int(abs(math.sin(heading)) >= abs(math.cos(heading)))
        join(anchors[0],a)
        join(b,anchors[1])
        join(a,b,road_axis)
        network['crossings'].append([a,b,road_axis])

    doorway_cells = set()
    candidates = sorted((math.dist(point,(-20,42)), point, entry[2])
                        for entry in data['buildings'] if entry[3] == 'apartments' or entry[0] >= 18
                        for point,_ in entry[5])
    for _,point,ring in candidates:
        key = tuple(math.floor(v/96) for v in point)
        if key in doorway_cells or len(network['doors']) >= 34:
            continue
        a,b = min(zip(ring,ring[1:]+ring[:1]), key=lambda pair: distance_to_segment(point,*pair))
        length = math.dist(a,b)
        if length < 0.3:
            continue
        signed = sum(p[0]*q[1]-q[0]*p[1] for p,q in zip(ring,ring[1:]+ring[:1]))
        dx,dz = (b[0]-a[0])/length, (b[1]-a[1])/length
        normal = (dz,-dx) if signed > 0 else (-dz,dx)
        lateral = (normal[1],-normal[0])
        def position(x,z):
            return tuple(p+n*z/.68+t*x/.68 for p,n,t in zip(point,normal,lateral))
        approach = position(-.49,3.05)
        anchor = nearby_anchor(approach, 10)
        if anchor is None:
            continue
        checks = [position(x,z) for x in (-1.18,0,1.18) for z in (0.35,1.5,2.48)]
        if any(not checked_footway(test,approach) for test in checks):
            continue
        doorway_cells.add(key)
        portal_node = node(approach)
        join(anchor,portal_node)
        network['doors'].append([point, round(math.atan2(*normal),4),portal_node])
    return network
