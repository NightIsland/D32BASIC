#!/usr/bin/env python3
"""Check that code only uses what is mapped where it runs.

Slot 3 ($6000-$7FFF) holds one of several code pages (see src/rt_page.asm).
Code in one page, or in the memory that is always mapped, must not call,
jump to or point at anything in another code page: it has to go through FAR
or FARJP. This reads a listing, notes which page each label is defined in,
and reports every call, jump or load that names a label in a page that
isn't mapped there.

    tools/page_check.py build/d32basic.lst

Exit status 1 if anything is found.
"""
import re, sys

LINE = re.compile(r'^\s*\d+\+*\s*([0-9A-F]{4})(.*)$')
REGION = re.compile(r'MMU\s+3\s*,\s*(PG_\w+)')
LABEL = re.compile(r'^([A-Za-z_]\w*)(:|\s+(?:ds|db|dw)\b)')
USES = re.compile(r'^(call|jp|jr|djnz|ld)\b(.*)$', re.I)
NAME = re.compile(r'(?<![\w.$])[A-Za-z_]\w*')

# The frame interrupt maps MUPLAY's page itself, in slot 1 (rt_sndint.asm).
ISR = {('muplay', 'call muplay')}


def source(line):
    """The source text of a listing line: what follows the code bytes.
    None for a line the assembler skipped."""
    rest = LINE.match(line).group(2)
    if rest.startswith('~'):
        return None
    rest = rest[1:13] if len(rest) < 14 else rest
    text = re.sub(r'^\s*(?:[0-9A-F]{2} ){0,4}(?:\.\.\.)?', '', rest)
    return text.lstrip('>').split(';')[0].strip()


def main():
    lines = []
    region = None                       # None: always mapped
    for raw in open(sys.argv[1], encoding='latin1'):
        raw = raw.rstrip('\n')
        if not LINE.match(raw):
            continue
        src = source(raw)
        if not src:
            continue
        m = REGION.match(src)
        if m:
            region = m.group(1)
        elif src.startswith('MMU'):
            region = None
        lines.append((region, LINE.match(raw).group(1), src))
    home = {}
    for region, _, src in lines:
        m = LABEL.match(src)
        if m and region:
            home[m.group(1)] = region
    if not home:
        sys.exit('page_check: no code pages found in the listing')
    bad = set()
    for region, addr, src in lines:
        m = LABEL.match(src)
        body = src[m.end():].strip() if m and m.group(2) == ':' else src
        body = re.sub(r'^\.\w+:?\s*', '', body)
        m = USES.match(body)
        if not m:
            continue
        for name in NAME.findall(re.sub(r"'.'", '', m.group(2))):
            if name in home and home[name] != region \
                    and (name, body) not in ISR:
                bad.add('%s:%s %s (%s is in %s)' % (region or 'always', addr, body, name, home[name]))
    for b in sorted(bad):
        print(b)
    print('%d labels in code pages, %d problems' % (len(home), len(bad)))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
