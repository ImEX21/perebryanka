import collections, json, math, pathlib, random, re, statistics, sys, xml.etree.ElementTree as ET

from courtyard_landscape import courtyard_landscape
from pedestrian_network import build_pedestrian_network

nodes, ways, relations = {}, {}, {}
reserved_green = []
objects = {}
signal_nodes = set()
entrances = {}
gates = set()
shops = {}
sign_nodes = {}
storefronts = []
road_segments = collections.defaultdict(list)
facades = collections.defaultdict(list)
crossings = {}
signals = {}
for tile in map(pathlib.Path, sys.argv[1:]):
    for element in ET.parse(tile).getroot():
        if element.tag == 'node':
            east = (float(element.get('lon')) - 27.6025) * 65700
            south = (53.8615 - float(element.get('lat'))) * 111300
            tags = {tag.get('k'): tag.get('v') for tag in element.findall('tag')}
            kind = next((value for key, value in (
                ('highway', 'street_lamp'), ('highway', 'bus_stop'),
                ('highway', 'crossing'), ('amenity', 'bench'),
                ('amenity', 'waste_basket'), ('natural', 'tree'),
            ) if tags.get(key) == value), None)
            if tags.get('highway') == 'traffic_signals' or tags.get('crossing') == 'traffic_signals' or tags.get('crossing:signals') == 'yes':
                signal_nodes.add(element.get('id'))
            identifier = element.get('id')
            if tags.get('barrier') in ('gate','wicket_gate','entrance','lift_gate','swing_gate'):
                gates.add(identifier)
            if tags.get('entrance') in ('staircase', 'main', 'yes', 'shop'):
                entrances[identifier] = tags.get('ref','')
            if tags.get('shop') or tags.get('amenity') in ('pharmacy','cafe','fast_food'):
                shops[identifier] = (tags.get('shop') or tags.get('amenity'), tags.get('name:ru') or tags.get('name') or '')
            if tags.get('highway') in ('stop','give_way') or tags.get('traffic_sign'):
                sign_nodes[identifier] = tags.get('highway') if tags.get('highway') in ('stop','give_way') else tags.get('traffic_sign')
            if kind:
                objects[element.get('id')] = kind
            nodes[element.get('id')] = [round(east, 2), round(south, 2)]
        elif element.tag in ('way', 'relation'):
            tags = {tag.get('k'): tag.get('v') for tag in element.findall('tag')}
            if element.tag == 'way':
                ways[element.get('id')] = ([child.get('ref') for child in element.findall('nd')], tags)
            else:
                members = [(child.get('ref'), child.get('role')) for child in element.findall('member') if child.get('type') == 'way']
                relations[element.get('id')] = (members, tags)

def points(ids, closed=False):
    if closed and (len(ids) < 4 or ids[0] != ids[-1]):
        return []
    if any(node not in nodes for node in ids):
        return []
    result = []
    for node in ids[:-1] if closed else ids:
        if not result or result[-1] != nodes[node]:
            result.append(nodes[node])
    if closed and len(result) > 1 and result[0] == result[-1]:
        result.pop()
    return result

def number(value):
    found = re.fullmatch(r'(\d+(?:[.,]\d+)?)(?:\s*m)?',value or '')
    return float(found[1].replace(',','.')) if found else 0

names = {'Рокоссовского':'Ракоссовского','Плеханова':'Плеханово','Малинина':'Малинино',
         'Якубова':'Якубово','Горовца':'Горовцо','Серебрянская':'Перебрянская',
         'Ванеева':'Ванеево','Денисовская':'Данисовская'}
width = {'motorway':13,'trunk':12,'primary':11,'secondary':9,'tertiary':7.2,'residential':5.8,
         'unclassified':5.5,'living_street':4.3,'service':3.4,'pedestrian':3,'footway':1.8,
         'path':1.5,'cycleway':2.2,'steps':1.8,'track':2.4}
