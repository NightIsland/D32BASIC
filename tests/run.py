#!/usr/bin/env python3
"""D32BASIC test harness.

Each tests/cases/NAME.bas is typed at the keyboard, exactly as written, on
two machines, and what BASIC prints is compared:

  * the real Dragon BASIC ROM, run by tools/oracle/dragon_oracle, gives the
    expected output, stored in tests/expected/NAME.txt;
  * our .NEX (TESTMODE build) runs headless in jnext, reads the same keys
    from AUTOTYPE.TXT and writes everything it prints to a debug port.

Cases under tests/dos/ test the DragonDOS BASIC extras: their expected
output comes from the Dragon ROM with the DragonDOS cartridge ROM (D32_DOS)
plugged in, and is stored in tests/expected/ like the others.

Cases under tests/next/ test what the Dragon ROM has no part in (disk
files, Next hardware). Their expected output, tests/next/NAME.txt, is
written by hand or checked by hand after "run.py --bless NAME". Files in
tests/next/files/ and programs/ are put beside the .NEX for every run, as
the SD card.

Cases under tests/pictures/ are next cases that also check a picture. Each
time graphics leave the screen, the TESTMODE build writes to SHOT_PORT and
jnext saves a screenshot; the last one must match tests/pictures/NAME.png
pixel for pixel (and the printed output NAME.txt). "--bless" stores both.

A NAME.jds beside a next or picture case is added to jnext's script: it
presses keys and joysticks and moves the mouse, when the case prints the
characters it waits for. "@SHOT@" in it is the file for the picture case's
screenshot, to take one of text.

A NAME.dac beside a next case names a .WAV file (8 bits, mono) that the case
plays first: every sample of it must reach the DAC, in order.

A NAME.card beside a next case gives it a bad SD card: "readonly", or "full N"
for one with no room for a file longer than N bytes.

Commands:
  run.py                 run every case against the .NEX (default)
  run.py CASE...         run only the named cases
  run.py --expected      regenerate tests/expected/ from the oracle ROM
  run.py --bless NAME... store our output as the expected output of next cases
  run.py --plumbing      check the harness itself (types and runs a one-line program)

Environment: JNEXT (jnext binary), D32_ROM (oracle ROM image), D32_DOS
             (DragonDOS cartridge ROM, only to regenerate tests/dos/),
             ORACLE (dragon_oracle binary). Defaults live under build/.
             D32_NEX: the .NEX to test, if not build/d32basic-test.nex.
             JNEXT_ARGS: more options for jnext, such as
             --experimental-core-30303 to run with the zxnDDMA.
"""
import csv, difflib, glob, os, re, resource, shutil, signal, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CASES = os.path.join(ROOT, 'tests', 'cases')
EXPECTED = os.path.join(ROOT, 'tests', 'expected')
NEXT = os.path.join(ROOT, 'tests', 'next')
DOS = os.path.join(ROOT, 'tests', 'dos')
FILES = os.path.join(NEXT, 'files')
PROGRAMS = os.path.join(ROOT, 'programs')
PICS = os.path.join(ROOT, 'tests', 'pictures')
FAILED_PICS = os.path.join(ROOT, 'build', 'pictures')
NEX = os.path.abspath(os.environ.get('D32_NEX', os.path.join(ROOT, 'build', 'd32basic-test.nex')))
JNEXT = os.environ.get('JNEXT', 'jnext')
ORACLE = os.environ.get('ORACLE', os.path.join(ROOT, 'build', 'oracle', 'dragon_oracle'))
ROM = os.environ.get('D32_ROM', os.path.join(ROOT, 'build', 'oracle', 'd32.rom'))
DOSROM = os.environ.get('D32_DOS', os.path.join(ROOT, 'build', 'oracle', 'ddos10.rom'))
DBG_PORT, EXIT_PORT, SHOT_PORT = '0x10EF', '0x11EF', '0x12EF'
FRAMES = os.environ.get('D32_FRAMES', '30000')   # 10 minutes of emulated time


