#!/usr/bin/env python3
"""Builds JAZZ.EXE from src/ with Borland Pascal 7.01 and Turbo Assembler 3.2 in DOSBox, and checks the result.

    python3 tools/build.py                   build, then compare build/JAZZ.EXE with the SHA-256 in SHA256SUMS
    python3 tools/build.py --exe JAZZ.EXE    build, then compare it with your copy of the game's file instead: byte
                                             for byte, and routine by routine

Needs DOSBox ("dosbox", "dosbox-staging" or "dosbox-x" on the path, or its command in $DOSBOX) and Borland's five
files in toolchain/ (README.md, "Building"). build/ is emptied and made again on every run.

The routine comparison needs the capstone package and the original JAZZ.EXE of Jazz Jackrabbit 1.3 (--exe or
$JAZZ_EXE). It takes the built JAZZ.EXE apart by its map, compares every routine (the program's, its units', and
Borland's System, Crt, Dos and WinAPI as linked) and the typed constants they read with the original's, counts the
data addresses that sit at the original's, and compares the two files byte for byte. It is there to say where a
changed source stops matching. docs/MATCHING.md says what is compared and what that proves.
"""
import argparse
import hashlib
import os
import re
import shlex
import shutil
import signal
import struct
import subprocess
import sys
import time
from pathlib import Path

try:
    import capstone
    from capstone import x86_const as X
except ImportError:             # only the routine comparison needs it
    capstone = X = None

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
WORK = ROOT / "build"
TOOLS = ROOT / "toolchain"
BORLAND = ("BPC.EXE", "TASM.EXE", "RTM.EXE", "DPMI16BI.OVL", "TPP.TPL")
GAME = "JAZZ"           # the program: built, compared with the original file byte for byte, and routine by routine
# the map's modules whose routines are compared: the program and its units, then Borland's as they are linked
# (System and Crt whole, the routines of Dos and WinAPI that the game uses)
MODULES = ("Jazz", "JazzVga", "JazzTile", "SndCalls", "JazzData", "JazzSfx", "SndDrv", "JazzPlay", "Sprites", "SndCard",
           "SaveLoad", "Planet", "Keyboard", "Joystick", "VgaMode", "Cutscene", "Bonus", "Game", "Menus", "Level",
           "Actors", "System", "Crt", "Dos", "WinAPI")
BORLANDS = ("System", "Crt", "Dos", "WinAPI")       # no sources here: their private routines are listed by address
WHOLE = ("System", "Crt")    # code and tables mixed: each piece is compared whole, as code
# tables kept as code (a routine reads them through cs:), never called, so not found as routines
UNCALLED = {"Level": ("PlaneMasks", "PlaneBits"), "Bonus": ("BonusPlaneBits", "SkyRows")}


def sums():
    """SHA256SUMS as {name: hash}."""
    out = {}
    for line in (ROOT / "SHA256SUMS").read_text().splitlines():
        h, _, name = line.partition("  ")
        if name:
            out[name.strip()] = h
    return out


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def find_exe(arg):
    c = arg or os.environ.get("JAZZ_EXE")
    if not c:
        return None
    p = Path(c)
    p = p / "JAZZ.EXE" if p.is_dir() else p
    if not p.is_file():
        sys.exit(f"{p}: no such file")
    return p


# ---- the build -------------------------------------------------------------------------------------------------

def dosbox():
    """The DOSBox command: $DOSBOX (the program's path, or a command with arguments), else the first of the usual
    names on the path."""
    v = os.environ.get("DOSBOX")
    if v:
        return [v] if Path(v).is_file() else shlex.split(v, posix=os.name != "nt")
    for name in ("dosbox", "dosbox-staging", "dosbox-x"):
        if shutil.which(name):
            return [shutil.which(name)]
    sys.exit("DOSBox not found: install it, or set DOSBOX to its command")


