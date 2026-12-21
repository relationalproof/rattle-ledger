#!/usr/bin/env python3
# Rebuild logic/calltable/src the way Rattle's Bazel rule
# rattle/logic/linux/table/call_table.bzl builds the RattleCallTable library:
# copy the x86-model files listed in model.lock (checking their sha256), drop a
# leading license comment, and rename module paths X86./X86User. to RattleCallTable.
import hashlib, os, sys

model, lock, out = sys.argv[1], sys.argv[2], sys.argv[3]

def without_license(t):
    if t.startswith("-- Copyright "):
        lines = t.split("\n")
        for i, l in enumerate(lines):
            if l.startswith("-- SPDX-License-Identifier: ") or l.startswith("-- Modified by "):
                return "\n".join(lines[i + 1:])
            if not l.startswith("--"):
                break
    return t

def renamed(text):
    for theirs in ["X86", "X86User"]:
        parts = text.split(theirs + ".")
        res = [parts[0]]
        for before, after in zip(parts, parts[1:]):
            is_path = after[:1].isupper() and not (before[-1:].isalnum() or before.endswith("_"))
            res.append(("RattleCallTable" if is_path else theirs) + "." + after)
        text = "".join(res)
    return text

def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(text)

children = {}
for line in open(lock).read().splitlines():
    if not line.strip():
        continue
    s, _, p = line.partition("  ")
    body = without_license(open(os.path.join(model, p)).read())
    if hashlib.sha256(body.encode()).hexdigest() != s:
        sys.exit("x86-model file differs from model.lock: " + p)
    module = p.split("/", 3)[3]
    write(os.path.join(out, module), renamed(body))
    parent = out
    for part in module[: -len(".antt")].split("/"):
        children.setdefault(parent, {})["pub mod %s\n" % part] = None
        parent = os.path.join(parent, part)
for parent, lines in children.items():
    if not os.path.exists(parent + ".antt"):
        write(os.path.join(parent, "Lib.antt"), "".join(lines.keys()))
