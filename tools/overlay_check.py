#!/usr/bin/env python3
"""Check that overlay code can't reach the core's code in slot 1.

An overlay page is mapped into slot 1 ($2000-$3FFF) over the second half
of the core, so nothing it calls, directly or through other routines, may
run core code there (see src/rt_overlay.asm). This follows every call, jump
and fall-through from the overlay's code in a listing and reports any path
into $2000-$3FFF outside the overlay itself, and any jump through a register
(which it can't follow).

    tools/overlay_check.py build/d32basic.lst [--allow LABEL ...]

LABEL names a routine whose path into slot 1 is known not to be taken
(e.g. CHROUT's disk-file branch, which the settings screen never uses
because it sets DEVNUM to 0). Exit status 1 if anything is found.
"""
import argparse, re, sys

COND_CALL = {0xC4, 0xCC, 0xD4, 0xDC, 0xE4, 0xEC, 0xF4, 0xFC}
COND_JP = {0xC2, 0xCA, 0xD2, 0xDA, 0xE2, 0xEA, 0xF2, 0xFA}
LINE = re.compile(r'\s*\d+\+*\s*([0-9A-F]{4})\s((?:[0-9A-F]{2} ){1,4})\s*(.*)$')
LABEL = re.compile(r'\s*\d+\+*\s*([0-9A-F]{4})\s(?:[0-9A-F]{2} ){0,4}\s*([A-Za-z_]\w*):')
DATA = re.compile(r'^(\.?\w+:?\s+)?(db|dw|defb|defw|ds|block|defs)\b', re.I)


def parse(path):
    """Two address spaces share $2000-$3FFF: the core's slot 1 and the
    overlay. Code from files after 'Overlay pages' is the overlay."""
    core, ovl, labels = {}, {}, {}
    in_ovl = False
    for line in open(path, encoding='latin1'):
        line = line.rstrip('\n')
        if 'Overlay pages: code mapped' in line:      # main.asm's heading
            in_ovl = True
        if re.search(r'Core: RAM pages', line):
            in_ovl = False
        m = LABEL.match(line)
        if m:
            labels.setdefault(m.group(2), int(m.group(1), 16))
        m = LINE.match(line)
        if not m or line[:30].count('~'):
            continue
        a = int(m.group(1), 16)
        code = [int(x, 16) for x in m.group(2).split()]
        src = m.group(3)
        if not src.strip() or DATA.match(src.strip()):
            continue
        (ovl if in_ovl else core)[a] = (code, src.strip())
    return core, ovl, labels


def successors(a, code):
    op, n, out, end, why = code[0], len(code), [], False, None
    if op == 0xCD or op in COND_CALL:
        out.append(code[1] | code[2] << 8)
    elif op == 0xC3:
        out.append(code[1] | code[2] << 8)
        end = True
    elif op in COND_JP:
        out.append(code[1] | code[2] << 8)
    elif op in (0x18, 0x20, 0x28, 0x30, 0x38, 0x10):
        d = code[1] - 256 if code[1] > 127 else code[1]
        out.append(a + 2 + d)
        end = op == 0x18
    elif op == 0xC9 or (op == 0xED and n > 1 and code[1] in (0x4D, 0x45)):
        end = True
    elif op == 0xE9 or (op in (0xDD, 0xFD) and n > 1 and code[1] == 0xE9):
        end, why = True, 'jump through a register'
    elif op & 0xC7 == 0xC7 and op != 0xCF:     # (RST $08 is esxDOS)
        out.append(op & 0x38)
    if not end:
        out.append(a + n)
    return out, why


def route(came, node, core, ovl):
    """The calls and jumps on one way here, nearest first."""
    steps, been = [], {node}
    while node in came and came[node] not in been:
        node = came[node]
        been.add(node)
        code, src = (ovl if node[0] == 'o' else core)[node[1]]
        if code[0] in (0xCD, 0xC3) or code[0] in COND_CALL | COND_JP:
            steps.append('%04X %s' % (node[1], src.split(';')[0].strip()))
    return ''.join('\n    from ' + x for x in steps[:12])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('listing')
    ap.add_argument('--allow', nargs='*', default=[])
    args = ap.parse_args()
    core, ovl, labels = parse(args.listing)
    stop = {labels[x] for x in args.allow}
    todo = [('o', a) for a in ovl]
    seen, problems, came = set(), [], {}
    while todo:
        space, a = todo.pop()
        if (space, a) in seen:
            continue
        seen.add((space, a))
        table = ovl if space == 'o' else core
        if a not in table:
            continue
        code, src = table[a]
        out, why = successors(a, code)
        if why and space == 'c':
            problems.append('%04X %s: %s%s' % (a, src, why, route(came, (space, a), core, ovl)))
        for t in out:
            if t in stop:
                continue
            if 0x2000 <= t < 0x4000:
                if space == 'o':
                    came.setdefault(('o', t), (space, a))
                    todo.append(('o', t))
                else:
                    problems.append('%04X %s: reaches %04X in the core\'s slot 1%s'
                                    % (a, src, t, route(came, (space, a), core, ovl)))
            else:
                came.setdefault(('c', t), (space, a))
                todo.append(('c', t))
    for p in sorted(set(problems)):
        print(p)
    print('%d overlay instructions, %d reachable outside it, %d problems'
          % (len(ovl), sum(1 for s, _ in seen if s == 'c'), len(set(problems))))
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main())
