import cairocffi as cairo
from PIL import Image
S=1024
surf=cairo.ImageSurface(cairo.FORMAT_ARGB32,S,S); c=cairo.Context(surf)
def rr(x,y,w,h,r):
    import math
    c.new_sub_path()
    for cx,cy,a in ((x+w-r,y+r,-90),(x+w-r,y+h-r,0),(x+r,y+h-r,90),(x+r,y+r,180)):
        c.arc(cx,cy,r,math.radians(a),math.radians(a+90))
    c.close_path()
g=cairo.LinearGradient(0,100,0,924); g.add_color_stop_rgb(0,.42,.87,.62); g.add_color_stop_rgb(1,.03,.50,.45)
rr(100,100,824,824,186); c.set_source(g); c.fill()
# corpo batteria
c.set_line_width(38); c.set_source_rgb(1,1,1)
rr(232,357,510,310,86); c.stroke()
rr(778,457,42,110,21); c.fill()
# foglia
c.move_to(362,590); c.curve_to(350,420,500,390,625,420); c.curve_to(625,560,520,640,362,590); c.fill()
c.set_source_rgb(.10,.62,.48); c.set_line_width(17); c.set_line_cap(cairo.LINE_CAP_ROUND)
c.move_to(385,578); c.curve_to(440,530,490,495,565,465); c.stroke()
surf.write_to_png("tools/icona.png")
Image.open("tools/icona.png").save("App/AppIcon.icns")