def normalise(text):
    return text.replace('\r\n', '\n').replace('\r', '\n')


def run_nex(case_path, picture=False):
    """Run a case: (exit code, output), plus the last screenshot's PNG
    bytes (or None) if picture is set."""
    with tempfile.TemporaryDirectory() as td:
        shutil.copy(NEX, td)
        shutil.copy(case_path, os.path.join(td, 'AUTOTYPE.TXT'))
        for f in glob.glob(os.path.join(FILES, '*')):
            shutil.copy(f, td)
        for f in glob.glob(os.path.join(PROGRAMS, '*.BAS')):
            shutil.copy(f, td)
        with open(os.path.join(td, 'exit.jds'), 'w') as f:
            f.write('on io_write %s do\n    exit VALUE\nend\n' % EXIT_PORT)
            if picture:
                f.write('on io_write %s do\n    screenshot "%s"\nend\n'
                        % (SHOT_PORT, os.path.join(td, 'shot.png')))
            extra = os.path.splitext(case_path)[0] + '.jds'
            if os.path.exists(extra):
                f.write(open(extra).read().replace('@SHOT@', os.path.join(td, 'shot.png')))
        cmd = [JNEXT, '--headless', '--no-sdcard',
               '--load', os.path.join(td, os.path.basename(NEX)),
               '--esxdos-stub-root', td, '--esxdos-stub-writable',
               '--magic-port', DBG_PORT, '--magic-port-mode', 'ascii',
               '--script', os.path.join(td, 'exit.jds'),
               '--delayed-automatic-exit-frames', FRAMES,
               '--log-file', os.path.join(td, 'jnext.log')] + os.environ.get('JNEXT_ARGS', '').split()
        dac = os.path.splitext(case_path)[0] + '.dac'
        trace = os.path.join(td, 'dac.csv')
        limit = None                    # NAME.card: "readonly", or "full N" for a
        card = os.path.splitext(case_path)[0] + '.card'     # card with no room for
        if os.path.exists(card):                            # a file past N bytes
            word = open(card).read().split()
            if word[0] == 'readonly':
                cmd.remove('--esxdos-stub-writable')
            else:
                n = int(word[1])

                def limit():
                    signal.signal(signal.SIGXFSZ, signal.SIG_IGN)
                    resource.setrlimit(resource.RLIMIT_FSIZE, (n, n))
        if os.path.exists(dac):
            cmd += ['--dac-trace', trace]
        r = subprocess.run(cmd, capture_output=True, text=True, errors='replace', timeout=600,
                           preexec_fn=limit)
        if not picture:
            out = normalise(r.stderr)
            if os.path.exists(dac):
                out += dac_check(trace, os.path.join(td, open(dac).read().strip()))
            return r.returncode, out
        shot = os.path.join(td, 'shot.png')
        png = open(shot, 'rb').read() if os.path.exists(shot) else None
        return r.returncode, normalise(r.stderr), png


def dac_check(trace, wav):
    """One line to say whether the sound in the file starts what went to the DAC."""
    data = open(wav, 'rb').read()
    data = data[data.index(b'data') + 8:]
    with open(trace) as f:
        got = bytes(int(r['value']) for r in csv.DictReader(f) if r['channel'] == '0')
    n = next((i for i, (a, b) in enumerate(zip(got, data)) if a != b), min(len(got), len(data)))
    return 'DAC: every sample\n' if n == len(data) else 'DAC: wrong after %d of %d samples\n' % (n, len(data))


def pixels(png):
    """The size and RGB pixels of PNG bytes, for comparing pictures."""
    import io
    from PIL import Image
    im = Image.open(io.BytesIO(png)).convert('RGB')
    return im.size, im.tobytes()


