#!/usr/bin/env python3
"""Check that ZXPLAY's notes keep time while files are read.

jnext's card takes no time, so "make cardwait" builds D32BASIC with a wait in
every call to esxDOS (CARDWAIT, in quarter milliseconds) and runs this on each
build. A tune of equal notes plays while pictures are loaded, and each note's
start is timed by jnext's clock, not the program's.

    cardwait.py NEX...      environment: JNEXT, as for run.py
"""
import os, shutil, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

JNEXT = os.environ.get('JNEXT', 'jnext')
FRAME = {50: 567264, 60: 481536}    # 28 MHz cycles
PROGRAM = '''10 PMODE 5,1
20 ZXPLAY "T4L8V31CV29DR"
30 FOR I=1 TO 60:NEXT
40 FOR K=1 TO 3:ZXLOAD "P":NEXT
50 FOR I=1 TO 3000:NEXT
RUN
'''
SCRIPT = '''log_target notes "%s/notes.txt"
on io_write 0x11EF do
    exit VALUE
end
on ay_write chip 1 reg 8 when VALUE > 0 do
    log to notes "${CYCLE}\\n"
end
'''
HZ60 = 'on frame 4 do\n    set nextreg[5] = nextreg[5] | 4\nend\n'


def check(job):
    nex, hz = job
    with tempfile.TemporaryDirectory() as td:
        shutil.copy(nex, os.path.join(td, 'd32.nex'))
        open(os.path.join(td, 'AUTOTYPE.TXT'), 'w').write(PROGRAM)
        open(os.path.join(td, 'P.SL2'), 'wb').write(bytes(49152))
        open(os.path.join(td, 't.jds'), 'w').write(SCRIPT % td + (HZ60 if hz == 60 else ''))
        r = subprocess.run([JNEXT, '--headless', '--no-sdcard', '--load', os.path.join(td, 'd32.nex'),
                            '--esxdos-stub-root', td, '--magic-port', '0x10EF', '--magic-port-mode', 'ascii',
                            '--script', os.path.join(td, 't.jds'),
                            '--delayed-automatic-exit-frames', '6000',
                            '--log-file', os.path.join(td, 'jnext.log')],
                           capture_output=True, text=True, errors='replace')
        times = [int(t) / FRAME[hz] for t in open(os.path.join(td, 'notes.txt')).read().split()]
    gaps = [b - a for a, b in zip(times, times[1:])]
    drift = (times[-1] - times[0]) / (8 * len(gaps)) - 1 if gaps else 9
    # 8 frames a note; one may be late by a frame and what a call takes
    ok = r.returncode == 0 and 'ERROR' not in r.stderr and abs(drift) < .04 and max(gaps) < 11
    return ok, '%s %s, %d Hz: %d notes, longest %.2f frames, shortest %.2f, tempo %+.1f%%' % (
        'PASS' if ok else 'FAIL', os.path.basename(nex), hz, len(times), max(gaps or [0]), min(gaps or [0]),
        -100 * drift)


with ThreadPoolExecutor(4) as pool:
    results = list(pool.map(check, [(n, hz) for n in sys.argv[1:] for hz in (50, 60)]))
for ok, line in results:
    print(line)
sys.exit(not all(ok for ok, _ in results))
