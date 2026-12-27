#!/usr/bin/env python3
"""Runs the COBOL test program and the three example programs against the mock of the API: python3 tests/run.py

Starts tests/mock_server.py, runs bin/testexp, then EXPLIST, EXPREAD and EXPSRCH as batch steps with their reports on
DD EXPRPT (DD_EXPRPT, GnuCOBOL's file name mapping) in tests/out/, and checks return codes and reports. PASS or FAIL
per step; exit 1 when one failed.

SPDX-FileCopyrightText: 2026 7x (se7enx.com), Exponential Foundation and 7x
SPDX-License-Identifier: MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
"""
import json
import os
import pathlib
import re
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "tests" / "out"
failures = []


def program(name):
    for candidate in (ROOT / "bin" / name, ROOT / "bin" / (name + ".exe")):
        if candidate.exists():
            return str(candidate)
    raise SystemExit(f"FAIL bin/{name} is not built (make)")


def run(name, env, report=None):
    full = dict(os.environ, **env)
    if report:
        full["DD_EXPRPT"] = str(report)
    result = subprocess.run([program(name)], env=full, capture_output=True, text=True, timeout=120)
    sys.stdout.write(result.stdout)
    sys.stderr.write(result.stderr)
    return result.returncode


def check(condition, what):
    print(("PASS " if condition else "FAIL ") + what, flush=True)
    if not condition:
        failures.append(what)


def main():
    OUT.mkdir(exist_ok=True)
    port_file = OUT / "mock-port.txt"
    if port_file.exists():
        port_file.unlink()
    log = open(OUT / "mock.log", "w")
    mock = subprocess.Popen([sys.executable, str(ROOT / "tests" / "mock_server.py"), str(port_file)],
                            stdout=log, stderr=subprocess.STDOUT)
    try:
        for _ in range(100):
            if port_file.exists() and port_file.read_text().strip():
                break
            time.sleep(0.2)
        url = f"http://127.0.0.1:{port_file.read_text().strip()}"
        base = {"EXP_URL": url}

        schema = json.loads((ROOT / "schema" / "SOURCE.json").read_text())["schemaHash"]
        check(run("testexp", dict(base, EXP_TEST_SCHEMA=schema)) == 0, "TESTEXP")

        report = OUT / "list.rpt"
        rc = run("EXPLIST", dict(base, EXP_API_KEY="expk_test", EXP_LOCATION="2"), report)
        text = report.read_text(encoding="latin-1") if report.exists() else ""
        check(rc == 0 and re.search(r"TOTAL\s+4 ITEMS,\s+2 PAGES,\s+RC\s+0", text) is not None
              and re.search(r"^\s+57\s+59 article\s+2026-12-04T10:00:00\+00:00 Hello", text, re.M) is not None,
              f"EXPLIST rc {rc}, report {report.name}")

        report = OUT / "read.rpt"
        rc = run("EXPREAD", dict(base, EXP_CONTENT_ID="58"), report)
        # Bytes as they are: a line of 100 bytes may end inside a UTF-8 character that the next line completes.
        lines = report.read_text(encoding="latin-1").splitlines() if report.exists() else []
        body = []
        inside = False
        for line in lines:
            if line.startswith("FIELD "):
                inside = line.split()[1] == "body"
            elif inside:
                body.append(line[4:])
        whole = json.loads((ROOT / "tests" / "fixtures" / "content-long.json").read_text(encoding="utf-8"))["fields"]["body"]["text"].encode("utf-8").decode("latin-1")
        squeeze = lambda s: re.sub(r"\s+", "", s)
        got, want = squeeze("".join(body)), squeeze(whole)
        if got != want:
            at = next((i for i, (a, b) in enumerate(zip(got, want)) if a != b), min(len(got), len(want)))
            print(f"report body {len(got)} bytes, text {len(want)} bytes, first difference at {at}:")
            print(f"  report: {got[max(0, at - 40):at + 40]!r}")
            print(f"  text:   {want[max(0, at - 40):at + 40]!r}")
        check(rc == 4 and got == want, f"EXPREAD rc {rc}: the whole rich text through EXPCFTXT ({len(body)} lines)")

        report = OUT / "missing.rpt"
        rc = run("EXPREAD", dict(base, EXP_CONTENT_ID="999"), report)
        text = report.read_text(encoding="latin-1") if report.exists() else ""
        check(rc == 8 and text.startswith("ERROR"), f"EXPREAD of a missing content: rc {rc}")

        rc = run("EXPREAD", {"EXP_URL": url})
        check(rc == 16, f"EXPREAD without EXP_CONTENT_ID: rc {rc}")

        report = OUT / "search.rpt"
        rc = run("EXPSRCH", dict(base, EXP_QUERY="hello world", EXP_PARENT="2", EXP_LIMIT="5"), report)
        text = report.read_text(encoding="latin-1") if report.exists() else ""
        check(rc == 0 and re.search(r"SHOWN\s+2 OF\s+42", text) is not None and "Second" in text, f"EXPSRCH rc {rc}")
    finally:
        mock.terminate()
        mock.wait()
        log.close()
    if failures:
        print("mock log:\n" + (OUT / "mock.log").read_text())
        print(f"FAIL {len(failures)} step(s): {', '.join(failures)}")
        sys.exit(1)
    print("PASS the test program and the examples")


if __name__ == "__main__":
    main()
