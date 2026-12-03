"""Build the game's original rounded diorama meshes with Blender 4.3."""
from math import cos, exp, pi, sin, sqrt
from pathlib import Path
from random import Random
import sys
import bpy

PROJECT = Path(__file__).resolve().parents[1]
ASSETS = PROJECT / "assets"
SOURCE = PROJECT / "art_source"
rng = Random(27)
ROOM_X = (-7.40, -.25, 6.90, 14.05)
FRONT_DESK_X = -13.72
SERVICE_X = 19.95
M = {}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    M.clear()


def linear(channel):
    return ((channel + .055) / 1.055) ** 2.4 if channel > .04045 else channel / 12.92


def mat(name, hex_color, roughness=.72, metallic=0.0):
    if name not in M:
        color = tuple(linear(int(hex_color[i:i+2], 16) / 255) for i in (0, 2, 4)) + (1,)
        material = bpy.data.materials.new(name)
        material.diffuse_color = color
        material.use_nodes = True
        shader = material.node_tree.nodes.get("Principled BSDF")
        shader.inputs["Base Color"].default_value = color
        shader.inputs["Roughness"].default_value = roughness
        shader.inputs["Metallic"].default_value = metallic
        M[name] = material
    return M[name]


def palette():
    colors = {name: mat(name, value) for name, value in {
        "oak": "a87851", "dark": "604638", "light": "d5ad76", "copper": "a6684d",
        "spruce": "284941", "sage": "718771", "red": "ac584e", "rose": "c28277",
        "cream": "fff0ce", "linen": "eedbbb", "paper": "f6e5c3", "green": "a9b58b",
        "blue": "6e8d9a", "deep": "385362", "gold": "edbe66", "cocoa": "583b33",
        "metal": "8fa699", "ink": "302a31", "snow": "e5edf1", "window": "7ea1b1",
    }.items()}
    colors.update(
        brass=mat("Brushed brass", "be9862", .33, .76),
        steel=mat("Satin stainless steel", "b0b2a9", .31, .73),
        enamel=mat("Fir green enamel", "344e44", .34),
        ceramic=mat("Warm ceramic glaze", "a65042", .25),
        rubber=mat("Soft black rubber", "292829", .87),
        leather=mat("Cognac leather", "925536", .49),
    )
    return colors


def parent_obj(obj, parent):
    if parent is not None:
        obj.parent = parent
    return obj


def empty(name, loc=(0, 0, 0), parent=None):
    obj = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    return parent_obj(obj, parent)