def build(timeout, src, window):
    missing = [n for n in BORLAND if not (TOOLS / n).is_file()]
    if missing:
        sys.exit(f"toolchain/ lacks {', '.join(missing)}: see README.md, \"Building\"")
    known = sums()
    for n in BORLAND:
        if sha(TOOLS / n) != known.get(f"toolchain/{n}"):
            print(f"note: toolchain/{n} is not the file this was verified with (SHA256SUMS)")
    cmd = dosbox()
    shutil.rmtree(WORK, ignore_errors=True)
    WORK.mkdir(parents=True)
    for n in BORLAND:
        shutil.copy(TOOLS / n, WORK / n)
    for f in src.iterdir():
        if f.suffix.upper() in (".PAS", ".ASM"):
            shutil.copy(f, WORK / f.name.upper())
    asms = sorted(f.stem.upper() for f in src.iterdir() if f.suffix.upper() == ".ASM")
    steps = "".join(f"tasm {a}.ASM >{a}.ALG\n" for a in asms)
    steps += f"bpc /B /CP /GD {GAME}.PAS >{GAME}.LOG\n"
    conf = WORK / "build.conf"
    conf.write_text("[sdl]\nfullscreen=false\n[dosbox]\nmemsize=16\n[cpu]\ncycles=max\n[mixer]\nnosound=true\n"
                    f"[autoexec]\nmount c \"{WORK}\"\nc:\n{steps}exit\n")
    env = dict(os.environ)
    if not window:              # no window and no sound device: the build needs neither
        env.update(SDL_VIDEODRIVER="dummy", SDL_AUDIODRIVER="dummy")
    t = time.time()
    with (WORK / "dosbox.log").open("w") as log:
        p = subprocess.Popen(cmd + ["-conf", str(conf), "-exit"], env=env, stdout=log, stderr=subprocess.STDOUT,
                             start_new_session=os.name == "posix")
        try:
            rc = p.wait(timeout)
        except subprocess.TimeoutExpired:       # end DOSBox and anything it started
            rc = "timed out"
            if os.name == "posix":
                os.killpg(p.pid, signal.SIGKILL)
            else:
                p.kill()
            p.wait()
    print(f"DOSBox build: exit {rc}, {time.time() - t:.0f} s")
    for name in [a + ".ALG" for a in asms] + [GAME + ".LOG"]:
        log = (WORK / name).read_bytes().decode("cp850", "replace") if (WORK / name).exists() else ""
        if re.search(r"Error", log) and "Error messages:    None" not in log:
            sys.exit(f"{name}:\n{log}")
    for ext in ("EXE", "MAP"):
        if not (WORK / f"{GAME}.{ext}").exists():
            sys.exit(f"the build gave no {GAME}.{ext}: see build/{GAME}.LOG and build/dosbox.log "
                     "(--window shows DOSBox while it works)")
    name_loaders(WORK / f"{GAME}.EXE")


def name_loaders(path):
    """The one step after the compiler. Borland's stub at the head of the file starts the loaders RTM.EXE and
    DPMI16BI.OVL by name. The game ships those two files as RTM.000 and DPMI.000, and its makers changed the two
    names in the stub to match (11 bytes of the 21 the names take). The same change is made here."""
    b = path.read_bytes()
    names, shipped = b"rtm.exe\0dpmi16bi.ovl\0", b"rtm.000\0dpmi.000\0"
    at = b.find(names, 0, 0x1000)
    if at < 0:
        sys.exit(f"{path.name}: the stub's loader names were not found")
    new = b[:at] + shipped.ljust(len(names), b"\0") + b[at + len(names):]
    raw = path.with_suffix(".BPC")              # the compiler's own output, kept beside the result
    raw.write_bytes(b)
    path.write_bytes(new)
    n = sum(x != y for x, y in zip(b, new))
    print(f"{path.name}: the stub's loader names set to rtm.000 and dpmi.000, as the game ships them: {n} bytes "
          f"from file offset {at:#x}; the compiler's own output is kept as build/{raw.name}")


def hash_check():
    """Without the original: the built file's SHA-256 against the one on record."""
    path = WORK / f"{GAME}.EXE"
    want, got = sums().get(f"build/{GAME}.EXE"), sha(path)
    raw = WORK / f"{GAME}.BPC"
    if raw.exists() and sums().get(f"build/{raw.name}") != sha(raw):
        print(f"build/{raw.name}, the compiler's own output, is NOT the one on record: SHA-256 {sha(raw)}")
        return 1
    if got == want:
        print(f"build/{GAME}.EXE is the original: {path.stat().st_size:,} bytes, SHA-256 {got}")
        return 0
    print(f"build/{GAME}.EXE is NOT the original: SHA-256 {got}, expected {want}")
    print("with the original file, --exe names the routines that differ")
    return 1


# ---- NE files --------------------------------------------------------------------------------------------------

class NE:
    def __init__(self, path):
        b = Path(path).read_bytes()
        n = struct.unpack_from("<I", b, 0x3C)[0]
        assert b[n:n + 2] == b"NE"
        w = lambda o: struct.unpack_from("<H", b, n + o)[0]
        sh = w(0x32)
        self.autodata = w(0x0E)  # the data segment (DS)
        self.seg = [None]       # bytes per 1-based segment
        self.flags = [None]
        self.mem = [None]       # memory size of each segment
        self.fix = [None]       # per segment: {site offset: (atype, kind, a, b, size)}
        self.start = [None]     # where each segment is in the file, and its relocation records after it
        self.records = [None]
        self.size = len(b)
        for i in range(w(0x1C)):
            off, ln, fl, mem = struct.unpack_from("<HHHH", b, n + w(0x22) + 8 * i)
            start = off << sh
            size = ln or 65536
            data = b[start:start + size] if off else b""
            self.seg.append(data)
            self.flags.append(fl)
            self.mem.append(mem or 65536)
            self.start.append(start if off else None)
            self.records.append(2 + 8 * struct.unpack_from("<H", b, start + size)[0] if off and fl & 0x100 else 0)
            fx = {}
            if fl & 0x100 and off:
                p = start + size
                cnt = struct.unpack_from("<H", b, p)[0]
                p += 2
                for _ in range(cnt):
                    at, rt, so, t1, t2 = struct.unpack_from("<BBHHH", b, p)
                    p += 8
                    additive = rt & 4
                    kind = rt & 3
                    sz = {0: 1, 2: 2, 3: 4, 5: 2, 11: 4, 13: 6}[at]
                    if kind == 0:
                        target = ("int", t1 & 0xFF, t2)
                    elif kind == 1:
                        target = ("ord", t1, t2)
                    elif kind == 2:
                        target = ("name", t1, t2)
                    else:
                        target = ("os", t1, t2)
                    site = so
                    while True:
                        nxt = struct.unpack_from("<H", data, site)[0] if not additive and site + 2 <= len(data) else 0xFFFF
                        fx[site] = (at, target, sz)
                        if additive or nxt == 0xFFFF or nxt >= len(data):
                            break
                        site = nxt
            self.fix.append(fx)


