# Enumerates EVEX encodings for genevex_tables.py: every map (1, 2, 3, 5, 6),
# pp, L'L, W, opcode, and ModRM.reg, with a register (rm = 2) or memory
# ([rax]) operand, vvvv = 0, R/X/B/R'/V' clear, and four variants of
# aaa/z/b: none, a mask, a mask with zeroing, and EVEX.b. Each line is one
# encoding in hex, followed by an immediate (0x45) and padding.
# usage: python3 genevex.py out.hex
import sys
out = open(sys.argv[1], 'w')
for mm in (1, 2, 3, 5, 6):
  for pp in range(4):
    for LL in range(3):
      for W in range(2):
        for op in range(256):
          for mod, rm in ((3, 2), (0, 0)):
            for reg in range(8):
              for aaa, z, b in ((0, 0, 0), (1, 0, 0), (1, 1, 0), (0, 0, 1)):
                p0 = 0xF0 | mm
                p1 = (W << 7) | (0xF << 3) | 4 | pp
                p2 = (z << 7) | (LL << 5) | (b << 4) | 8 | aaa
                modrm = (mod << 6) | (reg << 3) | rm
                out.write('62%02x%02x%02x%02x%02x45909090909090\n' % (p0, p1, p2, op, modrm))