def block(name, loc, dims, material, radius=.06, parent=None, angle=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = dims
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.z = angle
    obj.data.materials.append(material)
    if radius > 0:
        bevel = obj.modifiers.new("Rounded corners", "BEVEL")
        bevel.width = radius
        bevel.segments = 3
        bpy.ops.object.modifier_apply(modifier=bevel.name)
        for face in obj.data.polygons:
            face.use_smooth = face.area < min(dims) * max(dims) * .2
        normals = obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
        normals.keep_sharp = True
        bpy.ops.object.modifier_apply(modifier=normals.name)
    return parent_obj(obj, parent)


def blob(name, loc, radii, material, parent=None, angle=0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=14, radius=1, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.scale = radii
    obj.rotation_euler.y = angle
    obj.data.materials.append(material)
    for face in obj.data.polygons:
        face.use_smooth = True
    return parent_obj(obj, parent)


def taper(name, loc, base, end, length, material, parent=None, segments=20):
    bpy.ops.mesh.primitive_cone_add(vertices=segments, radius1=base, radius2=end, depth=length, location=loc)
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(material)
    for face in obj.data.polygons:
        face.use_smooth = len(face.vertices) == 4
    return parent_obj(obj, parent)


def strand(name, points, radius, material, parent=None):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = 2
    spline = curve.splines.new("POLY")
    spline.points.add(len(points)-1)
    for point, location in zip(spline.points, points):
        point.co = (*location, 1)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    parent_obj(obj, parent)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.convert(target="MESH")
    return obj


def ring(name, center, rx, ry, radius, material, parent=None, vertical=False):
    x, y, z = center
    points = [(x+rx*cos(i*pi/16), y if vertical else y+ry*sin(i*pi/16),
               z+ry*sin(i*pi/16) if vertical else z) for i in range(33)]
    return strand(name, points, radius, material, parent)


def crate(parent, p, scale=1):
    def bar(name, loc, dims, color, bevel=.025):
        block(name, tuple(x*scale for x in loc), tuple(x*scale for x in dims),
              p[color], bevel*scale, parent)
    for i in range(4):
        bar("Bottom slat", (-.45+i*.3, 0, .055), (.27, .8, .10), "oak")
    for sign in (-1, 1):
        for z in (.16, .30, .44):
            bar("Long slat", (0, sign*.42, z), (1.23, .084, .115), "light")
            bar("End slat", (sign*.60, 0, z), (.089, .84, .115), "oak")
            for n in range(3):
                grain_z = z + (-.029 + .025*n)
                strand("Sawn grain", [(.01*scale + j*.11*scale, sign*.462*scale,
                                       (grain_z+.003*sin(j*.92+n))*scale)
                                      for j in range(-4,5)], .0016*scale, p["oak"], parent)
        bar("Inset brass label", (0, sign*.465, .30), (.25,.013,.071), "brass", .012)
        bar("Paper inventory tag", (0, sign*.473, .30), (.173,.012,.040), "linen", .007)
        for offset in (-1, 1):
            bar("Corner upright", (sign*.56, offset*.38, .265), (.12, .12, .51), "dark")
            for z in (.18, .43):
                blob("Wood pin", (sign*.53*scale, offset*.468*scale, z*scale),
                     (.018*scale, .011*scale, .018*scale), p["dark"], parent)


def chair(pos, p, accent, angle=0):
    c = empty("Chair", pos)
    c.rotation_euler.z = angle
    block("Seat", (0, 0, .47), (.61, .59, .12), accent, .055, c)
    block("Backrest", (0, .26, .81), (.61, .09, .46), accent, .065, c)
    for i in (-1, 1):
        for j in (-1, 1):
            block("Chair leg", (i*.227, j*.216, .24), (.075,.075,.47), p["dark"], .025, c)


def table(pos, p, width=2.24, depth=1.22, worktop=None):
    t = empty("StudyTable", pos)
    block("Wood worktop", (0,0,.91), (width,depth,.14), worktop or p["oak"], .10, t)
    block("Apron", (0,0,.78), (width-.23,depth-.18,.12), p["dark"], .035, t)
    for x in (-1,1):
        for y in (-1,1):
            block("Table leg", (x*(width/2-.23),y*(depth/2-.16),.42),
                  (.15,.15,.84),p["dark"],.04,t)
    return t


def book(parent, p, color="red", loc=(0,0,0), w=.63, l=.84):
    x,y,z = loc
    for h in (.035,.165):
        block("Book cover",(x,y,z+h),(w,l,.065),p[color],.028,parent)
    block("Book spine",(x-w*.46,y,z+.10),(.12,l,.15),p[color],.036,parent)
    block("Page block",(x+.035,y,z+.10),(w-.10,l-.075,.105),p["cream"],.018,parent)
    for i in range(4):
        block("Page signature",(x+w/2-.016,y,z+.07+.017*i),(.004,l-.108,.002),
              p["light"],0,parent)
    if l >= .60:
        for sign in (-1,1):
            block("Foil cover rule",(x+.017,y+sign*l*.32,z+.200),(w*.60,.008,.003),
                  p["brass"],0,parent)
        block("Title panel",(x+.017,y+.012,z+.199),(w*.40,l*.19,.006),p["linen"],.010,parent)


def lamp(parent, p, loc):
    x,y,z = loc
    taper("Lamp brass base",(x,y,z+.045),.21,.16,.09,p["gold"],parent)
    taper("Lamp stem",(x,y,z+.285),.035,.031,.47,p["gold"],parent)
    taper("Lampshade",(x,y,z+.52),.28,.145,.24,p["cream"],parent)
    blob("Lamp finial",(x,y,z+.668),(.035,.035,.035),p["gold"],parent)


def star(parent, material, radius=.46):
    pts = [(sin(i*pi/5)*(radius if i%2==0 else radius*.49),
            cos(i*pi/5)*(radius if i%2==0 else radius*.49)) for i in range(10)]
    verts = [(x, y, z) for z in (.018,.115) for x,y in pts]
    faces = [tuple(reversed(range(10))), tuple(range(10,20))] + [
        (i,(i+1)%10,(i+1)%10+10,i+10) for i in range(10)]
    mesh = bpy.data.meshes.new("Star")
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    obj = bpy.data.objects.new("Star",mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(material)
    parent_obj(obj,parent)


def tree(p, loc):
    t = empty("Winter tree",loc)
    taper("Trunk",(0,0,.27),.12,.09,.54,p["dark"],t)
    for z, size in ((.63,.60),(1.02,.49),(1.42,.34)):
        taper("Fir tier",(0,0,z),size,.01,.84,p["spruce"] if z<1 else p["sage"],t,32)
        for i in range(9):
            angle = i*2*pi/9+z
            blob("Bauble",(cos(angle)*size*.78,sin(angle)*size*.78,z-.14),
                 (.063,.063,.066), p["gold" if i%3 else "red"], t)
    top = empty("Tree top",(0,-.04,1.98),t)
    top.rotation_euler.x = pi/2
    star(top,p["gold"],.19)
    block("Tree skirt",(0,0,.05),(1.08,1.08,.08),p["red"],.09,t)


def merge_set_by_material():
    groups = {}
    for obj in list(bpy.context.scene.objects):
        if obj.type == "MESH":
            room = obj.parent if obj.parent and obj.parent.name.startswith(("Walls_", "HallWall_", "Roof_", "Door_")) else None
            transform = obj.matrix_world.copy()
            obj.parent = room
            obj.matrix_world = transform
            groups.setdefault((room, obj.data.materials[0].name), []).append(obj)
    bpy.context.view_layer.update()
    for (_, color), objects in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for obj in objects:
            obj.select_set(True)
        bpy.context.view_layer.objects.active = objects[0]
        bpy.ops.object.join()
        objects[0].name = "Set_" + color
    for obj in list(bpy.context.scene.objects):
        if obj.type == "EMPTY" and not obj.name.startswith(("Walls_", "HallWall_", "Roof_", "Door_")):
            bpy.data.objects.remove(obj, do_unlink=True)


def save_and_export(name, editable=True):
    if editable:
        bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / (name+".blend")), compress=True)
    bpy.ops.export_scene.gltf(filepath=str(ASSETS / (name+".glb")), export_format="GLB",
                              export_yup=True, export_materials="EXPORT")


def envelope(parent, p, color="paper", width=.72, depth=.48):
    block("Envelope paper",(0,0,.041),(width,depth,.082),p[color],.046,parent)
    strand("Fold seam",[(-width*.42,depth*.33,.086),(0,-depth*.13,.086),
                         (width*.42,depth*.33,.086)],.011,p["light"],parent)
    if color != "paper":
        block("Peel-and-seal strip",(0,-.045,.091),(width*.32,.048,.009),p["linen"],.009,parent)


def mitten(parent, p, color, hand=1):
    motifs = {"red": ("00100","01110","00100"), "sage": ("10101","01010","10101"),
              "linen": ("11111","00000","11111"), "deep": ("10001","01010","00100")}
    blob("Knitted palm",(.01,.035,.109),(.194,.253,.105),p[color],parent)
    blob("Knitted thumb",(-.169*hand,.009,.098),(.100,.138,.087),p[color],parent,-.28*hand)
    block("Ribbed cuff",(.015,-.172,.085),(.302,.139,.151),p[color],.048,parent)
    for i in range(6):
        block("Cuff rib",(-.094+i*.043,-.181,.155),(.012,.107,.010),p["cream"],.004,parent)
    for row in range(3):
        y = -.065+row*.088
        for i in range(5):
            x = -.107+i*.050
            z = .103+.104*(1-((x/.208)**2+(y/.27)**2)*.52)
            strand("Purl stitch",[(x-.013,y-.016,z-.005),(x,y+.005,z),(x+.013,y-.016,z-.005)],
                   .005,p["cream"] if motifs[color][row][i] == "1" else p[color],parent)


def colored_mesh(name, vertices, faces, colors, parent, roughness=.53):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    node = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(node)
    parent_obj(node, parent)
    material = mat(name, "ffffff", roughness)
    shader = material.node_tree.nodes.get("Principled BSDF")
    attribute = material.node_tree.nodes.new("ShaderNodeVertexColor")
    attribute.layer_name = "Baked finish"
    material.node_tree.links.new(attribute.outputs["Color"], shader.inputs["Base Color"])
    node.data.materials.append(material)
    surface = mesh.color_attributes.new(name="Baked finish", type="FLOAT_COLOR", domain="POINT")
    for entry, rgb in zip(surface.data, colors):
        entry.color = (*[linear(max(0,min(1,c))) for c in rgb],1)
    for face in mesh.polygons:
        face.use_smooth = len(face.vertices) == 4
    return node


def sweep_food(name, sections, section, parent, roughness=.53):
    points = []
    colors = []
    sides = 32
    for i,(x,y,z,nx,ny,width,height,t) in enumerate(sections):
        for j in range(sides):
            angle=2*pi*j/sides
            scale, color=section(angle,t)
            points.append((x+nx*cos(angle)*width*scale,y+ny*cos(angle)*width*scale,
                           z+sin(angle)*height*scale))
            colors.append(color)
    faces=[tuple(range(sides-1,-1,-1))]
    for i in range(len(sections)-1):
        for j in range(sides):
            a=i*sides+j
            b=i*sides+(j+1)%sides
            faces.append((a,b,b+sides,a+sides))
    faces.append(tuple(range(len(points)-sides,len(points))))
    return colored_mesh(name,points,faces,colors,parent,roughness)


def baked_croissant(obj):
    sections=[]
    for i in range(169):
        t=2*i/168-1
        a=t*1.93
        r=.010+.198*(1-abs(t)**1.62)**.84
        sections.append((.462*sin(a), .140-.365*cos(a)+.024*t**3,
                         .035+r*.82,-sin(a),cos(a),r,r*.85,t))
    def crust(a,t):
        top=max(0,sin(a))
        fold=abs(t+.047*sin(a))*(4.2+1.02*abs(t))
        f=fold%1
        lip=max(0,1-abs(f-.72)*6.5)
        groove=max(0,1-abs(f-.94)*11)
        grain=sin(t*203+a*16)*sin(t*169-a*24)
        peel=max(0,sin(t*417+a*33)**5)
        heat=.34+.42*top+.17*groove-.06*lip+.037*grain+.015*peel
        scale=1+.077*lip-.046*groove+.016*grain+.021*sin(a*3+t*21)
        return scale,(.98-.17*heat,.83-.28*heat,.49-.25*heat)
    sweep_food("Glazed laminated crescent",sections,crust,obj,.44)


def soft_pretzel(obj,p):
    knots=[(-.265,.085,.116),(-.075,-.118,.126),(.185,.202,.136),(.309,.127,.084),
           (.273,-.091,.082),(.10,-.197,.090),(-.10,-.201,.090),(-.273,-.10,.085),
           (-.309,.124,.093),(-.175,.202,.102),(.074,-.118,.205),(.265,.085,.152)]
    path=[]
    for i in range(len(knots)-1):
        a,b,c,d=knots[max(0,i-1)],knots[i],knots[i+1],knots[min(i+2,len(knots)-1)]
        for step in range(9):
            t=step/9
            path.append(tuple(.5*((2*v)+(w-u)*t+(2*u-5*v+4*w-q)*t*t+
                                   (-u+3*v-3*w+q)*t*t*t) for u,v,w,q in zip(a,b,c,d)))
    path.append(knots[-1])
    sections=[]
    for i,(x,y,z) in enumerate(path):
        previous=path[max(0,i-1)]
        future=path[min(i+1,len(path)-1)]
        dx,dy=future[0]-previous[0],future[1]-previous[1]
        length=sqrt(dx*dx+dy*dy)
        t=i/(len(path)-1)
        r=.044+.018*(sin(pi*t)**.65)
        sections.append((x,y,z,-dy/length,dx/length,r,r*.87,t))
    def crust(a,t):
        browning=.28+.60*max(0,sin(a))+.13*sin(58*t+3*a)*sin(34*t-6*a)
        return 1+.035*sin(30*t+a*4),(.92-.25*browning,.68-.30*browning,.39-.22*browning)
    sweep_food("Crossed baked pretzel",sections,crust,obj,.45)
    salt=mat("Coarse salt","fff4d9",.71)
    seasoning=Random(46)
    for i in range(22):
        x,y,z=path[seasoning.randrange(4,len(path)-4)]
        size=seasoning.uniform(.008,.016)
        block("Salt crystal",(x+seasoning.uniform(-.024,.024),y+seasoning.uniform(-.017,.017),z+.052),
              (size,size*.85,size*.65),salt,.002,obj,seasoning.uniform(0,pi))


def printed_letters(parent, message, center, size, material):
    curve=bpy.data.curves.new(message,"FONT")
    curve.body=message
    curve.align_x="CENTER"
    curve.align_y="CENTER"
    curve.size=size
    obj=bpy.data.objects.new(message,curve)
    bpy.context.collection.objects.link(obj)
    obj.location=center
    parent_obj(obj,parent)
    curve.materials.append(material)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active=obj
    bpy.ops.object.convert(target="MESH")


def printed_poly(parent,name,points,z,ink):
    mesh=bpy.data.meshes.new(name)
    mesh.from_pydata([(x,y,z) for x,y in points],[],[tuple(range(len(points)))])
    mesh.update()
    obj=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    parent_obj(obj,parent)
    mesh.materials.append(ink)
    return obj


def torn_paper(obj,p,color):
    paper=Random({"paper":16,"rose":29,"blue":63,"green":81}[color])
    corners=[(-.169,-.129),(.179,-.138),(.174,.133),(-.159,.132)]
    outline=[]
    for n,(x,y) in enumerate(corners):
        ex,ey=corners[(n+1)%4]
        dx,dy=ex-x,ey-y
        size=sqrt(dx**2+dy**2)
        for j in range(11):
            fuzz=paper.uniform(-.008,.008)
            outline.append((x+dx*j/11-dy/size*fuzz,y+dy*j/11+dx/size*fuzz))
    stock=printed_poly(obj,"Deckled paper",outline,.022,p[color])
    solid=stock.modifiers.new("Paper edge","SOLIDIFY")
    solid.thickness=.006
    crease=mat("Paper crease "+color,{"paper":"d9c59c","rose":"a96862",
               "blue":"5f7d85","green":"869671"}[color],.95)
    strand("Broken fold",[(-.13,.019,.025),(-.043,.024,.028),(.014,.015,.027),
                         (.073,.014,.025),(.133,.001,.024)],.003,crease,obj)
    printed_poly(obj,"Turned paper corner",[(.097,-.126),(.171,-.133),(.156,-.070),(.112,-.094)],
                 .027,p["linen"])


def postage_art(obj,p,theme):
    background={"fir":"263f45","moon":"375e78","berry":"793e44"}[theme]
    ink=mat("Stamp ink "+theme,background,.87)
    outline=[]
    corners=[(-.147,-.109),(.147,-.109),(.147,.109),(-.147,.109)]
    for i,(x,y) in enumerate(corners):
        ex,ey=corners[(i+1)%4]
        dx,dy=ex-x,ey-y
        size=sqrt(dx**2+dy**2)
        cuts=13 if i%2==0 else 10
        for j in range(cuts):
            for step in range(5):
                t=(j+step/5)/cuts
                notch=.0054*sin(pi*step/5)**2
                outline.append((x+dx*t-dy/size*notch,y+dy*t+dx/size*notch))
    stock=printed_poly(obj,"Perforated cotton paper",outline,.023,p["cream"])
    solid=stock.modifiers.new("Paper thickness","SOLIDIFY")
    solid.thickness=.006
    block("Intaglio ink panel",(0,0,.024),(.258,.185,.002),ink,.001,obj)
    gold=p["gold"]
    if theme == "fir":
        taper("Far moon",(.067,.043,.028),.021,.021,.002,gold,obj,segments=24)
        for i in range(3):
            height=.063-i*.007
            base=-.045+i*.027
            width=.067-i*.013
            printed_poly(obj,"Fir engraving",[(-.021-width,base),(-.021+width,base),(-.021,base+height)],
                         .031+i*.0006,p["cream"])
    elif theme == "moon":
        taper("Copperplate moon",(.032,.035,.028),.038,.038,.002,gold,obj,segments=32)
        printed_poly(obj,"Snowy ridge",[(-.104,-.049),(.093,-.049),(.053,-.024),
                     (.01,-.031),(-.036,.027),(-.065,-.003)],.031,p["snow"])
    else:
        for side in (-1,1):
            leaf=blob("Holly engraving",(side*.043,.014,.030),(.054,.019,.002),p["sage"],obj)
            leaf.rotation_euler.z=side*.51
        for x,y in ((-.019,-.010),(.010,-.011),(.001,.015)):
            taper("Engraved berry",(x,y,.034),.014,.014,.002,gold,obj,segments=16)
    for i in range(9):
        xx=-.091+i*.019
        yy=.050+.013*sin(i*2.2)
        block("Engraved snow",(xx,yy,.030),(.004,.004,.0018),p["cream"],0,obj,pi/4)
    printed_letters(obj,"WINTER POST",(-.018,-.074,.034),.021,p["cream"])
    printed_letters(obj,"25",(.096,-.055,.034),.024,p["cream"])


def postcard_props(p):
    for theme in ("fir","moon","berry"):
        postage_art(empty("stamp_"+theme),p,theme)
    envelope=empty("envelope_face")
    block("Envelope front",(0,0,.041),(.72,.48,.082),p["paper"],.017,envelope)
    for i in range(2):
        block("Printed return address bar",(-.250,.159-i*.027,.084),(.152-i*.029,.009,.002),
              p["copper"],.003,envelope)
    for x in (.137,.295):
        block("Stamp box vertical",(x,.137,.084),(.005,.122,.002),p["light"],.002,envelope)
    for y in (.076,.198):
        block("Stamp box horizontal",(.216,y,.084),(.162,.005,.002),p["light"],.002,envelope)


def updated_snacks(p):
    baked_croissant(empty("croissant"))
    soft_pretzel(empty("pretzel"),p)
    snack_props(p)
    obj=empty("juice")
    paper=mat("Juice carton card","efd6a0",.72)
    citrus=mat("Citrus orange","da863d",.61)
    block("Folded carton",(0,0,.207),(.33,.257,.414),paper,.016,obj)
    roof=bpy.data.meshes.new("Folded gable")
    roof.from_pydata([(-.16,-.126,.399),(.16,-.126,.399),(.16,.126,.399),(-.16,.126,.399),
                      (-.16,0,.504),(.16,0,.504)],[],[(0,1,5,4),(2,3,4,5),(3,0,4),(1,2,5)])
    part=bpy.data.objects.new("Folded gable",roof)
    bpy.context.collection.objects.link(part)
    part.parent=obj
    roof.materials.append(paper)
    block("Crimped seam",(0,0,.508),(.332,.029,.023),p["gold"],.005,obj)
    block("Carton color block",(0,.130,.194),(.280,.011,.320),citrus,.010,obj)
    orange=taper("Printed orange seal",(.006,.139,.210),.083,.083,.009,p["cream"],obj,segments=36)
    orange.rotation_euler.x=-pi/2
    for n in range(7):
        k=n*2*pi/7
        strand("Citrus print",[(.006,.145,.21),(.006+.064*cos(k),.145,.21+.064*sin(k))],
               .003,citrus,obj)
    cap=taper("Ribbed screw cap",(.077,.069,.472),.050,.048,.044,p["red"],obj,segments=32)
    cap.rotation_euler.x=-.40
    for n in range(14):
        a=n*2*pi/14
        block("Cap grip",(.077+.049*cos(a),.069+.049*sin(a),.473),
              (.006,.005,.022),p["copper"],.002,obj,a)
    obj=empty("tin")
    enamel=mat("Blue enamel tin","526f79",.41,.26)
    block("Stamped tin shell",(0,0,.037),(1.46,.98,.074),enamel,.045,obj)
    block("Satin aluminum interior",(0,0,.078),(1.371,.888,.032),p["steel"],.036,obj)
    for sign in (-1,1):
        block("Tin seam",(0,sign*.455,.121),(1.421,.071,.174),enamel,.038,obj)
        block("Tin seam",(sign*.689,0,.121),(.070,.963,.174),enamel,.038,obj)
        block("Rolled long lip",(0,sign*.457,.208),(1.415,.072,.034),p["steel"],.015,obj)
        block("Rolled side lip",(sign*.689,0,.208),(.072,.919,.034),p["steel"],.015,obj)
    for x in (-.36,.36):
        block("Tiny brass hinge",(x,-.493,.153),(.104,.051,.069),p["brass"],.009,obj)


def snack_props(p):
    obj=empty("apple")
    vertices, colors, faces = [], [], []
    rings, sides = 42, 72
    for i in range(rings):
        polar=.008+(pi-.016)*i/(rings-1)
        pole=cos(polar)
        for j in range(sides):
            turn=2*pi*j/sides
            ribs=cos(5*turn+.4)
            r=.205*sin(polar)**.83*(1+.055*ribs*abs(pole)**1.5+.054*pole)
            crown=.031*exp(-((polar/.28)**2))
            z=.211+.208*pole-crown+.011*ribs*sin(polar)*abs(pole)**2
            vertices.append((r*cos(turn),r*sin(turn),z))
            stripe=sin(turn*16+polar*2+.22*sin(polar*6))*.035
            freckles=max(0,sin(turn*327+polar*163)*sin(polar*255-turn*77))**13
            blush=.12+.38*(.5+.5*cos(turn-.73))+.14*max(0,pole)
            colors.append((.60+.23*blush+stripe+.12*freckles,
                          .17+.18*blush+stripe+.10*freckles,
                          .10+.07*blush+.024*freckles))
    for i in range(rings-1):
        for j in range(sides):
            a=i*sides+j
            b=i*sides+(j+1)%sides
            faces.append((a,a+sides,b+sides,b))
    faces.extend([tuple(range(sides)),tuple(range(len(vertices)-1,len(vertices)-sides-1,-1))])
    colored_mesh("Waxy apple with lenticels",vertices,faces,colors,obj,.39)
    strand("Apple stem",[(0,0,.383),(.013,.006,.431),(.021,.019,.460)],.010,p["dark"],obj)
    leaf=blob("Apple leaf",(.067,.03,.421),(.054,.026,.008),p["sage"],obj,-.27)
    leaf.rotation_euler.z=.4
    strand("Leaf midrib",[(.025,.018,.416),(.072,.032,.434),(.112,.043,.445)],
           .0018,p["green"],obj)
    obj=empty("chocolate")
    block("Wrapped chocolate",(0,0,.063),(.52,.32,.126),p["deep"],.017,obj)
    for x in (-.223,.223):
        block("Folded gold foil",(x,0,.073),(.051,.326,.139),p["brass"],.009,obj)
        for ridge in range(9):
            block("Foil crimp",(x,-.135+.034*ridge,.145),(.043,.006,.009),p["gold"],.002,obj)
    block("Printed paper band",(0,0,.129),(.325,.310,.012),p["cocoa"],.012,obj)
    for y in (-.126,.126):
        block("Foil rule",(0,y,.137),(.289,.006,.005),p["brass"],.002,obj)
    printed_letters(obj,"COCOA",(0,.006,.139),.068,p["linen"])
    printed_letters(obj,"DARK",(0,-.073,.139),.041,p["gold"])


def mitten_props(p):
    for name,color in (("mitten_berry","red"),("mitten_green","sage"),
                       ("mitten_cream","linen"),("mitten_navy","deep")):
        mitten(empty(name),p,color)
        mitten(empty(name+"_mate"),p,color,-1)


def lantern(parent, p):
    taper("Brass foot",(0,0,.095),.30,.265,.19,p["dark"],parent)
    taper("Ribbed lamp diffuser",(0,0,.381),.246,.198,.47,p["cream"],parent,segments=40)
    taper("Moss enamel roof",(0,0,.652),.267,.134,.143,p["enamel"],parent)
    ring("Foot collar",(0,0,.183),.272,.272,.021,p["brass"],parent)
    ring("Shade collar",(0,0,.592),.230,.230,.015,p["brass"],parent)
    for i in range(4):
        angle = i*pi/2
        x,y = .218*cos(angle), .218*sin(angle)
        strand("Lantern stays",[(x,y,.145),(x*.85,y*.85,.626)],.024,p["copper"],parent)
    for i in range(24):
        angle = i*pi/12
        x,y = cos(angle),sin(angle)
        strand("Diffuser rib",[(x*.245,y*.245,.18),(x*.200,y*.200,.59)],.0044,p["linen"],parent)
    ring("Carry handle",(0,0,.771),.119,.083,.021,p["copper"],parent,True)
    blob("Switch",(0,-.281,.116),(.062,.029,.047),p["gold"],parent)


def dispenser(parent, p):
    block("Pressed sanitizer bottle",(0,0,.187),(.289,.232,.371),mat("Pale mint PET","a2c5b5",.32),.068,parent)
    block("Label paper",(0,.117,.189),(.192,.009,.181),p["cream"],.034,parent)
    for x,z,w,h in ((0,.208,.022,.082),(0,.208,.082,.022),(0,.147,.105,.009)):
        block("Label cross and rule",(x,.123,z),(w,.005,h),p["enamel"],.005,parent)
    taper("Threaded collar",(0,0,.365),.079,.069,.062,p["rubber"],parent)
    taper("Dispenser stem",(0,0,.415),.028,.028,.085,p["steel"],parent)
    block("Pump head",(.041,0,.46),(.216,.088,.054),p["cream"],.025,parent)
    taper("Pump nozzle",(.133,0,.423),.017,.023,.038,p["cream"],parent)


def printer(parent, p):
    block("Printer shell",(0,0,.258),(1.30,.89,.51),p["deep"],.07,parent)
    block("Paper cassette",(0,.453,.133),(1.13,.042,.18),p["steel"],.026,parent)
    block("Cassette pull",(0,.476,.162),(.41,.022,.036),p["rubber"],.012,parent)
    block("Output mouth",(-.09,.452,.340),(.87,.045,.135),p["ink"],.023,parent)
    block("Output tray",(-.09,.55,.275),(.82,.26,.034),p["metal"],.026,parent)
    for x in (-.37,.19):
        block("Paper guide",(x,.56,.301),(.027,.21,.039),p["rubber"],.008,parent)
    block("Scanner lid",(-.068,0,.523),(1.11,.83,.063),p["metal"],.035,parent)
    block("Glass display",(.466,.245,.548),(.157,.121,.026),p["ink"],.014,parent)
    block("Display backlight",(.466,.247,.563),(.119,.062,.005),p["window"],.008,parent)
    for i in range(3):
        taper("Printer key",(.415+i*.054,.375,.544),.020,.020,.022,
              p["gold"] if i == 0 else p["rubber"],parent)
    for i in range(5):
        block("Air vent",(.576,-.227+i*.055,.535),(.075,.017,.012),p["ink"],.004,parent)

def paws(parent, p):
    coat = mat("Raccoon paw fur","654a45",.88)
    coat_light = mat("Paw guard hairs","806259",.92)
    pad = mat("Rose-brown paw pads","76524d",.70)
    rng = Random(603)
    vertices = []
    faces = []
    for side in (-1,1):
        center = side*.274
        blob("Soft wrist",(center,.126,.108),(.182,.221,.119),p["dark"],parent)
        blob("Palm fur",(center,-.062,.111),(.206,.218,.129),coat,parent)
        blob("Palm pad",(center,-.087,.227),(.119,.083,.023),pad,parent,.14*side)
        for toe in range(5):
            x = center+(toe-2)*.073
            y = -.233+.019*abs(toe-2)
            z = .136-.011*abs(toe-2)
            blob("Fur on digit",(x,y,z),(.048,.084,.068),coat,parent)
            blob("Toe pad",(x,y-.015,z+.056),(.029,.038,.015),pad,parent)
        for i in range(220):
            x = rng.uniform(-.171,.171)
            y = rng.uniform(.048,.29)
            radius = (x/.187)**2+((y-.128)/.224)**2
            if radius >= .94:
                continue
            z = .104+.120*sqrt(1-radius)
            length = rng.uniform(.013,.031)
            width = rng.uniform(.0025,.0047)
            tip = side*.004+rng.uniform(-.004,.004)
            faces.append((len(vertices),len(vertices)+1,len(vertices)+2))
            vertices.extend([(center+x-width,y,z-.007),(center+x+width,y,z-.006),
                             (center+x+tip,y-length,z+.012)])
    mesh = bpy.data.meshes.new("Tapered paw guard hairs")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    hairs = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(hairs)
    hairs.parent = parent
    mesh.materials.append(coat)
    mesh.materials.append(coat_light)
    for face in mesh.polygons:
        face.material_index = int(face.index % 3 == 0)


def privacy_ceiling(parent, p, x, y):
    frame = mat("Smoked glass trim","696f72",.46,.28)
    for side in (-1,1):
        block("Glass perimeter rail",(x+side*3.47,y,2.30),(.058,5.52,.056),frame,.014,parent)
        block("Glass perimeter rail",(x,y+side*2.74,2.30),(6.94,.058,.056),frame,.014,parent)


def room_details(t, p, x, y, room_index):
    inward = -1 if y > 0 else 1
    color = ("sage","blue","rose","sage","rose","deep","gold","copper")[room_index]
    # A small reading table beside the student's built-in chair sprite.
    side = empty("Reading side table",(x+2.80,y-inward*.01,.02))
    block("Oak side table top",(0,0,.59),(.64,.62,.083),p["oak"],.053,side)
    for sx in (-1,1):
        for sy in (-1,1):
            block("Side table legs",(sx*.219,sy*.216,.288),(.058,.058,.56),p["dark"],.013,side)
    book(side,p,color,(-.06,-.036,.632),w=.28,l=.35)
    taper("Reading glass",(.169,.10,.711),.062,.081,.158,p["cream"],side)
    # A bound desk pad varies with the room's upholstery.
    block("Leather desk blotter",(-.21,.036,.99),(.86,.58,.018),p["dark"],.038,t,-.055)
    block("Blotter insert",(-.21,.036,1.002),(.79,.52,.009),p[color],.029,t,-.055)
    for i in range(4):
        block("Loose notes",(-.28+i*.026,-.095+i*.019,1.022+i*.008),(.32,.24,.008),
              p["paper"],.007,t,.13-i*.041)
    strand("Pencil",[(-.43,.17,1.024),(-.10,.18,1.024)],.016,p["gold"],t)
    # Inset rug stripes and corners read at the hall camera's distance.
    for sign in (-1,1):
        block("Woven runner stripe",(x,y+sign*1.47,.085),(4.87,.043,.007),
              p["cream"],.006)
        for end in (-1,1):
            block("Woven corner diamond",(x+end*2.39,y+sign*1.34,.089),(.12,.12,.009),
                  p["linen"],.014,angle=pi/4)
    if room_index in (0,1,3):
        for i in range(3):
            block("Pinned index card",(.25+i*.077,.311,1.032+i*.007),(.21,.13,.012),
                  p[("cream","blue","gold")[i]],.011,t,.09-i*.13)
    elif room_index in (2,4,6):
        for i in range(2):
            envelope(empty("Spare paper",(-.47+i*.32,-.37,1.025),t),p,
                     ("paper",color)[i],.26,.18)
    else:
        for i in range(2):
            block("Felt folded layer",(-.36,.26,1.03+i*.049),(.49,.24,.057),
                  p[("linen",color)[i]],.028,t)


def library():
    reset()
    p = palette()
    variants = [mat("Maple "+str(i), col) for i,col in enumerate(
        ("b1885f","bc966a","c29c71","c69d6d","bf9464","c4a275"))]
    block("Deep plinth",(3.27,0,-.40),(39.0,15.5,.61),p["dark"],.21)
    block("Painted foundation",(3.27,0,-.23),(39.1,15.55,.20),p["spruce"],.145)
    block("Subfloor",(3.27,0,-.10),(38.78,15.2,.16),p["oak"],.10)
    for row in range(22):
        y=-7.32+row*.697
        lengths = [3.6+(row%3)*.35, 4.3, 4.1, 4.5, 4.4, 4.0, 4.3, 4.2]
        lengths.append(38.62-sum(lengths))
        x=-16.04
        for length in lengths:
            block("Maple plank",(x+length/2,y,-.028),(length-.017,.677,.062),
                  rng.choice(variants),.012)
            x+=length
    for j,x in enumerate(ROOM_X):
        for front in (False,True):
            y=-4.70 if front else 4.70
            room_index = ((3,4,5,7) if front else (0,1,2,6))[j]
            room_id = chr(ord("A") + room_index)
            room_color = [p["sage"],p["blue"],p["rose"],p["sage"],p["rose"],p["deep"],
                          mat("Ochre mail rug","c8ae7b"),mat("Loden coat rug","8c786e")][room_index]
            walls = empty(f"Walls_{room_id}")
            hall_wall = empty(f"HallWall_{room_id}") if front else walls
            roof = empty(f"Roof_{room_id}")
            door = empty(f"Door_{room_id}")
            inside = -1.96 if front else 1.96
            outside = -7.52 if front else 7.52
            privacy_ceiling(roof,p,x,(inside+outside)/2)
            for sign in (-1,1):
                block("Sidewall plaster",(x+sign*3.49,y,1.12),(.11,5.64,2.24),p["linen"],.028,walls)
                block("Oak skirting",(x+sign*3.49,y,.17),(.16,5.56,.24),p["oak"],.028,walls)
                block("Sidewall cornice",(x+sign*3.49,y,2.24),(.17,5.60,.10),p["light"],.025,walls)
                block("Doorway plaster",(x+sign*2.27,inside,1.12),(2.50,.13,2.24),
                      p["linen"],.037,hall_wall)
                block("Doorway wainscot",(x+sign*2.27,inside,.30),(2.47,.19,.58),
                      room_color,.025,hall_wall)
                block("Door jamb",(x+sign*1.06,inside,1.12),(.16,.25,2.26),p["oak"],.027,hall_wall)
                block("Door stiles",(x+sign*1.84,inside,2.255),(1.64,.20,.09),p["light"],.026,hall_wall)
            block("Backwall plaster",(x,outside,1.12),(7.08,.17,2.24),p["linen"],.035,walls)
            block("Backwall wainscot",(x,outside,.34),(7.05,.222,.61),room_color,.034,walls)
            block("Basswood cornice",(x,outside,2.24),(7.10,.25,.10),p["light"],.037,walls)
            block("Closed door",(x,inside,1.11),(1.95,.15,2.18),p["oak"],.039,door)
            block("Door inset",(x,inside+(.095 if front else -.095),1.17),
                  (1.64,.047,1.72),p["dark"],.051,door)
            block("Door push plate",(x+.70,inside+(.125 if front else -.125),1.02),
                  (.07,.032,.27),p["brass"],.016,door)
            block("Rug",(x,y,.034),(5.65,3.60,.045),room_color,.08)
            block("Rug border",(x,y,.058),(5.36,3.31,.012),p["linen"],.028)
            block("Rug centre",(x,y,.070),(5.22,3.17,.018),room_color,.045)
            for end in (-1,1):
                for dash in range(26):
                    block("Rug fringe",(x-2.51+.195*dash,y+1.83*end,.025),(.036,.12,.025),
                          p["cream"],.006)
            desk_colors = [p["oak"],p["dark"],p["copper"],p["oak"],p["light"],p["dark"],p["oak"],p["dark"]]
            t=table((x,y+(1.07 if not front else -.93),.07),p,
                    width=(2.06,2.32,2.48,2.62,2.14,2.58,2.50,2.24)[room_index],
                    depth=(1.22,1.26,1.25,1.16,1.31,1.37,1.30,1.22)[room_index],
                    worktop=desk_colors[room_index])
            lamp(t,p,(-.80,.33,.99))
            room_details(t,p,x,y,room_index)
            if room_index in (0,1,3):
                for k in range(3):
                    book(t,p,("red","sage","blue")[(room_index+k)%3],
                         (.34+k*.045,-.09,.98+k*.172),w=.50,l=.57)
            if room_index == 0:
                block("Closed laptop",(.08,.31,1.02),(.66,.42,.074),p["deep"],.052,t)
                block("Laptop badge",(.07,.31,1.064),(.092,.068,.014),p["cream"],.021,t)
            if room_index == 2:
                taper("Snack room mug",(.47,.05,1.12),.115,.159,.29,p["red"],t)
                ring("Cup handle",(.62,.05,1.117),.075,.072,.029,p["red"],t,True)
                block("Snack tin",(-.05,-.19,1.045),(.71,.41,.13),p["metal"],.055,t)
                block("Tin trim",(-.05,-.19,1.121),(.65,.36,.048),p["linen"],.048,t)
            if room_index == 3:
                whiteboard=empty("Whiteboard",(x,y-2.12,0))
                block("Dry erase board",(0,0,1.26),(2.35,.15,1.35),p["cream"],.08,whiteboard)
                block("Marker rail",(0,.15,.59),(2.29,.25,.083),p["dark"],.025,whiteboard)
                for k in range(3):
                    block("Marker",(-.63+k*.31,.17,.656),(.24,.064,.05),
                          p[("red","spruce","blue")[k]],.022,whiteboard)
                for k in range(4):
                    block("Ruled whiteboard strokes",(-.43,.081,1.62-.145*k),(.67-.085*k,.012,.018),
                          p["blue"],.004,whiteboard)
            if room_index == 4:
                for k in range(3):
                    x_off=-.16+k*.42
                    color=p[["red","sage","blue"][k]]
                    block("Wrapped gift",(x_off,-.06,1.15),(.36,.42,.34),color,.043,t)
                    block("Ribbon",(x_off,-.06,1.331),(.065,.43,.019),p["cream"],.006,t)
                    ring("Ribbon bow",(x_off,-.09,1.35),.101,.063,.018,p["gold"],t)
            if room_index == 5:
                crate(empty("Cove shipping crate",(.41,-.06,.993),t),p,.90)
                block("Folded blanket",(-.17,-.26,1.071),(.45,.48,.15),p["rose"],.068,t)
                block("Woven binding",(-.17,-.26,1.154),(.38,.033,.019),p["cream"],.008,t)
            if room_index == 6:
                for i,color in enumerate(("blue","rose","gold")):
                    letter = empty("Outgoing letter",(-.41+i*.39,-.14,1.01),t)
                    letter.rotation_euler.z = .10-.12*i
                    envelope(letter,p,color,.42,.31)
                block("Open postal tray",(.53,.26,1.066),(.62,.39,.13),p["dark"],.042,t)
                block("Mail label",(.55,.07,1.08),(.25,.02,.10),p["linen"],.012,t)
            if room_index == 7:
                lantern(empty("Travel lantern",(.59,-.05,1.00),t),p)
                mitten(empty("Winter mitten",(-.01,-.18,1.05),t),p,"red")
                rack=empty("Coat rail",(x,-7.28,.20))
                block("Oak rail",(0,0,1.64),(2.36,.16,.14),p["oak"],.034,rack)
                for sign in (-1,1):
                    block("Rail post",(sign*1.08,0,.89),(.14,.20,1.78),p["dark"],.032,rack)
                for i,col in enumerate(("sage","rose","deep")):
                    block("Hanging coat",(-.70+i*.69,.17,1.03),(.47,.15,.87),p[col],.083,rack)
            chair((x-.86,y,.06),p,room_color,.19)
            if room_index != 5:
                chair((x+.72,y,.06),p,room_color,-.22)
            else:
                c=empty("Cove bench",(x+1.12,y+.24,0))
                c.rotation_euler.z=-.1
                block("Cove bench cushion",(0,0,.57),(.98,.60,.19),p["rose"],.076,c)
                block("Cove bench apron",(0,0,.41),(.97,.59,.22),p["dark"],.063,c)
                block("Cove bench pad",(0,.26,.76),(.98,.18,.32),p["linen"],.075,c)
            for sign in (-1,1):
                if front:
                    block("Window ledge",(x+sign*1.39,-7.36,1.08),(1.13,.36,.09),p["light"],.03,walls)
                    block("Frosted glass",(x+sign*1.39,-7.39,1.51),(1.04,.052,.80),p["window"],.019,walls)
                    block("Window sash",(x+sign*1.39,-7.35,1.51),(.044,.041,.80),p["cream"],.01,walls)
                else:
                    shelf=empty("Bookcase",(x+sign*2.76,6.89,0))
                    block("Bookcase cabinet",(0,0,.47),(.70,.57,.94),p["dark"],.055,shelf)
                    for z in (.24,.60,.96):
                        block("Bookcase shelf",(0,-.025,z),(.78,.59,.085),p["light"],.021,shelf)
                    for level in (.29,.65):
                        for b in range(5):
                            block("Book spine",(-.25+.12*b,-.21,level+.12),
                                  (.09,.13,rng.uniform(.18,.27)),
                                  p[rng.choice(["blue","red","sage","gold","cream"])],.015,shelf)
    for side in (-1,1):
        for x in ROOM_X:
            block("Room threshold",(x,side*1.98,.021),(1.81,.33,.043),p["dark"],.052)
    for i in range(11):
        block("Hall runner",(-13.72+i*3.33,0,.013),(2.75,.96,.019),
              p["dark"] if i%2 else p["spruce"],.095)

    welcome = table((FRONT_DESK_X-.48,4.78,.04),p,2.60,1.30,p["oak"])
    block("Reception counter face",(0,-.64,.58),(2.54,.14,.77),p["spruce"],.07,welcome)
    block("Reception brass panel",(0,-.726,.61),(1.86,.028,.37),p["gold"],.027,welcome)
    block("Reception inset",(0,-.747,.61),(1.71,.015,.27),p["dark"],.025,welcome)
    dispenser(empty("Paw sanitizer",(.45,-.19,1.00),welcome),p)
    book(welcome,p,"red",(-.39,.13,1.00),.56,.64)
    lamp(welcome,p,(-.84,.24,1.00))
    block("Reception mat",(FRONT_DESK_X,2.76,.036),(3.34,1.52,.046),p["sage"],.083)
    block("Reception rug border",(FRONT_DESK_X,2.76,.061),(3.08,1.26,.012),p["linen"],.046)
    block("Reception rug inset",(FRONT_DESK_X,2.76,.069),(2.96,1.12,.015),p["sage"],.046)
    for side in (-1,1):
        block("Reception back panel",(FRONT_DESK_X,side*7.51,.40),(4.65,.16,.80),p["linen"],.063)
    block("West library bench",(FRONT_DESK_X,-5.30,.43),(2.85,.77,.41),p["oak"],.082)
    block("West bench cushion",(FRONT_DESK_X,-5.30,.70),(2.80,.79,.14),p["sage"],.054)

    tree(p, (SERVICE_X-.02,-5.09,.07))
    t = table((SERVICE_X+.37,4.70,.03),p,2.45,1.35)
    display_printer = empty("Library printer",(0,0,1.075),t)
    display_printer.rotation_euler.z = pi
    desktop_printer(display_printer,p)
    lamp(t,p,(.86,.20,.99))
    block("Entrance mat",(SERVICE_X+.36,-2.96,.032),(2.17,1.36,.045),p["deep"],.07)
    block("Entrance mat border",(SERVICE_X+.36,-2.96,.058),(1.98,1.17,.015),p["sage"],.045)
    block("Parcel bench",(SERVICE_X+1.71,-6.08,.335),(.65,1.39,.64),p["dark"],.066)
    for k in range(3):
        block("Winter parcel",(SERVICE_X+1.67,-6.54+.45*k,.76),(.43,.36,.28),p[("rose","sage","light")[k]],.047)
        block("Parcel ribbon",(SERVICE_X+1.67,-6.54+.45*k,.91),(.057,.36,.019),p["cream"],.006)
    block("Exit door",(SERVICE_X+1.80,-4.47,1.03),(.18,1.63,2.06),p["spruce"],.10)
    block("Exit glazing",(SERVICE_X+1.67,-4.47,1.24),(.080,1.22,1.08),p["window"],.078)
    block("Exit door handle",(SERVICE_X+1.58,-4.96,1.02),(.14,.12,.27),p["gold"],.04)
    for y in (-7.28,7.28):
        for x in (-15.78,-10.98,-3.85,3.31,10.48,17.64,22.44):
            block("Corner trim",(x,y,.30),(.20,.20,.60),p["linen"],.035)
    bpy.context.view_layer.update()
    merge_set_by_material()
    save_and_export("library")


def raccoon():
    reset()
    p=palette()
    fur=mat("Warm ash fur","857571")
    forehead=mat("Ash highlights","a89b90")
    mask=mat("Bandit mask","443b43")
    dark=mat("Paw fur","554952")
    pink=mat("Ear velvet","d39a8f")
    root=empty("RaccoonArt")
    trunk=empty("Torso",(0,0,.34),root)
    blob("Tummy",(0,.0,.05),(.31,.44,.31),fur,trunk)
    blob("Bib",(0,-.305,.07),(.225,.16,.266),p["linen"],trunk)
    head=empty("HeadPivot",(0,-.23,.66),root)
    blob("Head",(0,0,.055),(.393,.318,.319),forehead,head)
    for sign in (-1,1):
        blob("Outer ear",(sign*.261,-.005,.286),(.143,.093,.17),dark,head,-sign*.20)
        blob("Inner ear",(sign*.265,-.062,.295),(.099,.048,.119),pink,head,-sign*.20)
        blob("Cream cheek",(sign*.233,-.199,-.012),(.175,.141,.126),p["linen"],head)
        blob("Eye mask",(sign*.171,-.269,.096),(.163,.081,.133),mask,head,-sign*.18)
        blob("Eye",(sign*.141,-.339,.098),(.076,.051,.081),p["ink"],head)
        blob("Eye catchlight",(sign*.141-.021,-.386,.123),(.025,.011,.026),p["cream"],head)
        blob("Lower catchlight",(sign*.141+.024,-.385,.076),(.010,.006,.012),p["cream"],head)
        eyebrow=empty("BrowL" if sign<0 else "BrowR",(sign*.153,-.293,.215),head)
        blob("Brow tuft",(0,0,0),(.087,.035,.020),p["linen"],eyebrow,sign*.18)
        for i in range(3):
            blob("Whisker freckle",(sign*(.125+.034*i),-.346+.007*i,-.036-.015*(i%2)),
                 (.012,.009,.011),dark,head)
    blob("Muzzle",(0,-.277,-.035),(.164,.127,.11),p["cream"],head)
    blob("Velvet nose",(0,-.385,.002),(.079,.048,.047),p["ink"],head)
    strand("Tiny mouth",[(-.056,-.373,-.066),(0,-.39,-.079),(.049,-.372,-.065)],.009,dark,head)
    for sign,letter in ((-1,"L"),(1,"R")):
        for front,z,suffix in ((True,-.26,"Front"),(False,.27,"Back")):
            leg=empty(suffix+letter,(sign*.234,z,.106),root)
            blob("Lower leg",(0,.008,.102),(.101,.111,.15),fur,leg)
            blob("Paw",(0,-.053,-.023),(.113,.146,.086),dark,leg)
            for toe in (-1,0,1):
                strand("Toe",[(toe*.044,-.178,-.012),(toe*.044,-.186,-.026)],
                       .005,forehead,leg)
    tail=empty("TailPivot",(0,.29,.40),root)
    centers=[(0,.12,.01),(.02,.28,.026),(.055,.43,.062),(.095,.56,.127),
             (.145,.66,.204),(.18,.74,.275)]
    for i,(x,y,z) in enumerate(centers):
        blob("Tail stripe",(x,y,z),(.164-i*.011,.185-i*.011,.142-i*.011),
             dark if i%2 else fur,tail,-.15)
    save_and_export("raccoon")


def visitor():
    reset()
    p=palette()
    skin=mat("Clay skin","cf956c")
    hair=mat("Chestnut hair","513430")
    root=empty("VisitorArt")
    blob("Coat",(0,0,.80),(.28,.188,.285),p["sage"],root).name="Coat"
    blob("Scarf",(0,-.076,1.014),(.225,.144,.084),p["red"],root)
    block("Scarf end",(.12,-.179,.91),(.106,.046,.26),p["red"],.034,root)
    blob("Backpack",(0,.18,.796),(.225,.149,.235),p["oak"],root)
    head=empty("VisitorHead",(0,-.043,1.18),root)
    blob("Head",(0,0,0),(.225,.184,.225),skin,head)
    blob("Hair cap",(0,.025,.125),(.233,.182,.166),hair,head)
    for sign,letter in ((-1,"L"),(1,"R")):
        blob("Ear",(sign*.211,-.003,-.011),(.047,.039,.061),skin,head)
        blob("Eye",(sign*.082,-.169,.013),(.029,.021,.032),p["ink"],head)
        blob("Lens glint",(sign*.082-.009,-.188,.024),(.009,.004,.011),p["cream"],head)
        arm=empty("Arm"+letter,(sign*.267,-.008,.891),root)
        blob("Sleeve",(0,0,-.12),(.091,.087,.17),p["sage"],arm)
        blob("Hand",(0,-.016,-.246),(.065,.06,.077),skin,arm)
        leg=empty("Leg"+letter,(sign*.13,.02,.575),root)
        blob("Trousers",(0,0,-.216),(.115,.105,.264),p["deep"],leg)
        block("Shoe",(0,-.064,-.488),(.222,.316,.16),p["cocoa"],.069,leg)
        block("Shoe sole",(0,-.065,-.548),(.227,.325,.057),p["cream"],.026,leg)
    blob("Nose",(0,-.176,-.032),(.052,.039,.044),skin,head)
    save_and_export("visitor")


def library_cart(parent,p):
    green=mat("Powder-coated cart frame","31574c",.37,.22)
    rim=mat("Cart brass rivets","bb9d62",.38,.68)
    for level in (.23,.63,1.02):
        block("Oiled oak shelf",(0,0,level),(.88,1.25,.087),p["oak"],.037,parent)
        for rail in (-1,1):
            block("Shelf side rail",(rail*.435,0,level+.051),(.05,1.22,.098),green,.016,parent)
            block("Shelf end rail",(0,rail*.604,level+.051),(.85,.047,.098),green,.016,parent)
        for plank in (-.26,0,.26):
            block("Board join",(plank,0,level+.044),(.005,1.12,.004),p["dark"],.001,parent)
    for x in (-.40,.40):
        for y in (-.552,.552):
            block("Upright",(x,y,.67),(.062,.065,1.14),green,.024,parent)
            for level in (.36,.76,1.12):
                blob("Brass bolt",(x*1.082,y,level),(.012,.023,.023),rim,parent)
            wheel=taper("Rubber caster",(x,y,.113),.111,.111,.078,p["rubber"],parent,segments=28)
            wheel.rotation_euler.y=pi/2
            hub=taper("Caster hub",(x*1.095,y,.113),.063,.063,.018,p["steel"],parent,segments=24)
            hub.rotation_euler.y=pi/2
    for x in (-.35,.35):
        strand("Drawbar",[(x,-.59,.93),(x*.83,-.79,.88),(x*.40,-1.03,.61),
                          (x*.3,-1.29,.51)],.031,green,parent)
    strand("Insulated grip",[(-.145,-1.29,.51),(.145,-1.29,.51)],.056,p["rubber"],parent)
    for x in (-.15,.15):
        blob("Grip collar",(x,-1.29,.51),(.025,.062,.062),rim,parent)
    block("Library inventory tag",(0,.636,.86),(.28,.027,.108),rim,.013,parent)


def forepaw(parent,p,hand):
    brown=mat("Raccoon forearm fur","77665b",.94)
    wrist=mat("Soot brown wrist fur","463a39",.87)
    fingers=mat("Raccoon fingers","423637",.83)
    nail=mat("Short raccoon claws","b39d84",.47)
    pads=mat("Raccoon pads","694c4a",.75)
    blob("Foreleg taper",(0,-.83,.165),(.138,.87,.142),brown,parent)
    blob("Dark wrist",(0,-.26,.154),(.149,.38,.137),wrist,parent)
    blob("Narrow palm",(0,.011,.145),(.151,.21,.109),fingers,parent)
    blob("Palm pad",(0,.037,.233),(.089,.112,.019),pads,parent)
    for index in range(5):
        x=(index-2)*.052*hand
        length=(.107,.178,.191,.171,.136)[index]
        joint=(x,.141+(0 if index else -.049),.151)
        middle=(x*1.20,.151+length*.54,.149)
        tip=(x*1.38,.141+length,.131)
        strand("Slender digit",[joint,middle,tip],.027+(index==2)*.003,fingers,parent)
        blob("Finger pad",(tip[0],tip[1]-.009,tip[2]+.024),(.020,.029,.010),pads,parent)
        strand("Small nail",[tip,(tip[0]*1.014,tip[1]+.036,.129)],.011,nail,parent)
    fur=Random(738)
    for i in range(27):
        y=-1.3+fur.random()*1.01
        x=fur.uniform(-.125,.125)
        z=.163+.138*sqrt(max(0,1-(x/.145)**2-((y+.81)/.93)**2))
        strand("Guard hair",[(x,y,z),(x+fur.uniform(-.022,.022),y-.103,z-.007)],
               .0022,p["dark"] if i%3 else p["linen"],parent)


def blue_pump(parent,p):
    plastic=mat("Blue pump PET","367bac",.29)
    liquid=mat("Clear blue gel band","71afd0",.25)
    white=mat("Pump housing","e0e9e9",.48)
    block("Pressed cobalt bottle",(0,0,.299),(.43,.31,.597),plastic,.089,parent)
    block("Blue liquid window",(.177,.138,.259),(.05,.017,.31),liquid,.015,parent)
    label=block("Label stock",(0,0,.601),(.295,.210,.008),white,.027,parent)
    label.location.y=-.011
    printed_letters(parent,"PAW GEL",(0,-.035,.612),.055,p["deep"])
    taper("Threaded collar",(0,0,.628),.103,.098,.074,p["rubber"],parent,segments=32)
    pump=empty("Pump",parent=parent)
    taper("Pump shaft",(0,0,.725),.036,.035,.14,p["steel"],pump,segments=24)
    block("Pump lever",(.091,0,.785),(.355,.12,.073),white,.034,pump)
    taper("Nozzle",(.235,0,.729),.028,.023,.067,white,pump,segments=24)


def smooth_paw(parent,p,hand):
    skin=mat("Dark cinnamon raccoon toes","58382e",.83)
    pad=mat("Warm cocoa raccoon pads","583730",.91)
    claw=mat("Soft horn raccoon claw tips","806358",.78)
    # A single tapered wrist and palm keeps the base of the paw continuous.
    profile=[(-.255,.054,.045,.117),(-.224,.065,.053,.120),
             (-.161,.077,.059,.124),(-.087,.093,.065,.128),
             (-.020,.102,.069,.129),(.050,.105,.067,.128),
             (.108,.094,.058,.125),(.143,.065,.044,.121),(.158,.028,.025,.118)]
    segments=32
    vertices=[(wide*cos(i*2*pi/segments),y,center+rise*sin(i*2*pi/segments))
              for y,wide,rise,center in profile for i in range(segments)]
    faces=[(row*segments+i,(row+1)*segments+i,(row+1)*segments+(i+1)%segments,
            row*segments+(i+1)%segments) for row in range(len(profile)-1) for i in range(segments)]
    faces.extend([tuple(range(segments)),tuple(reversed(range(len(vertices)-segments,len(vertices))))])
    mesh=bpy.data.meshes.new("Tapered raccoon paw")
    mesh.from_pydata(vertices,[],faces)
    palm=bpy.data.objects.new("RaccoonPalm",mesh)
    bpy.context.collection.objects.link(palm)
    palm.parent=parent
    palm.data.materials.append(skin)
    for face in mesh.polygons:
        face.use_smooth=True
    # Round, low coat clumps over the wrist lift the silhouette without hiding the toes.
    shades=[mat("Raccoon wrist chestnut","79513d",.91),
            mat("Raccoon wrist russet","875d46",.93),
            mat("Raccoon wrist honey","96694d",.93)]
    for row,(y,width,outer) in enumerate(((-.169,.058,.180),(-.109,.076,.191),(-.041,.091,.195))):
        for i in range(5):
            x=(i-2)*width*.35
            z=outer-.017*(abs(i-2)/2)**1.7
            lock=blob("Soft wrist coat",(x,y+i*.004,z),(.024,.049,.020),shades[(row+i)%3],parent)
            lock.rotation_euler.z=(i-2)*.14*hand
            lock.rotation_euler.x=.14
    # The center fingers are longer. The little first digit sits lower and off to the side.
    for i,(x,y,length,width) in enumerate(((-.080,.053,.079,.023),(-.056,.101,.129,.021),
                                          (-.014,.116,.148,.022),(.030,.106,.133,.021),(.067,.077,.103,.019))):
        digit=empty("Toe_"+str(i),(x*hand,y,.122),parent)
        digit.rotation_euler.z=(2-i)*.095*hand
        blob("Rounded toe",(0,length*.42,0),(width,length*.69,.024),skin,digit)
        blob("Oval finger pad",(0,length*.67,-.019),(width*.71,length*.28,.009),pad,digit)
        strand("Rounded short claw",[(0,length*.93,-.005),(0,length*1.06,-.011),
                                     (0,length*1.11,-.019)],.0065,claw,digit)
    blob("Main palm pad",(0,.028,.047),(.066,.079,.016),pad,parent)
    blob("Heel pad",(.015*hand,-.112,.052),(.054,.038,.012),pad,parent)

def glass_pump(parent,p):
    plastic=mat("Cloud blue PET","a2dce7",.24)
    gel=mat("Pale blue sanitizer","76c9d9",.19)
    white=mat("Ivory pump","eef5ef",.42)
    block("TranslucentShell",(0,0,.266),(.45,.34,.532),plastic,.091,parent)
    block("GelReservoir",(0,0,.155),(.383,.272,.294),gel,.079,parent)
    block("Bottle foot",(0,0,.026),(.407,.278,.048),plastic,.022,parent)
    taper("Bottle shoulder",(0,0,.536),.11,.083,.103,plastic,parent,segments=40)
    strand("Intake tube",[(0,0,.559),(0,-.02,.42),(.016,-.032,.098)],.013,white,parent)
    block("Paper oval label",(-.041,-.172,.260),(.236,.009,.137),white,.029,parent)
    ring("Label border",(-.041,-.181,.26),.061,.044,.004,gel,parent,True)
    taper("Threaded collar",(0,0,.588),.087,.083,.069,white,parent,segments=32)
    pump=empty("Pump",parent=parent)
    taper("Pump shaft",(0,0,.665),.032,.032,.104,p["steel"],pump,segments=24)
    block("Rounded pump lever",(.103,0,.712),(.342,.103,.065),white,.030,pump)
    taper("Nozzle",(.245,0,.669),.024,.021,.042,white,pump,segments=24)
    empty("NozzleTip",(.245,0,.646),pump)
    empty("PressHere",(.07,0,.748),pump)


def tea_set(p):
    cream=mat("Oat porcelain","dfd5bd",.32)
    enamel=mat("Juniper tea enamel","385954",.35,.08)
    copper=mat("Worn copper tea metal","b97951",.32,.67)
    steam=mat("Birch tea handle","866349",.62)
    kettle=empty("pouring_kettle")
    blob("Spun copper belly",(0,0,.263),(.358,.316,.270),copper,kettle)
    taper("Bottom standing ring",(0,0,.050),.288,.305,.066,copper,kettle,segments=44)
    ring("Belly seam",(0,0,.179),.346,.313,.012,copper,kettle)
    taper("Kettle top",(0,0,.481),.247,.173,.105,enamel,kettle,segments=44)
    ring("Rolled lid edge",(0,0,.447),.25,.25,.017,copper,kettle)
    blob("Handle button",(0,0,.558),(.062,.051,.043),steam,kettle)
    curve=[(-.270,0,.231),(-.43,0,.282),(-.501,0,.409),(-.433,0,.505),(-.299,0,.461)]
    strand("Curved handle",curve,.055,steam,kettle)
    tube=[(.248,0,.219),(.352,0,.258),(.443,0,.363),(.521,0,.456),(.580,0,.489)]
    for i,point in enumerate(tube):
        radius=.093-i*.014
        blob("Shaped pouring spout",point,(radius*1.27,radius,radius*1.12),copper,kettle)
    taper("Spout opening",(.609,0,.503),.039,.038,.022,p["ink"],kettle,segments=32).rotation_euler.y=1.14
    empty("TeaSpout",(.620,0,.505),kettle)
    flask=empty("tea_flask")
    # Spun steel profile includes the interior; the top remains open.
    profile=[(.0,.022),(.214,.022),(.258,.055),(.268,.096),(.261,.50),
             (.226,.58),(.198,.604),(.193,.650),(.201,.661),(.190,.667),
             (.174,.658),(.174,.610),(.179,.55),(.224,.48),(.228,.09),(.0,.074)]
    n=56
    vertices=[(r*cos(i*2*pi/n),r*sin(i*2*pi/n),z) for r,z in profile for i in range(n)]
    faces=[(row*n+i,row*n+(i+1)%n,(row+1)*n+(i+1)%n,(row+1)*n+i)
           for row in range(len(profile)-1) for i in range(n)]
    mesh=bpy.data.meshes.new("Steel flask with open liner")
    mesh.from_pydata(vertices,[],faces)
    vessel=bpy.data.objects.new("Rolled inner lining",mesh)
    bpy.context.collection.objects.link(vessel)
    vessel.parent=flask
    for color in [enamel,p["steel"],p["brass"]]:
        vessel.data.materials.append(color)
    for face in mesh.polygons:
        row=face.index//n
        face.material_index=0 if row<5 else (2 if row in [7,8] else 1)
        face.use_smooth=True
    ring("Gold capacity ring",(0,0,.610),.175,.175,.008,p["gold"],flask)
    block("Small ceramic badge",(0,-.26,.37),(.173,.016,.12),cream,.027,flask)
    for j in range(2):
        ring("Machined neck thread",(0,0,.571+j*.028),.204,.204,.007,p["steel"],flask)
    cap=empty("tea_flask_cap")
    taper("Threaded flask cap",(0,0,.065),.225,.226,.128,enamel,cap,segments=48)
    ring("Cap trim",(0,0,.025),.224,.224,.012,p["brass"],cap)
    obj=empty("tea_cup")
    taper("Porcelain bowl",(0,0,.135),.14,.200,.27,cream,obj,segments=40)
    ring("Hand painted cup rim",(0,0,.270),.191,.191,.017,enamel,obj)
    taper("Cup interior",(0,0,.270),.164,.164,.006,p["dark"],obj,segments=40)
    ring("Loop cup handle",(.199,0,.145),.094,.079,.024,cream,obj,True)
    saucer=empty("tea_saucer")
    taper("Stoneware coaster",(0,0,.029),.271,.304,.058,cream,saucer,segments=52)
    ring("Coaster glazed edge",(0,0,.060),.265,.265,.012,enamel,saucer)


def desktop_printer(parent,p):
    printer(parent,p)
    shell=mat("Office printer porcelain","b1b7bb",.42)
    block("Lower paper drawer",(0,0,-.034),(1.34,.93,.102),shell,.035,parent)
    block("Blank feed stack",(-.135,-.124,.579),(.59,.38,.031),p["paper"],.01,parent)
    block("Top feed stop",(-.14,-.311,.604),(.68,.035,.076),p["rubber"],.009,parent)
    for i in range(9):
        block("Cooling slot",(-.477+.063*i,-.367,.553),(.037,.018,.012),p["ink"],.004,parent)
    for i in range(3):
        taper("Status lights",(.46+i*.052,.092,.556),.015,.015,.014,
              (p["green"],p["window"],p["gold"])[i],parent,segments=16)
    printed_letters(parent,"SORRELLS",(-.140,.14,.564),.078,p["deep"])


def cart_parcel(obj,p):
    block("Packed carton",(0,0,.161),(.78,.55,.322),p["light"],.035,obj)
    block("Folded packing tape",(0,0,.327),(.094,.54,.014),p["oak"],.004,obj)
    block("Paper delivery tag",(.18,-.06,.329),(.211,.171,.013),p["paper"],.008,obj,.145)
    printed_letters(obj,"HOME",(.18,-.06,.338),.061,p["cocoa"])


def silk_hanger(parent, material, highlight):
    for ply, shade in enumerate((material, highlight)):
        twist = ply*pi
        curve = []
        for i in range(65):
            angle = 2*pi*i/64
            reach = (1-cos(angle))*.5
            curve.append((.104*sin(angle)*(.58+.42*reach)+.003*cos(18*angle+twist),
                          .391+.311*reach+.003*sin(18*angle+twist),
                          .159+.019*sin(angle)+.0025*cos(18*angle+twist)))
        strand("Twisted silk",curve,.0055,shade,parent)
    for offset in (-.009,.002,.013):
        ring("Silk hitch",(offset,.397,.163),.027,.014,.006,material,parent)
    strand("Short silk tail",[(0,.396,.167),(-.031,.401,.170),
           (-.059,.428,.163),(-.067,.461,.153)],.006,highlight,parent)


def pine_scale(name, parent, material, profile, twist, lifted=0.0):
    vertices = []
    sides = (-1,-.75,-.38,0,.38,.75,1)
    for y, width, crown, cup in profile:
        for t in sides:
            vertices.append((width*t+twist*y,y+.004*t,
                             crown+cup*(1-t*t)+lifted))
    span = len(sides)
    faces = [(i*span+j,i*span+j+1,(i+1)*span+j+1,(i+1)*span+j)
             for i in range(len(profile)-1) for j in range(span-1)]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices,[],faces)
    mesh.update()
    scale = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(scale)
    scale.parent = parent
    scale.data.materials.append(material)
    for face in mesh.polygons:
        face.use_smooth = True


