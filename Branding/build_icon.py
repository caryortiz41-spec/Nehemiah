"""Render the approved fortified-wall emblem into Windows icon sizes."""
from PIL import Image, ImageDraw
from pathlib import Path
root=Path(__file__).resolve().parent
im=Image.new("RGBA",(512,512),(0,0,0,0))
d=ImageDraw.Draw(im)
d.rounded_rectangle((8,8,504,504),radius=60,fill="#101b2a",outline="#d6ad60",width=9)
points=[(12,22),(28,22),(28,35),(42,35),(42,22),(58,22),(58,35),(72,35),(72,22),(88,22),(88,84),(12,84),(12,22)]
def line(points):
    d.line([(int(x*4.5+31),int(y*4.5+24)) for x,y in points],fill="#d6ad60",width=12,joint="curve")
line(points)
for segment in [[(12,51),(88,51)],[(12,68),(88,68)],[(36,35),(36,51)],[(64,35),(64,51)],[(26,51),(26,68)],[(74,51),(74,68)],[(50,68),(50,84)]]:
    line(segment)
im.save(root/"Logo.png")
im.save(root/"Nehemiah.ico",sizes=[(16,16),(24,24),(32,32),(48,48),(64,64),(128,128),(256,256)])