map_data = {key: [] for key in ['buildings','roads','water','river','parks','signs','trees','props','tram','crossings','signals','market_stalls','market_area','store','fences','road_signs','storefronts']}
signs = collections.defaultdict(list)
all_names = collections.Counter()

def rename(name):
    for old, new in names.items():
        if old in name:
            return name.replace(old,new,1)
    tokens = name.split()
    candidates = [i for i, word in enumerate(tokens) if word[:1].isupper() and len(word) > 3]
    index = candidates[-1] if candidates else len(tokens) - 1
    word = tokens[index]
    for i, letter in enumerate(word):
        replacement = {'а':'о','е':'и','о':'а','и':'е','у':'ю','ы':'и','я':'а','ё':'е','э':'е','ю':'у'}.get(letter)
        if replacement:
            tokens[index] = word[:i] + replacement + word[i+1:]
            return ' '.join(tokens)
    tokens[index] = ('М' if word[0] != 'М' else 'Н') + word[1:]
    return ' '.join(tokens)

water_members = set()
for members, tags in relations.values():
    if tags.get('natural') != 'water' and tags.get('waterway') != 'riverbank':
        continue
    remaining = [ways[ref][0][:] for ref,role in members if role in ('outer','') and ref in ways and len(ways[ref][0]) >= 2]
    while remaining:
        ring = remaining.pop()
        while ring[0] != ring[-1]:
            for i, fragment in enumerate(remaining):
                if ring[-1] in (fragment[0],fragment[-1]):
                    ring += (fragment if ring[-1] == fragment[0] else fragment[::-1])[1:]
                    remaining.pop(i)
                    break
            else:
                break
        shape = points(ring,True)
        if len(shape) >= 3:
            map_data['water'].append(shape)
    water_members.update(ref for ref,role in members if role == 'inner')

def segment_cells(a,b):
    for x in range(math.floor(min(a[0],b[0])/32), math.floor(max(a[0],b[0])/32)+1):
        for z in range(math.floor(min(a[1],b[1])/32), math.floor(max(a[1],b[1])/32)+1):
            yield x,z

def closest(p, buckets):
    x,z = math.floor(p[0]/32),math.floor(p[1]/32)
    best = None
    distance = float('inf')
    for i in range(x-1,x+2):
        for j in range(z-1,z+2):
            for a,b,meta in buckets[i,j]:
                dx,dz = b[0]-a[0],b[1]-a[1]
                length = math.hypot(dx,dz)
                t = max(0,min(1, ((p[0]-a[0])*dx + (p[1]-a[1])*dz) / (length*length)))
                center = [a[0]+t*dx,a[1]+t*dz]
                gap = math.dist(p,center)
                if gap < distance:
                    distance = gap
                    best = center,dx/length,dz/length,meta,length
    return best,distance