def ornament_props(p):
    wood = mat("Pinecone heartwood","4e2d20",.83)
    scales = [mat(f"Pinecone scale {i}",tone,.69) for i,tone in enumerate(
        ("71442b","895531","9a643a","78482d","a57447","633c29","8e5532"))]
    gilt = [mat("Leaf gold "+tone,tone,.27,.68) for tone in ("e8b758","d19a42","efc270")]
    brass = mat("Eyelet brass","c49b5e",.29,.72)
    silk = mat("Burgundy silk","8f302c",.43)
    silk_edge = mat("Crimson silk sheen","be5445",.39)
    detail = Random(417)
    cone = empty("pinecone_keepsake")
    blob("Heartwood",(0,-.035,.161),(.181,.355,.124),wood,cone)
    for row in range(12):
        y = -.333 + row*.059
        belly = sqrt(max(.06,1-((y+.042)/.367)**2))
        radius = .206 * belly
        columns = max(5,round(12*belly))
        for column in range(columns):
            angle = (column+row*.56)*2*pi/columns+detail.uniform(-.064,.064)
            x = radius*sin(angle)
            h = .162+radius*.61*cos(angle)
            base = empty(f"Scale_{row}_{column}",(x,y+detail.uniform(-.009,.008),h),cone)
            base.rotation_euler.y = angle
            base.rotation_euler.z = detail.uniform(-.11,.11)
            width = detail.uniform(.036,.048)
            rise = detail.uniform(.041,.069) * (.86+.14*belly)
            twist = detail.uniform(-.17,.17)
            crown = [(-.044,.52*width,-.014,.006),(-.025,.82*width,-.007,.009),
                     (.000,width,.006,.013),(.027,.96*width,.021,.014),
                     (.052,.76*width,rise*.70,.010),(.067,.47*width,rise,.007),
                     (.073,.10*width,rise*.97,.003)]
            pine_scale("Curled wood scale",base,detail.choice(scales),crown,twist)
            edge = [(.044,.71*width,.021+(rise*.70-.021)*.68,.0115),
                    (.052,.76*width,rise*.70,.010),(.067,.47*width,rise,.007),
                    (.073,.10*width,rise*.97,.003)]
            pine_scale(f"GiltBand_{row//4}",base,detail.choice(gilt),edge,twist,.002)
    blob("Eyelet seat",(0,.337,.152),(.045,.049,.030),brass,cone)
    ring("Brass eyelet",(0,.389,.156),.050,.052,.010,brass,cone)
    finished = empty("finished_pinecone")
    originals = [cone]+list(cone.children_recursive)
    replicas = {original: original.copy() for original in originals}
    for original, replica in replicas.items():
        bpy.context.collection.objects.link(replica)
        replica.parent = finished if original==cone else replicas[original.parent]
    silk_hanger(finished,silk,silk_edge)

    brush = empty("gilding_brush")
    blob("Turned walnut handle",(0,-.133,.031),(.025,.167,.023),wood,brush)
    block("Brass ferrule",(0,.050,.035),(.098,.096,.051),brass,.015,brush)
    for i in range(15):
        x = (i-7)*.006
        length = detail.uniform(.183,.200)
        strand("Soft bristle",[(x,.085,.035),(x*1.12,.145,.023),
               (x*1.27,length,.013)],.0036,p["linen"],brush)

    tin = empty("gilding_tin")
    taper("Brass leaf tin",(0,0,.025),.137,.149,.050,brass,tin,32)
    ring("Rolled tin lip",(0,0,.054),.135,.135,.010,brass,tin)
    for i in range(12):
        angle = 2*pi*i/12
        r = detail.uniform(.021,.081)
        flake = block("Gold leaf flake",(r*cos(angle),r*sin(angle),.039+i*.0017),
                      (.066,.048,.003),gilt[i%3],0,tin,angle)
        flake.rotation_euler.x = detail.uniform(-.18,.18)