DATA_SYMBOLS = set()     # offsets of the data segment's variables, from the map
MODULE_START = {}        # module -> where its code starts


def read_map(path):
    """-> {module: (segment, start, length)}, [(segment, offset, name)] publics of the code segments, in order."""
    text = Path(path).read_bytes().decode("cp850", "replace")
    mods, pubs = {}, []
    syms = DATA_SYMBOLS
    syms.clear()
    data = re.search(r"^\s*([0-9A-F]{4}):0000\s+[0-9A-F]{4}H\s+DATA\s+DATA", text, re.M).group(1)
    sec = None
    for line in text.splitlines():
        if "Publics by Value" in line:
            sec = "p"
        elif "Start" in line and "Class" in line:
            sec = "m"
        elif sec == "m":
            m = re.match(r"\s*([0-9A-F]{4}):([0-9A-F]{4})\s+([0-9A-F]{4})H\s+(\w+)\s+CODE", line)
            if m:
                mods[m.group(4)] = (int(m.group(1), 16), int(m.group(2), 16), int(m.group(3), 16))
        elif sec == "p":
            m = re.match(r"\s*([0-9A-F]{4}):([0-9A-F]{4})\s+(\S+)", line)
            if m and m.group(1) == data:
                syms.add(int(m.group(2), 16))
            elif m:
                pubs.append((int(m.group(1), 16), int(m.group(2), 16), m.group(3)))
    return mods, pubs


# ---- masking the references of a routine ------------------------------------------------------------------------

_md = capstone and capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
if _md:
    _md.detail = True


def word_sites(code, base):
    """Offsets in code of 16-bit values that may be addresses the linker laid out differently: the displacement of
    a memory operand (not the stack frame) and the immediate of mov, push, add and sub. -> [(offset, 'ds' | 'mem' | 'imm')]:
    'ds' is a memory operand in the data segment (no other segment named), a data address even where the bytes agree"""
    sites, seen, todo = [], set(), [0]
    while todo:     # decoded from the start and again from every branch target (past text a routine jumps over)
        i = todo.pop()
        while i < len(code) and i not in seen:
            i = _one_site(code, base, i, sites, seen, todo)
    return sorted(set(sites))


def _one_site(code, base, i, sites, seen, todo):
    seen.add(i)
    ins = next(_md.disasm(code[i:i + 15], base + i), None)
    if ins is None:
        return i + 1
    if ins.group(X.X86_GRP_JUMP) and ins.operands and ins.operands[0].type == X.X86_OP_IMM:
        if 0 <= ins.operands[0].imm - base < len(code):
            todo.append(ins.operands[0].imm - base)
    for op in ins.operands:
        if op.type == X.X86_OP_MEM and ins.disp_size == 2 and ins.disp_offset:
            if op.mem.base != X.X86_REG_BP or op.mem.index:
                # "ds": in the data segment (no other segment named), so a data address even where the bytes agree
                ds = op.mem.segment in (X.X86_REG_INVALID, X.X86_REG_DS) and op.mem.base != X.X86_REG_BP
                sites.append((i + ins.disp_offset, "ds" if ds else "mem"))
    if ins.mnemonic in ("mov", "push", "add", "sub") and ins.imm_size == 2 and ins.imm_offset:
        sites.append((i + ins.imm_offset, "imm"))
    i += ins.size
    if ins.mnemonic == "int" and 0x34 <= code[i - 1] <= 0x3C and i < len(code) - 1:
        # Borland's 8087 emulator (System's reals): int 34h-3Bh stand for D8-DF, 3Ch for one with a segment
        # override (one byte more); a ModR/M byte and its displacement follow
        i += code[i - 1] == 0x3C
        mod, rm = code[i] >> 6, code[i] & 7
        if (mod, rm) == (0, 6) or mod == 2:
            sites.append((i + 1, "mem"))
        i += 1 + (2 if (mod, rm) == (0, 6) or mod == 2 else mod == 1)
    return i


