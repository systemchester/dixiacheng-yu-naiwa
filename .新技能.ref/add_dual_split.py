import os

p = 'art/fighter_frames.tres'
s = open(p, encoding='utf-8').read()

def seg(name, frames):
    cells = ',\n'.join(
        '{\n"duration": 1.0,\n"texture": SubResource("F%d")\n}' % f
        for f in frames
    )
    return '{\n"frames": [%s],\n"loop": 0,\n"name": &"%s",\n"speed": 18.0\n}' % (cells, name)

new = [
    ('dual_1', list(range(70, 77))),   # F70-76
    ('dual_2', list(range(77, 84))),   # F77-83
    ('dual_3', list(range(82, 88))),   # F82-87
    ('dual_4', list(range(88, 94))),   # F88-93
]

# 末尾 thrust 段的收尾：'}, {\n"frames"...' 之后整个 anims 数组以 '}]}' 结尾
marker = '"speed": 23.0\n}]'
assert s.count(marker) == 1, s.count(marker)
ins = '"speed": 23.0\n},\n' + ',\n'.join(seg(n, f) for n, f in new) + ']'
s = s.replace(marker, ins)
open(p, 'w', encoding='utf-8', newline='\n').write(s)
print('追加4段完成')

# 核验
import re
for n, _ in new:
    m = re.search(r'"name": &"%s"' % n, s)
    print(n, 'found' if m else 'MISSING')