def run_oracle(case_path):
    cmd = [ORACLE, ROM, case_path, "--max-cycles", "20000000000"]
    if os.path.dirname(case_path) == DOS:
        cmd += ["--cart", DOSROM]
    r = subprocess.run(cmd, capture_output=True, text=True, errors='replace', timeout=600)
    if r.returncode:
        sys.exit('oracle failed on %s: %s' % (case_path, r.stderr))
    out = normalise(r.stdout)
    if os.path.dirname(case_path) == DOS:
        # DragonDOS always starts a new line before an error message, so
        # it leaves a blank line where the Dragon ROM (and D32BASIC) does
        # not. Drop it, keeping only DragonDOS's own behaviour under test.
        out = re.sub(r'\n\n(\?[A-Z/][A-Z0-9] ERROR)', r'\n\1', out)
    return out


def expected_path(case):
    name = os.path.splitext(os.path.basename(case))[0]
    if os.path.dirname(case) in (NEXT, PICS):
        return os.path.join(os.path.dirname(case), name + '.txt')
    return os.path.join(EXPECTED, name + '.txt')


def cases(names, oracle_only=False):
    all_cases = sorted(glob.glob(os.path.join(CASES, '*.bas')))
    all_cases += sorted(glob.glob(os.path.join(DOS, '*.bas')))
    if not oracle_only:
        all_cases += sorted(glob.glob(os.path.join(NEXT, '*.bas')))
        all_cases += sorted(glob.glob(os.path.join(PICS, '*.bas')))
    if not names:
        return all_cases
    return [c for c in all_cases if any(os.path.basename(c).startswith(n) for n in names)]


def main(argv):
    if '--expected' in argv:
        os.makedirs(EXPECTED, exist_ok=True)
        for c in cases([a for a in argv if not a.startswith('--')], oracle_only=True):
            out = run_oracle(c)
            name = os.path.splitext(os.path.basename(c))[0]
            open(os.path.join(EXPECTED, name + '.txt'), 'w').write(out)
            print('expected', name)
        return 0
    if '--bless' in argv:
        for c in cases([a for a in argv if not a.startswith('--')]):
            if os.path.dirname(c) == NEXT:
                rc, out = run_nex(c)
            elif os.path.dirname(c) == PICS:
                rc, out, png = run_nex(c, picture=True)
                if png is None:
                    print('no picture from', os.path.basename(c))
                    continue
                open(os.path.splitext(c)[0] + '.png', 'wb').write(png)
            else:
                continue
            open(expected_path(c), 'w').write(out)
            print('blessed', os.path.basename(c), '(exit %d)' % rc)
        return 0
    if '--plumbing' in argv:
        with tempfile.NamedTemporaryFile('w', suffix='.bas', delete=False) as f:
            f.write('10 PRINT "PLUMBING"\nRUN\n')
        rc, out = run_nex(f.name)
        os.unlink(f.name)
        ok = rc == 0 and out == '10 PRINT "PLUMBING"\nRUN\nPLUMBING\nOK\n'
        print('plumbing', 'PASS' if ok else 'FAIL (rc=%d, output %r)' % (rc, out))
        return 0 if ok else 1
    failed = []
    for c in cases(argv):
        name = os.path.splitext(os.path.basename(c))[0]
        want = open(expected_path(c)).read()
        picok = True
        if os.path.dirname(c) == PICS:
            rc, got, png = run_nex(c, picture=True)
            picok = png is not None and \
                pixels(png) == pixels(open(os.path.splitext(c)[0] + '.png', 'rb').read())
            if not picok and png is not None:
                os.makedirs(FAILED_PICS, exist_ok=True)
                open(os.path.join(FAILED_PICS, name + '.png'), 'wb').write(png)
        else:
            rc, got = run_nex(c)
        if rc == 0 and got == want and picok:
            print('PASS', name)
        elif rc == 0 and got == want:
            failed.append(name)
            print('FAIL', name, '(picture differs: build/pictures/%s.png)' % name
                  if png else '(no picture)')
        else:
            failed.append(name)
            print('FAIL', name, '(exit %d)' % rc if rc else '')
            for l in list(difflib.unified_diff(want.split('\n'), got.split('\n'), 'dragon', 'd32basic', lineterm=''))[:30]:
                print('    ' + l)
    print('%d passed, %d failed' % (len(cases(argv)) - len(failed), len(failed)))
    return 1 if failed else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