for ref, (ids,tags) in ways.items():
    building = tags.get('building')
    polygon = points(ids,True)
    if ref == '43644813':
        map_data['market_area'] = polygon
    if ref == '33328238':
        map_data['store'] = polygon
    if building == 'roof' and ref in {str(i) for i in range(1001835906, 1001835916)}:
        map_data['market_stalls'].append(polygon)
        continue
    if len(polygon) >= 3 and (tags.get('leisure') in ('pitch','playground','track','sports_centre')
                             or tags.get('landuse') in ('cemetery','allotments')):
        reserved_green.append(polygon)
    if building and building not in ('no','ruins') and len(polygon) >= 3:
        levels = number(tags.get('building:levels'))
        if not levels:
            levels = 6 if building == 'apartments' else 2 if building in ('school','public','office') else 1
        height = min(100, number(tags.get('height')) or levels * 3.0 + 0.35)
        map_data['buildings'].append([round(height,2), int(ref)%5, polygon, building, int(ref)%997,
                                      [[nodes[n], entrances[n]] for n in dict.fromkeys(ids) if n in entrances],
                                      tags.get('addr:housenumber','')])
        if ref != '33328238':
            area = sum(a[0]*b[1]-b[0]*a[1] for a,b in zip(polygon,polygon[1:]+polygon[:1]))
            for a,b in zip(polygon,polygon[1:]+polygon[:1]):
                if math.dist(a,b) >= 3:
                    for cell in segment_cells(a,b):
                        facades[cell].append((a,b,1 if area > 0 else -1))
    road = tags.get('highway','')
    line = points(ids)
    barrier = tags.get('barrier')
    if barrier in ('fence','wall','hedge','retaining_wall') and len(line) >= 2:
        default = {'fence':1.25,'wall':1.35,'hedge':0.82,'retaining_wall':0.52}[barrier]
        height = min(2.8,number(tags.get('height')) or default)
        if not any(n in gates for n in ids):
            map_data['fences'].append([barrier,height,line])
        else:
            for n,m in zip(ids,ids[1:]):
                a,b = nodes[n],nodes[m]
                length = math.dist(a,b)
                if length < 0.05:
                    continue
                cut_a = min(0.40, 1.1 / length) if n in gates else 0
                cut_b = min(0.40, 1.1 / length) if m in gates else 0
                left = [x + (y-x)*cut_a for x,y in zip(a,b)]
                right = [y + (x-y)*cut_b for x,y in zip(a,b)]
                map_data['fences'].append([barrier,height,[left,right]])
    if tags.get('railway') == 'tram' and len(line) >= 2:
        map_data['tram'].append(line)
    if len(line) >= 2 and road in width and tags.get('tunnel') not in ('yes','building_passage'):
        major = road in ('motorway','trunk','primary','secondary','tertiary')
        foot = road in ('footway','path','steps','cycleway','track','pedestrian')
        meters = max(width[road],number(tags.get('lanes'))*3.1)
        road_class = 2 if major else (0 if foot else 1)
        lane_count = int(number(tags.get('lanes'))) or (2 if major else 0)
        oneway = tags.get('oneway') in ('yes', '1', '-1') or tags.get('junction') == 'roundabout'
        if tags.get('oneway') == '-1':
            line = line[::-1]
        map_data['roads'].append([meters, road_class, line, lane_count, oneway])
        if not foot:
            for a,b in zip(line,line[1:]):
                for cell in segment_cells(a,b):
                    road_segments[cell].append((a,b,meters))
            for index, node in enumerate(ids):
                if objects.get(node) != 'crossing' and node not in signal_nodes:
                    continue
                prev = nodes[ids[max(0, index - 1)]]
                after = nodes[ids[min(len(ids) - 1, index + 1)]]
                if prev != after:
                    angle = math.atan2(after[0] - prev[0], after[1] - prev[1])
                    entry = [meters, nodes[node], round(angle, 3), road_class]
                    if objects.get(node) == 'crossing' and meters > crossings.get(node, [0])[0]:
                        crossings[node] = entry
                    if node in signal_nodes and meters > signals.get(node, [0])[0]:
                        signals[node] = entry
        name = tags.get('name:ru') or tags.get('name')
        if name and not foot:
            all_names[name] += 1
            for a,b in zip(line,line[1:]):
                length = math.dist(a,b)
                if length > 16:
                    center = [(a[0]+b[0])/2,(a[1]+b[1])/2]
                    if abs(center[0]) < 1550 and abs(center[1]) < 1400:
                        signs[name].append((length,center,a,b,meters))
    if tags.get('waterway') == 'river' and len(line) >= 2:
        map_data['river'].append(line)
    if len(polygon) >= 3:
        if ref not in water_members and (tags.get('natural') == 'water' or tags.get('waterway') == 'riverbank'):
            map_data['water'].append(polygon)
        elif tags.get('leisure') == 'park' or tags.get('natural') == 'wood' or tags.get('landuse') in ('forest','grass','meadow'):
            map_data['parks'].append(polygon)

def inside(p, ring):
    x,y = p
    result=False
    for (ax,ay),(bx,by) in zip(ring,ring[1:]+ring[:1]):
        if (ay > y) != (by > y) and x < (bx-ax)*(y-ay)/(by-ay)+ax:
            result = not result
    return result