def ornament_craft_props(p):
    ornament_props(p)
    staple=empty("desk_stapler")
    block("Steel base",(0,0,.045),(.31,.64,.086),p["steel"],.025,staple)
    top=empty("StaplerArm",(0,-.23,.13),staple)
    block("Baked enamel lever",(0,.218,.105),(.30,.61,.155),p["red"],.047,top)
    taper("Hinge pin",(0,.0,.02),.059,.059,.322,p["brass"],top).rotation_euler.y=pi/2
    roll=empty("wool_roll")
    for i,shade in enumerate((p["rose"],p["linen"],p["rose"],p["linen"],p["rose"])):
        radius = .149-i*.021
        taper("Rolled wool selvage",(0,0,.15),radius,radius,1.06-i*.007,shade,roll,
              segments=32).rotation_euler.y=pi/2


def next_patch_props(p):
    library_cart(empty("cart"),p)
    cart_parcel(empty("closed_parcel"),p)
    forepaw(empty("washing_left"),p,-1)
    forepaw(empty("washing_right"),p,1)
    blue_pump(empty("blue_sanitizer"),p)
    desktop_printer(empty("printer"),p)


def packing_tissue(parent,p):
    tints=[mat("Tissue "+str(i),color,.92) for i,color in enumerate(
        ("d9b782","e7cfa2","f1dbb5","c9a979","efce9f"))]
    rng=Random(87495)
    for sheet in range(3):
        cols,rows=12,10
        verts=[]
        for j in range(rows):
            for i in range(cols):
                u,v=i/(cols-1),j/(rows-1)
                x=(u-.5)*1.83
                y=(v-.5)*1.25
                z=.075+.036*sheet+.044*sin(u*21.1+sheet)*cos(v*13.1)
                z+=.036*rng.random()+.150*(abs(u-.5)*1.98)**4+.115*(abs(v-.5)*1.96)**5
                verts.append((x+rng.uniform(-.045,.045),y+rng.uniform(-.037,.037),z))
        faces=[]
        for j in range(rows-1):
            for i in range(cols-1):
                k=j*cols+i
                faces.extend([(k,k+1,k+cols),(k+1,k+cols+1,k+cols)])
        mesh=bpy.data.meshes.new("Crumpled tissue sheet")
        mesh.from_pydata(verts,[],faces)
        obj=bpy.data.objects.new("Crumpled tissue sheet",mesh)
        bpy.context.collection.objects.link(obj)
        obj.parent=parent
        obj.scale=(1.0-sheet*.062,1.0-sheet*.055,1.0)
        obj.rotation_euler.z=(sheet-1)*.103
        for tint in tints:
            mesh.materials.append(tint)
        for polygon in mesh.polygons:
            polygon.material_index=rng.choice([0,1,1,1,2,2,3,4])
        thickness=obj.modifiers.new("Folded paper edge","SOLIDIFY")
        thickness.thickness=.007


