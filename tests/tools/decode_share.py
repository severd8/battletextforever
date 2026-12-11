#!/usr/bin/env python3
"""Unpack /btf share strings ("!BattleText:1!" ... "!End:BattleText:1!") into the recorded lines.

    python3 tests/tools/decode_share.py <file> [<file> ...] [-o outdir]
    python3 tests/tools/decode_share.py --issue 123 [-o outdir]

A file can be anything that holds a share: a saved GitHub issue, a text file, a paste (- reads
stdin). --issue fetches the issue's text with the gh command line tool. Each share found is written
as share-<n>.txt (or share-issue<N>-<n>.txt) in outdir (default: the current folder): the header
lines ("# ...") and then the recorded lines, exactly as /btf copy shows them, so the file can be
replayed like tests/real_fight*.txt (leave the "#" lines out of a replay). Without -o and with one
share, the lines are printed instead.

The game packs with C_EncodingUtil.CompressString(text, Enum.CompressionMethod.Zlib) and
EncodeBase64. zlib's checksum catches a share that was cut short when copied.

The lines hold names of the players and mobs near the sharer: don't commit a share as it is.
"""
import base64
import json
import os
import re
import subprocess
import sys
import zlib

SHARE = re.compile(r"!BattleText:(\d+)!(.*?)!End:BattleText:\1!", re.S)


def unpack(body):
    """Each share in body: (version, text) or (version, None, why)."""
    found = []
    for m in SHARE.finditer(body):
        version, data = int(m.group(1)), re.sub(r"[^A-Za-z0-9+/=]", "", m.group(2))
        try:
            packed = base64.b64decode(data + "=" * (-len(data) % 4))
        except Exception as e:  # noqa: BLE001
            found.append((version, None, "not base64: %s" % e))
            continue
        text = None
        for wbits in (15, -15, 31):  # zlib, then raw deflate and gzip (in case a game sends those)
            try:
                text = zlib.decompress(packed, wbits).decode("utf-8", "replace")
                break
            except zlib.error:
                pass
        if text is None:
            found.append((version, None, "couldn't unpack (cut short when copied?)"))
        else:
            found.append((version, text))
    return found


def issue_body(number):
    out = subprocess.run(["gh", "api", "repos/severd8/battletextforever/issues/%d" % number],
                         check=True, capture_output=True, text=True).stdout
    return json.loads(out).get("body") or ""


def main(argv):
    outdir, sources, issue = None, [], None
    i = 0
    while i < len(argv):
        a = argv[i]
        if a == "-o":
            outdir = argv[i + 1]
            i += 1
        elif a == "--issue":
            issue = int(argv[i + 1])
            i += 1
        else:
            sources.append(a)
        i += 1
    bodies = []
    if issue is not None:
        bodies.append(("issue%d" % issue, issue_body(issue)))
    for s in sources:
        bodies.append((None, sys.stdin.read() if s == "-" else open(s, encoding="utf-8", errors="replace").read()))
    if not bodies:
        print(__doc__)
        return 2
    shares = []
    for tag, body in bodies:
        for f in unpack(body):
            shares.append((tag, f))
    if not shares:
        print("no !BattleText:n! ... !End:BattleText:n! found", file=sys.stderr)
        return 1
    bad = 0
    if outdir is None and len(shares) == 1 and shares[0][1][1] is not None:
        sys.stdout.write(shares[0][1][1])
        return 0
    os.makedirs(outdir or ".", exist_ok=True)
    for n, (tag, f) in enumerate(shares, 1):
        if f[1] is None:
            bad += 1
            print("share %d (version %d): %s" % (n, f[0], f[2]), file=sys.stderr)
            continue
        name = os.path.join(outdir or ".", "share-%s%d.txt" % ((tag + "-") if tag else "", n))
        with open(name, "w", encoding="utf-8") as out:
            out.write(f[1])
        lines = f[1].count("\n")
        print("%s: %d lines (version %d)" % (name, lines, f[0]))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