def code_end(code, base):
    """Where the routine's code ends: its first return after every branch has landed. What follows up to the next
    routine is the string constants Pascal puts in front of that one, not code of this."""
    far = i = 0
    while i < len(code):
        ins = next(_md.disasm(code[i:i + 15], base + i), None)
        if ins is None:
            break
        i += ins.size
        if ins.group(X.X86_GRP_JUMP) and ins.operands and ins.operands[0].type == X.X86_OP_IMM:
            far = max(far, ins.operands[0].imm - base)
        elif ins.mnemonic in ("ret", "retf", "iret") and i > far:
            return i
    return len(code)


def masked(code, base, fixsites):
    wild = bytearray(len(code))
    for s, sz in fixsites:
        for k in range(sz):
            if 0 <= s + k < len(code):
                wild[s + k] = 1
    words = []
    for s, kind in word_sites(code, base):
        if not any(wild[s:s + 2]):
            words.append((s, kind))
        for k in range(2):
            if s + k < len(code):
                wild[s + k] = 1
    return wild, words


def find_all(code, wild, segs):
    pat = re.compile(b"(?=" + b"".join(b"." if wild[i] else re.escape(code[i:i + 1]) for i in range(len(code))) + b")", re.S)
    return sorted((si, m.start()) for si, s in segs for m in pat.finditer(s))


def best_guess(code, wild, segs):
    """For a routine with no exact hit: the placement agreeing on most bytes, from 4-byte seeds."""
    best = (0, None)
    lit = [i for i in range(0, len(code) - 3) if not any(wild[i:i + 4])]
    seen = set()
    for si, s in segs:
        for i in lit[:40]:
            p = s.find(code[i:i + 4])
            while p >= 0:
                st = p - i
                if st >= 0 and (si, st) not in seen:
                    seen.add((si, st))
                    agree = sum(1 for j in range(len(code)) if not wild[j] and st + j < len(s) and s[st + j] == code[j])
                    if agree > best[0]:
                        best = (agree, (si, st))
                p = s.find(code[i:i + 4], p + 1)
    return best


# ---- the comparison ----------------------------------------------------------------------------------------------

def emitted_names(src, module):
    """The routine names of a unit's sources in the order the compiler emits them: Pascal bodies in source order with
    a nested routine before its parent, then the procs of each {$L} object's .ASM (outside macros)."""
    pas = src / f"{module.upper()}.PAS"
    text = pas.read_bytes().decode("cp850") if pas.exists() else ""
    names, objs = [], re.findall(r"\{\$L\s+(\w+)", text, re.I)
    text = re.sub(r"\{[^}]*\}|\(\*.*?\*\)|'[^']*'", " ", text, flags=re.S)
    text = re.split(r"(?i)\bimplementation\b", text, maxsplit=1)[-1]
    found = re.findall(r"[A-Za-z_][\w.]*|[^\s\w]", text)
    toks = [t.lower() for t in found]
    frames, kinds = [], []          # frames: [name, kinds depth at its body or None]; kinds: open begin/case/record
    i = 0
    while i < len(toks):
        t = toks[i]
        if t in ("procedure", "function") and i and toks[i - 1] not in ("=", ":") and not kinds:
            name, j, paren = found[i + 1], i + 2, 0
            while j < len(toks) and (paren or toks[j] != ";"):
                paren += (toks[j] == "(") - (toks[j] == ")")
                j += 1
            k = j + 1                   # past the directives (procedure X; near; forward;)
            while toks[k] in ("near", "far", "assembler", "interrupt", ";"):
                k += 1
            if toks[k] not in ("forward", "external"):
                frames.append([name, None])
            i = j
        elif t in ("begin", "asm") and frames and frames[-1][1] is None and not kinds:
            frames[-1][1] = 0
            names.append(frames[-1][0])
            kinds.append(t)
        elif t in ("begin", "asm", "record") or (t == "case" and (not kinds or kinds[-1] != "record")):
            kinds.append(t)
        elif t == "end" and kinds:
            kinds.pop()
            if not kinds and frames and frames[-1][1] is not None:
                frames.pop()
        i += 1
    for obj in objs:
        asm = src / f"{obj.upper()}.ASM"
        if asm.exists():
            body = re.sub(r"(?ims)^\s*\w+\s+macro\b.*?^\s*endm\b", "", asm.read_bytes().decode("cp850"))
            names += re.findall(r"(?im)^\s*(\w+)\s+proc\b", body)
    return names