def care_scene_props(p):
    smooth_paw(empty("plush_left"),p,-1)
    smooth_paw(empty("plush_right"),p,1)
    glass_pump(empty("clear_sanitizer"),p)
    tea_set(p)
    packing_tissue(empty("parcel_tissue"),p)


def props():
    reset()
    p=palette()
    for name, scale in (("crate",1),("crate_medium",.78),("crate_small",.60)):
        crate(empty(name),p,scale)
    r=empty("cardboard")
    block("Fibre bottom",(0,0,.04),(1.23,.86,.083),p["oak"],.032,r)
    for sign in (-1,1):
        block("Long side",(0,sign*.42,.215),(1.26,.06,.41),p["light"],.03,r)
        block("End side",(sign*.61,0,.215),(.061,.853,.41),p["light"],.027,r)
        block("Factory score",(0,sign*.451,.108),(1.17,.005,.013),p["oak"],.004,r)
        for i in range(15):
            block("Corrugation",(-.56+i*.08,sign*.423,.419),(.012,.043,.009),p["oak"],.002,r)
    block("Parcel label",(-.264,.454,.225),(.268,.009,.117),p["paper"],.013,r,-.04)
    for name,color in (("flap","light"),("tape","gold"),("scrap_cream","paper"),
                      ("scrap_rose","rose"),("scrap_blue","blue"),("scrap_green","green"),
                      ("blanket","rose"),("rags","sage"),("ribbon","red"),("ornament_half","copper"),
                      ("paper","paper"),("card","linen"),("sleeve","sage")):
        obj=empty(name)
        widths={"flap":(.60,.36,.06),"tape":(.67,.14,.052),"paper":(.61,.80,.02),
                "blanket":(1.37,.91,.12),"rags":(.53,.43,.19),"ribbon":(.60,.19,.056),
                "card":(1.10,.88,.07),"sleeve":(1.08,.74,.145)}
        dims=widths.get(name,(.35,.27,.033))
        if name.startswith("scrap_"):
            torn_paper(obj,p,color)
        elif name=="ornament_half":
            blob("Cone half",(0,0,.078),(.235,.36,.095),p[color],obj)
            for i in range(4):
                blob("Pinecone fold",(0,-.18+i*.12,.126),(.22-.024*i,.052,.028),p["gold"],obj)
        else:
            block("Material",(0,0,dims[2]/2),dims,p[color], min(.056,dims[2]*.40),obj)
        if name=="paper":
            for i in range(5):
                block("Paper ruling",(0,-dims[1]*.27+i*dims[1]*.125,dims[2]+.005),
                      (dims[0]*.72,.009,.005),p["dark"],.001,obj)
        if name in ("sleeve","blanket"):
            for sign in (-1,1):
                block("Bound edge",(sign*dims[0]*.39,0,dims[2]+.006),
                      (.021,dims[1]*.88,.014),p["cream"],.004,obj)
    for name,color in (("book_red","red"),("book_blue","deep"),("book_green","sage"),
                      ("book_gold","gold"),("book_cream","linen"),("book_rose","rose")):
        book(empty(name),p,color,w=.54,l=.68)
    obj=empty("laptop")
    block("Anodized base",(0,0,.042),(.81,.59,.073),p["steel"],.038,obj)
    block("Closed screen seam",(0,0,.081),(.805,.583,.017),p["rubber"],.015,obj)
    block("Aluminum lid",(0,0,.103),(.81,.59,.035),p["metal"],.026,obj)
    taper("Inlaid badge",(0,0,.126),.048,.048,.007,p["steel"],obj,segments=32)
    for y in (-.055,.073,.131):
        block("Port",(.407,y,.042),(.010,.047,.022),p["ink"],.006,obj)
    for name,color in (("coil","ink"),("string","gold"),
                      ("staple","metal"),("bow","red")):
        obj=empty(name)
        ring("Loop",(0,0,.057),.21,.14,.037,p[color],obj)
        ring("Second loop",(0,0,.108),.16,.105,.026,p[color],obj)
        if name == "coil":
            block("USB-C plug",(.216,.101,.070),(.116,.070,.036),p["rubber"],.019,obj)
            block("Nickel connector",(.288,.101,.070),(.052,.041,.024),p["steel"],.01,obj)
    obj=empty("thermos")
    taper("Thermos body",(0,0,.31),.16,.155,.62,p["enamel"],obj,segments=40)
    taper("Stainless neck",(0,0,.624),.115,.106,.084,p["steel"],obj,segments=40)
    ring("Thermos heel",(0,0,.058),.159,.159,.016,p["steel"],obj)
    ring("Thermos shoulder",(0,0,.582),.152,.152,.014,p["steel"],obj)
    block("Thermos label",(0,.153,.37),(.195,.015,.158),p["cream"],.025,obj)
    block("Thermos label rule",(0,.162,.337),(.105,.007,.009),p["enamel"],.003,obj)
    obj=empty("cap")
    taper("Thermos cap",(0,0,.092),.124,.115,.18,p["dark"],obj)
    for name in ("mug","kettle"):
        obj=empty(name)
        scale=.83 if name=="mug" else 1.24
        taper("Glazed pot",(0,0,.18*scale),.173*scale,.227*scale,.33*scale,p["ceramic"],obj,segments=40)
        taper("Tea",(0,0,.339*scale),.196*scale,.196*scale,.009,p["cocoa"],obj)
        ring("Thrown rim",(0,0,.347*scale),.214*scale,.214*scale,.017*scale,p["cream"],obj)
        ring("Handle",(.239*scale,0,.203*scale),.096*scale,.101*scale,.031,p["ceramic"],obj,True)
        if name=="kettle":
            s=taper("Spout",(-.24,0,.34),.09,.047,.21,p["ceramic"],obj)
            s.rotation_euler.y=-.85
    updated_snacks(p)
    obj=empty("gift")
    block("Gift box",(0,0,.19),(.65,.58,.38),p["red"],.065,obj)
    block("Gift lid",(0,0,.404),(.71,.64,.12),p["rose"],.046,obj)
    block("Gift ribbon",(0,0,.471),(.10,.65,.018),p["cream"],.006,obj)
    obj=empty("house")
    block("Ceramic house",(0,0,.16),(.37,.31,.31),p["cream"],.048,obj)
    for sign in (-1,1):
        roof=block("Roof",(sign*.10,0,.345),(.30,.40,.05),p["red"],.023,obj)
        roof.rotation_euler.y=sign*.50
    block("Door",(0,-.159,.079),(.11,.012,.17),p["gold"],.018,obj)
    paws(empty("paws"),p)
    dispenser(empty("sanitizer"),p)
    obj=empty("tree_star")
    star(obj,p["gold"])
    obj=empty("stool")
    block("Chair seat",(0,0,.31),(.50,.48,.095),p["sage"],.055,obj)
    for x in (-1,1):
        for y in (-1,1):
            block("Stool leg",(x*.17,y*.16,.145),(.071,.071,.29),p["dark"],.024,obj)
    next_patch_props(p)
    ornament_craft_props(p)
    care_scene_props(p)
    obj=empty("worktop")
    block("Solid mahogany frame",(0,0,-.15),(9.76,6.18,.55),p["dark"],.155,obj)
    for i in range(7):
        block("Bench board",(0,-2.64+.88*i,.104),(9.70,.866,.089),
              p["oak"] if i%3 else p["light"],.030,obj)
    for x,col in ((-1.93,"deep"),(1.87,"rose")):
        block("Felt work mat",(x,.05,.159),(3.67,3.75,.055),p[col],.095,obj)
        block("Felt inset",(x,.05,.189),(3.51,3.59,.022),p["sage"] if x<0 else p["copper"],.055,obj)
        for k in range(16):
            for sign in (-1,1):
                block("Stitch",(x-1.63+k*.211,.05+sign*1.77,.205),(.072,.019,.013),p["linen"],.004,obj)
    for name,color in (("mail_envelope","paper"),("mail_blue","blue"),("mail_rose","rose"),("mail_gold","gold")):
        envelope(empty(name),p,color)
    obj=empty("address_label")
    block("Address label",(0,0,.023),(.48,.26,.046),p["cream"],.022,obj)
    for i in range(3):
        block("Address ink",(-.046,-.063+i*.064,.05),(.305-.035*i,.013,.005),p["ink"],.004,obj)
    postcard_props(p)
    obj=empty("mail_tray")
    block("Tray bottom",(0,0,.059),(.93,.71,.115),p["oak"],.042,obj)
    for side in (-1,1):
        block("Tray side",(side*.43,0,.13),(.08,.69,.21),p["dark"],.026,obj)
    block("Tray back",(0,.335,.13),(.90,.08,.21),p["dark"],.026,obj)
    mitten_props(p)
    obj=empty("scarf")
    for i in range(3):
        block("Folded scarf layer",(0,0,.052+i*.067),(.72,.35,.121),p["rose"],.058,obj)
    for i in range(7):
        strand("Scarf fringe",[(-.30+i*.10,-.172,.072),(-.31+i*.10,-.254,.044)],.014,p["cream"],obj)
    obj=empty("beanie")
    blob("Beanie knit",(0,0,.201),(.27,.26,.213),p["spruce"],obj)
    taper("Beanie folded cuff",(0,0,.103),.268,.269,.14,p["sage"],obj)
    blob("Yarn pom",(0,0,.426),(.093,.093,.093),p["cream"],obj)
    obj=empty("satchel")
    block("Satchel bottom",(0,0,.08),(1.36,.76,.15),p["oak"],.067,obj)
    for sign in (-1,1):
        block("Satchel long side",(0,sign*.36,.18),(1.35,.097,.33),p["rose"],.048,obj)
        block("Satchel end",(sign*.63,0,.18),(.103,.72,.33),p["rose"],.045,obj)
    block("Brass clasp",(0,-.415,.23),(.14,.049,.105),p["gold"],.031,obj)
    for sign in (-1,1):
        for x in (-.39,.39):
            block("Strap keeper",(x,sign*.394,.22),(.13,.031,.207),p["leather"],.027,obj)
        for i in range(14):
            block("Saddle stitch",(-.56+i*.086,sign*.405,.307),(.036,.006,.014),p["linen"],.004,obj)
    strand("Satchel handle",[(-.40,.406,.20),(-.29,.53,.26),(0,.58,.29),(.29,.53,.26),(.40,.406,.20)],
           .037,p["leather"],obj)
    lantern(empty("lantern"),p)
    obj=empty("battery")
    barrel = taper("Battery case",(0,0,.095),.097,.097,.48,p["deep"],obj)
    barrel.rotation_euler.y = pi/2
    tip = taper("Battery tip",(.25,0,.095),.066,.066,.065,p["gold"],obj)
    tip.rotation_euler.y = pi/2
    save_and_export("props")


if __name__ == "__main__":
    ASSETS.mkdir(exist_ok=True)
    SOURCE.mkdir(exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    builders = {"library": library, "raccoon": raccoon, "visitor": visitor, "props": props}
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else builders
    for name in names:
        builders[name]()