rng = random.Random(470)
for ring in map_data['parks']:
    left, right = min(p[0] for p in ring), max(p[0] for p in ring)
    top, bottom = min(p[1] for p in ring), max(p[1] for p in ring)
    for _ in range(min(120,int((right-left)*(bottom-top)/420))):
        p = [round(rng.uniform(left,right),1), round(rng.uniform(top,bottom),1)]
        if abs(p[0]) < 1700 and abs(p[1]) < 1550 and inside(p,ring):
            map_data['trees'].append([*p,round(rng.uniform(0.7,1.4),2)])

for node, kind in objects.items():
    x, z = nodes[node]
    if kind == 'tree':
        map_data['trees'].append([x, z, round(rng.uniform(0.75, 1.55), 2)])
    elif kind != 'crossing':
        map_data['props'].append([kind, x, z])
map_data['crossings'] = list(crossings.values())
map_data['signals'] = list(signals.values())

labels = {'convenience':'ПРОДУКТЫ','supermarket':'УНИВЕРСАМ','pharmacy':'АПТЕКА','cafe':'КАФЕ',
          'fast_food':'БИСТРО','hairdresser':'ПАРИКМАХЕРСКАЯ','pet':'ЗООТОВАРЫ','florist':'ЦВЕТЫ',
          'optician':'ОПТИКА','bakery':'ПЕКАРНЯ','outpost':'ПУНКТ ВЫДАЧИ','tailor':'АТЕЛЬЕ',
          'shoe_repair':'РЕМОНТ ОБУВИ','butcher':'МЯСНАЯ ЛАВКА','clothes':'ОДЕЖДА','kiosk':'КИОСК'}
occupied = collections.defaultdict(list)
for node, (kind, _) in shops.items():
    if kind not in labels:
        continue
    p = nodes[node]
    if math.dist(p, (150,-18)) < 85:
        continue
    result, gap = closest(p,facades)
    if result is None or gap > 12:
        continue
    center, dx, dz, side, length = result
    cell = (math.floor(center[0]/10), math.floor(center[1]/10))
    nearby = [q for x in range(cell[0]-1,cell[0]+2) for z in range(cell[1]-1,cell[1]+2) for q in occupied[x,z]]
    if any(math.dist(center,q)<5.2 for q in nearby):
        continue
    occupied[cell].append(center)
    angle = math.atan2(dz*side, -dx*side)
    map_data['storefronts'].append([labels[kind],center,round(angle,4),min(4.1,length*.55)])

for node, kind in sign_nodes.items():
    result,gap = closest(nodes[node],road_segments)
    if result is None or gap > 12:
        continue
    center, dx, dz, meters, _ = result
    map_data['road_signs'].append([kind,center,round(math.atan2(dx,dz),4),meters])

used = []
for name in sorted(signs, key=lambda key: max(item[0] for item in signs[key]), reverse=True):
    for length, center, a, b, meters in sorted(signs[name],reverse=True):
        if any(math.dist(center,other)<72 for other in used):
            continue
        pos = [center[0] - (b[1]-a[1])/length*(meters/2+1.5),
               center[1] + (b[0]-a[0])/length*(meters/2+1.5)]
        used.append(center)
        map_data['signs'].append([rename(name),pos,round(math.atan2(b[0]-a[0], b[1]-a[1]),3)])
        break

courtyard_landscape(map_data, reserved_green, inside)
map_data['pedestrians'] = build_pedestrian_network(map_data, inside)
print('pedestrians', {key: len(value) for key, value in map_data['pedestrians'].items()})

print(all_names.most_common(35))
print({key:len(value) for key,value in map_data.items()})
print('levels',statistics.median(item[0] for item in map_data['buildings']))
(pathlib.Path(__file__).resolve().parents[1] / 'map_data.json').write_text(json.dumps(map_data,ensure_ascii=False,separators=(',',':')),encoding='utf-8')