def routines(workdir, ours, src):
    out = {}   # (module, name) -> (segment, start, end)
    mods, pubs = read_map(workdir / f"{GAME}.MAP")
    pubs = sorted(pubs)
    for mod, (sg, ms, ml) in mods.items():
        if mod not in MODULES:
            continue
        MODULE_START[mod] = ms
        # "@" is the unit's initialization, or the program's main block
        ps = {o: (n if n != "@" else ("main program" if mod == "Jazz" else "initialization")) for g, o, n in pubs if g == sg and ms <= o < ms + ml}
        # private routines are not in the map: the targets of near calls and of far references in the module,
        # named from the sources in the order they are emitted
        code, i, inner = ours.seg[sg], ms, set()
        while i < ms + ml:
            ins = next(_md.disasm(code[i:i + 15], i), None)
            if ins is None:
                i += 1
                continue
            if ins.mnemonic == "call" and ins.operands[0].type == X.X86_OP_IMM:
                inner.add(ins.operands[0].imm)
            i += ins.size
        inner = {o & 0xFFFF for o in inner}    # a near call may wrap round the segment (5:8D7A calls 5:0292)
        inner |= {t[2] for f in ours.fix[1:] for at, t, sz in f.values() if t[0] == "int" and t[1] == sg}
        private = sorted(o for o in inner if ms <= o < ms + ml and o not in ps)
        known = {n.lower() for n in ps.values()}
        names = [n for n in emitted_names(src, mod) if n.lower() not in known]
        names = [n for n in names if n not in UNCALLED.get(mod, ())]
        seen = {}                               # two nested routines of one unit may share a name
        for k, n in enumerate(names):
            seen[n.lower()] = seen.get(n.lower(), 0) + 1
            if seen[n.lower()] > 1:
                names[k] = f"{n}#{seen[n.lower()]}"
        if len(names) != len(private) and mod not in BORLANDS:
            print(f"note: {mod}: {len(private)} private routines found in the code, {len(names)} named in the "
                  f"source; they are listed by address")
        for k, o in enumerate(private):
            ps[o] = names[k] if len(names) == len(private) else f"@{o:04X}"
        starts = sorted(ps)
        for k, o in enumerate(starts):
            out[(mod, ps[o])] = (sg, o, starts[k + 1] if k + 1 < len(starts) else ms + ml)
    return out


class Routine:
    def __init__(self, key, seg, s, e, ne):
        self.key, self.seg, self.s = key, seg, s
        self.code = ne.seg[seg][s:e]
        end = len(self.code) if key[0] in WHOLE else code_end(self.code, s)
        self.code, self.tail = self.code[:end], self.code[end:]
        self.e, self.span_end, self.head = s + len(self.code), e, b""
        self.fix = [(o - s, t, sz, at) for o, (at, t, sz) in sorted(ne.fix[seg].items()) if s <= o < e]
        self.wild, self.words = masked(self.code, s, [(o, sz) for o, t, sz, at in self.fix])
        self.hits = []
        self.at = None          # (segment, offset) in the original
        self.problems = []

    def words_of(self, orig, seg, off):
        """[(ours, theirs, site, kind)] for the word sites."""
        return [(struct.unpack_from("<H", self.code, d)[0], struct.unpack_from("<H", orig.seg[seg], off + d)[0], d, k)
                for d, k in self.words]

    def local_problems(self, orig, hit):
        """What can be said of a placement without the others: references of the same kind, imports equal, and the
        words that differ pointing into the code at the same distance from the routine."""
        seg, off = hit
        bad = []
        for o, t, sz, at in self.fix:
            ofx = orig.fix[seg].get(off + o)
            if ofx is None or ofx[0] != at or ofx[1][0] != t[0] or ofx[2] != sz:
                bad.append(f"reference at +{o:x} is not one of the same kind in the original")
            elif t[0] != "int" and ofx[1] != t:
                bad.append(f"import at +{o:x} is {ofx[1]}, ours {t}")
        if self.head and orig.seg[seg][max(0, off - len(self.head)):off] != self.head:
            bad.append(f"the {len(self.head)} bytes in front of it (its constants) differ")
        return bad


def whole_file(og, data_seg, matched, typed, data, all_placed):
    """How much of the exe's file this check proves: the bytes of matched routines with the constants in front, of
    typed constants and the data segment's first 16 bytes (the linker's), or the whole data segment when ours is the
    same bytes and every data address our routines read is at the original's; the rest by kind, and the code not
    proved by place (but for each code segment's first word, its own number)."""
    proved = bytearray(og.size)
    whole = len(og.seg[data_seg]) if all_placed and data == og.seg[data_seg] else 16
    if og.seg[data_seg][:whole] == data[:whole]:
        proved[og.start[data_seg]:og.start[data_seg] + whole] = b"\1" * whole
    for r in matched:
        a = og.start[r.at[0]] + r.at[1]
        proved[a - len(r.head):a + len(r.code)] = b"\1" * (len(r.head) + len(r.code))
    for mine, theirs, n, same, sym in typed:
        a = og.start[data_seg] + theirs
        proved[a:a + n] = b"\1" * n
    kind = bytearray(og.size)                       # 0 padding, 1 header, 2 code, 3 data, 4 relocation records
    first = min(s for s in og.start[1:] if s)
    kind[:first] = b"\1" * first
    for i in range(1, len(og.seg)):
        if og.start[i]:
            a, n = og.start[i], len(og.seg[i])
            kind[a:a + n] = bytes([3 if i == data_seg else 2]) * n
            kind[a + n:a + n + og.records[i]] = b"\4" * og.records[i]
    left = [0] * 5
    for k, p in zip(kind, proved):
        left[k] += not p
    print(f"the whole file: {sum(proved)} of {og.size} bytes proved here; not: {left[1]} header and stub, {left[2]} code, "
          f"{left[3]} data, {left[4]} relocation records, {left[0]} padding")
    gaps = []
    for i in range(1, len(og.seg)):
        if og.start[i] and i != data_seg:
            a, o = og.start[i], 0
            while o < len(og.seg[i]):
                if proved[a + o]:
                    o += 1
                    continue
                e = o
                while e < len(og.seg[i]) and not proved[a + e]:
                    e += 1
                if (o, e) != (0, 2):
                    gaps.append(f"{i}:{o:04X}-{e - 1:04X}")
                o = e
    print("  code not proved: " + (", ".join(gaps) or "none"))


