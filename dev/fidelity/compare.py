#!/usr/bin/env python3
"""Compare word positions in a rendered PDF against an official template PDF.

Usage: compare.py OURS.pdf OFFICIAL.pdf [--tolerance PT] [--pages N] [--verbose]

Words are matched in reading order; for every matched word the script reports
how far (in points) its top-left corner is from the same word in the official
PDF. Exit status is 1 if any matched word on the compared pages is further away
than the tolerance, or if the two PDFs have different page counts or words.

Requires `pdftotext` (poppler-utils).
"""

import argparse
import difflib
import html
import re
import subprocess
import sys

WORD = re.compile(
    r'<word xMin="([\d.]+)" yMin="([\d.]+)" xMax="([\d.]+)" yMax="([\d.]+)">(.*?)</word>'
)


def words(pdf):
    out = subprocess.run(
        ["pdftotext", "-bbox", pdf, "-"], check=True, capture_output=True, text=True
    ).stdout
    pages = []
    for page in out.split("<page ")[1:]:
        pages.append(
            [
                (html.unescape(m.group(5)), float(m.group(1)), float(m.group(2)))
                for m in WORD.finditer(page)
            ]
        )
    return pages


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    parser.add_argument("ours")
    parser.add_argument("official")
    parser.add_argument("--tolerance", type=float, default=1.0)
    parser.add_argument("--pages", type=int, default=None, help="compare only the first N pages")
    parser.add_argument("--verbose", action="store_true")
    args = parser.parse_args()

    ours, official = words(args.ours), words(args.official)
    ok = True
    if len(ours) != len(official):
        print(f"page count differs: ours {len(ours)}, official {len(official)}")
        ok = False

    n_pages = min(len(ours), len(official), args.pages or 10**6)
    for p in range(n_pages):
        a, b = ours[p], official[p]
        matcher = difflib.SequenceMatcher(
            None, [w[0] for w in a], [w[0] for w in b], autojunk=False
        )
        matched, worst, worst_word, off = 0, 0.0, None, []
        for tag, i1, i2, j1, j2 in matcher.get_opcodes():
            if tag == "equal":
                for i, j in zip(range(i1, i2), range(j1, j2)):
                    matched += 1
                    dx, dy = a[i][1] - b[j][1], a[i][2] - b[j][2]
                    d = max(abs(dx), abs(dy))
                    if d > args.tolerance:
                        off.append((a[i][0], dx, dy, b[j][1], b[j][2]))
                    if d > worst:
                        worst, worst_word = d, (a[i][0], dx, dy)
            elif args.verbose:
                print(
                    f"  p{p + 1} {tag}: ours {[w[0] for w in a[i1:i2]][:8]} "
                    f"official {[w[0] for w in b[j1:j2]][:8]}"
                )
        unmatched = len(a) + len(b) - 2 * matched
        status = "ok" if not off and unmatched == 0 else "DIFFERS"
        ok = ok and status == "ok"
        print(
            f"page {p + 1}: {matched} words matched, {unmatched} unmatched, "
            f"{len(off)} beyond {args.tolerance}pt, worst {worst:.2f}pt"
            + (f" at {worst_word[0]!r} (dx {worst_word[1]:+.2f}, dy {worst_word[2]:+.2f})" if worst_word else "")
            + f" -> {status}"
        )
        if args.verbose:
            for word, dx, dy, x, y in off[:15]:
                print(f"  {word!r} at official ({x:.1f}, {y:.1f}): dx {dx:+.2f}, dy {dy:+.2f}")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