def game_file(og, exe):
    """Our JAZZ.EXE against the game's byte for byte: the bytes equal at the same place, the size, and the first
    region that differs (named as header and stub, a segment's code or data, its relocation records, or padding)."""
    path = WORK / f"{GAME}.EXE"
    if not path.exists():
        print(f"{GAME}.EXE: not built")
        return False
    b = path.read_bytes()
    a = Path(exe).read_bytes()
    if a == b:
        print(f"{GAME}.EXE is the game's JAZZ.EXE, all {len(a)} bytes")
        return True
    n = min(len(a), len(b))
    first = next((i for i in range(n) if a[i] != b[i]), n)
    end = first
    while end < n and a[end] != b[end]:
        end += 1
    where = "padding" if first >= min(x for x in og.start[1:] if x) else "header and stub"
    for i in range(1, len(og.seg)):
        st = og.start[i]
        if st and st <= first < st + len(og.seg[i]):
            where = f"segment {i} ({'data' if i == og.autodata else 'code'}) at {first - st:04X}"
        elif st and 0 <= first - st - len(og.seg[i]) < og.records[i]:
            where = f"segment {i}'s relocation records"
    same = sum(x == y for x, y in zip(a, b))
    print(f"{GAME}.EXE: {len(b)} bytes, the game's {len(a)}; {same} equal in place; the first difference at file "
          f"offset {first:#x} ({where}), {end - first} bytes long: ours {b[first:first + 8].hex(' ')}, "
          f"the original's {a[first:first + 8].hex(' ')}")
    ne, segs = NE(path), []
    for i in range(1, max(len(og.seg), len(ne.seg))):
        x, y = (og.seg[i] if i < len(og.seg) else None), (ne.seg[i] if i < len(ne.seg) else None)
        if x == y:
            segs.append(f"{i} same")
        elif x is None or y is None:
            segs.append(f"{i} {'ours only' if x is None else 'missing'}")
        else:
            d = next((k for k in range(min(len(x), len(y))) if x[k] != y[k]), min(len(x), len(y)))
            segs.append(f"{i} from {d:04X}" + (f" ({len(y):#x} long, theirs {len(x):#x})" if len(x) != len(y) else ""))
    print("  segments (where they differ first): " + ", ".join(segs))
    # the main block's far calls (the units' initializations, then the game), ours named by our map's modules
    mods = [(int(m[1], 16), int(m[2], 16), int(m[3], 16), m[4]) for m in
            re.finditer(r"^ ([0-9A-F]{4}):([0-9A-F]{4}) +([0-9A-F]+)H +(\w+) +CODE", (WORK / f"{GAME}.MAP").read_text(), re.M)]
    def calls(n):
        return [t[1:] for site, (at, t, sz) in sorted(n.fix[1].items()) if site < 0x53 and t[0] == "int"]
    def unit(g, o):
        return next((f"{m}+{o - s0:X}" for sg, s0, ln, m in mods if sg == g and s0 <= o < s0 + ln), f"{g}:{o:04X}")
    print("  main block's far calls, original: " + " ".join(f"{g}:{o:04X}" for g, o in calls(og)))
    print("  main block's far calls, ours:     " + " ".join(unit(g, o) for g, o in calls(ne)))
    return False


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--exe", help="the original JAZZ.EXE (or its folder): compare every routine with it")
    ap.add_argument("--src", default=str(SRC), help="the sources to build (default src/)")
    ap.add_argument("--no-build", action="store_true", help="compare the last build in build/")
    ap.add_argument("--timeout", type=int, default=300, help="DOSBox's limit in seconds")
    ap.add_argument("--window", action="store_true", help="let DOSBox open its window")
    a = ap.parse_args()
    exe = find_exe(a.exe)
    if exe and not capstone:
        sys.exit("the routine comparison needs the capstone package: python3 -m pip install capstone")
    if not a.no_build:
        build(a.timeout, Path(a.src), a.window)
    elif not (WORK / f"{GAME}.EXE").is_file():
        sys.exit("nothing built yet: run without --no-build")
    if not exe:
        return hash_check()
    og = NE(exe)
    segs = [(i, og.seg[i]) for i in range(1, len(og.seg)) if not (og.flags[i] & 1)]
    data_seg = og.autodata
    ours = NE(WORK / f"{GAME}.EXE")
    R = {}
    for key, (sg, s, e) in sorted(routines(WORK, ours, Path(a.src)).items(), key=lambda kv: kv[1][:2]):
        r = Routine(key, sg, s, e, ours)
        r.hits = [h for h in find_all(r.code, r.wild, segs)]
        R[key] = r
    order = list(R.values())
    # what lies between one routine's code and the next routine is the next one's string constants; in front of a
    # module's first routine, what the module holds before it (MASI's text and variables)
    for r, q in zip([None] + order, order):
        if r and (q.seg, q.s) == (r.seg, r.span_end):
            q.head = r.tail
        elif q.s > MODULE_START.get(q.key[0], q.s):
            q.head = ours.seg[q.seg][MODULE_START[q.key[0]]:q.s]

    # placement: a single hit; else the hit that follows the module's previous routine, source order being kept
    def settle(r):
        good = [h for h in r.hits if not r.local_problems(og, h)]
        return good or r.hits
    for r in order:
        c = settle(r)
        if len(c) == 1:
            r.at = c[0]
    for _ in range(3):
        for k, r in enumerate(order):
            if r.at or len(r.hits) < 2:
                continue
            c = settle(r)
            q = next((q for q in reversed(order[:k]) if q.key[0] == r.key[0] and q.at), None)
            prev = q and (q.at[0], q.at[1] + len(q.code))      # where the previous one's code ends
            nxt = next((q.at for q in order[k + 1:] if q.key[0] == r.key[0] and q.at), None)
            c2 = [h for h in c if (not prev or (h[0] == prev[0] and h[1] >= prev[1]))
                  and (not nxt or (h[0] == nxt[0] and h[1] < nxt[1]))]
            if c2:
                r.at = min(c2, key=lambda h: h[1] - prev[1]) if prev else max(c2)
    by_start = {(r.seg, r.s): r for r in order}

    maps = {"int": {}, "data": {}}
    inside = []     # immediates inside a variable: (routine, site, variable, distance, original word)
    n_refs = {"far calls and pointers": 0, "imports": 0, "code addresses": 0, "data addresses": 0}

    back = {}       # the original's data address -> our one variable there
    reader = {}     # our data address -> the first routine that reads it

    def tie(mine, theirs, r, what):
        m = maps["data"]
        if m.setdefault(mine, theirs) != theirs:
            r.problems.append(f"{what}: {mine:#x} is {m[mine]:#x} elsewhere, {theirs:#x} here")
        elif back.setdefault(theirs, mine) != mine:
            r.problems.append(f"{what}: the original's {theirs:#x} is two of ours, {back[theirs]:#x} and {mine:#x}")

    for r in order:
        if not r.at:
            continue
        seg, off = r.at
        r.problems += r.local_problems(og, r.at)
        if (og.flags[seg] ^ ours.flags[r.seg]) & 0x1050:     # moveable, preload, discardable ($C)
            r.problems.append(f"its segment's flags are {og.flags[seg]:#x}, ours {ours.flags[r.seg]:#x}")
        for o, t, sz, at in r.fix:
            n_refs["imports" if t[0] != "int" else "far calls and pointers"] += 1
            ofx = og.fix[seg].get(off + o)
            if t[0] != "int" or ofx is None:
                continue
            mine, theirs = (t[1], t[2]), (ofx[1][1], ofx[1][2])
            if maps["int"].setdefault(mine, theirs) != theirs:
                r.problems.append(f"target at +{o:x} is {theirs}, elsewhere {maps['int'][mine]}")
            q = by_start.get(mine)
            if q and q.at and q.at != theirs:
                r.problems.append(f"call at +{o:x} reaches {theirs[0]}:{theirs[1]:04X}, but {q.key[1]} is at "
                                  f"{q.at[0]}:{q.at[1]:04X}")
        for mine, theirs, d, kind in r.words_of(og, seg, off):
            if mine == theirs:
                if mine < ours.mem[ours.autodata] and (kind == "ds" or mine in DATA_SYMBOLS):
                    n_refs["data addresses"] += 1
                    reader.setdefault(mine, r.key)
                    tie(mine, theirs, r, f"data address at +{d:x}")
                continue
            # a word that differs: an address of code (same distance from the routine) or of data
            if mine - r.s == theirs - off and 0 <= theirs < len(og.seg[seg]):
                n_refs["code addresses"] += 1
            elif mine < ours.mem[ours.autodata] and theirs < og.mem[data_seg] and (kind != "imm" or mine in DATA_SYMBOLS):
                n_refs["data addresses"] += 1
                reader.setdefault(mine, r.key)
                tie(mine, theirs, r, f"data address at +{d:x}")
            elif kind == "imm" and theirs < og.mem[data_seg] and any(v < mine for v in DATA_SYMBOLS):
                # inside a variable (such as @Name[1]): proved below from where the variable itself maps
                base = max(v for v in DATA_SYMBOLS if v < mine)
                inside.append((r, d, base, mine - base, theirs))
            else:
                r.problems.append(f"word at +{d:x} is {theirs:#x}, ours {mine:#x}")
    for r, d, base, k, theirs in inside:
        maps["data"].setdefault(base, theirs - k)       # a variable only ever reached inside: where it must start
        if maps["data"][base] != theirs - k:
            r.problems.append(f"word at +{d:x} is {theirs:#x}, ours {base + k:#x}")
        elif back.setdefault(theirs - k, base) != base:
            r.problems.append(f"word at +{d:x}: the original's {theirs - k:#x} is two of ours")
        else:
            n_refs["data addresses"] += 1
    # Typed constants: a variable of ours with initial values (in the data the file holds) whose address maps into
    # the original's initialized data holds the same bytes, up to the next variable or address read in either; an
    # address read inside one (a letter of a string, an entry of a table) is compared from there the same way.
    odata, tied = og.seg[data_seg], sorted(set(maps["data"].values()))
    typed, valueless = [], []
    mdata = ours.seg[ours.autodata]
    for mine, theirs in sorted(maps["data"].items()):
        sym = mine in DATA_SYMBOLS
        if theirs >= len(odata) or (mine >= len(mdata) and not sym):
            continue
        if mine >= len(mdata):
            valueless.append((theirs, mine))
            continue
        ends = DATA_SYMBOLS | set(maps["data"])
        n = min([v for v in ends if v > mine] + [len(mdata)]) - mine
        n = min(n, min([v for v in tied if v > theirs] + [len(odata)]) - theirs)
        typed.append((mine, theirs, n, mdata[mine:mine + n] == odata[theirs:theirs + n], sym))

    print(f"{'routine':34s}{'bytes':>6}  result")
    total = match = 0
    for r in order:
        n = r.e - r.s
        total += n
        name = f"{r.key[0]}.{r.key[1]}"
        if r.at and not r.problems:
            match += 1
            print(f"{name:34s}{n:6d}  MATCH   {r.at[0]}:{r.at[1]:04X}" + (f"  ({len(r.hits)} places)" if len(r.hits) > 1 else ""))
        elif r.at:
            print(f"{name:34s}{n:6d}  differ  {r.at[0]}:{r.at[1]:04X}: {r.problems[0]}")
        else:
            agree, g = best_guess(r.code, r.wild, segs)
            lit = sum(1 for w_ in r.wild if not w_)
            print(f"{name:34s}{n:6d}  differ  " + (f"best {g[0]}:{g[1]:04X}, {agree} of {lit} fixed bytes equal" if g else "nothing close"))
    ok_bytes = sum(r.e - r.s for r in order if r.at and not r.problems)
    consts = sum(len(r.head) for r in order if r.at and not r.problems)
    print(f"\n{match} of {len(order)} routines match, {ok_bytes} of {total} bytes (and {consts} bytes of constants in "
          f"front of them); references resolved: "
          + ", ".join(f"{v} {k}" for k, v in n_refs.items()))
    bad = [t for t in typed if not t[3]]
    print(f"typed constants: {sum(t[4] for t in typed if t[3])} of {sum(t[4] for t in typed)} hold the original's values "
          f"({sum(t[2] for t in typed if t[3])} bytes); {len(valueless)} original constants our routines read have no values "
          f"in ours" + (":" if valueless else ""))
    for theirs, mine in valueless:
        print(f"  original data {theirs:04X} (ours {mine:04X}), read by {'.'.join(reader[mine])}")
    at = sum(mine == theirs for mine, theirs in maps["data"].items())
    print(f"data addresses: {at} of {len(maps['data'])} at the original's address")
    for mine, theirs, n, same, sym in bad:
        print(f"  data {mine:04X}: {n} bytes differ from the original's at {theirs:04X}")
    placed = at == len(maps["data"]) and ours.mem[ours.autodata] == og.mem[data_seg]
    whole_file(og, data_seg, [r for r in order if r.at and not r.problems], [t for t in typed if t[3]],
               mdata, placed)
    same_file = game_file(og, exe)          # part of the result: our JAZZ.EXE must be the game's
    # The runtime the game ships beside the exe: Borland Pascal 7.01's own loader files, renamed.
    # They are compared when they sit beside the given JAZZ.EXE; the match of JAZZ.EXE does not depend on them.
    loaders = True
    for game, borland in (("RTM.000", "RTM.EXE"), ("DPMI.000", "DPMI16BI.OVL")):
        beside = Path(exe).parent / game
        if not beside.is_file():
            print(f"{game} is not beside {Path(exe).name}: not compared")
            continue
        same = beside.read_bytes() == (TOOLS / borland).read_bytes()
        loaders = loaders and same
        print(f"{game} {'is' if same else 'is NOT'} Borland Pascal 7.01's {borland}")
    return 0 if match == len(order) and loaders and not bad and same_file else 1


if __name__ == "__main__":
    sys.exit(main())
