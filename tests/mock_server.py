#!/usr/bin/env python3
"""A mock of the content REST API for the tests: python3 tests/mock_server.py <port file>

Listens on 127.0.0.1 on a free port, writes the port to <port file> and answers the requests of tests/TESTEXP.cbl and
the example programs from tests/fixtures. A request that does not carry what a test expects gets 400 with problem
details naming what was missing, so the test fails with that name in the log (EXP-CTL-MESSAGE).

SPDX-FileCopyrightText: 2026 7x (se7enx.com), Exponential Foundation and 7x
SPDX-License-Identifier: MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
"""
import json
import pathlib
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

FIXTURES = pathlib.Path(__file__).resolve().parent / "fixtures"
BASE = "/api/content/v1"
SCHEMA = json.loads((FIXTURES.parent.parent / "schema" / "SOURCE.json").read_text())["schemaHash"]
ETAG = '"v1"'


def fixture(name):
    return (FIXTURES / name).read_bytes()


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):
        sys.stderr.write("mock: " + (fmt % args) + "\n")

    def send(self, status, body=b"", content_type="application/json", headers=None):
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("X-Exponential-Schema", SCHEMA)
        if status == 200:
            self.send_header("ETag", ETAG)
        for name, value in (headers or {}).items():
            self.send_header(name, value)
        self.end_headers()
        if body:
            self.wfile.write(body)

    def problem(self, status, code, title, detail=None, headers=None):
        body = {"type": "about:blank", "title": title, "status": status, "code": code, "detail": detail,
                "requestId": "req-mock"}
        self.send(status, json.dumps(body).encode(), "application/problem+json", headers)

    def expect(self, condition, what):
        if not condition:
            self.problem(400, "bad_request", "The mock did not get what the test sends", what)
        return condition

    def begin(self):
        """The path below the API root and the query, or None when the request is not what every call sends."""
        url = urlsplit(self.path)
        path = url.path
        query = {k: v[0] for k, v in parse_qs(url.query, keep_blank_values=True).items()}
        if not path.startswith(BASE):
            self.problem(404, "not_found", "Not found", path)
            return None, None
        agent = self.headers.get("User-Agent", "")
        if not self.expect(agent.startswith("exponentialcms-client-cobol/"), f"User-Agent: {agent}"):
            return None, None
        if not self.expect("application/json" in self.headers.get("Accept", ""), "Accept"):
            return None, None
        return path[len(BASE):], query

    def do_POST(self):
        path, query = self.begin()
        if path is None:
            return
        body = self.rfile.read(int(self.headers.get("Content-Length", "0") or "0"))
        if path == "/editorial/objects/57/drafts":
            # a JSON body, as the program wrote it in EXP-REQ-BODY
            if not self.expect(self.headers.get("Content-Type") == "application/json", "Content-Type"):
                return
            if not self.expect(json.loads(body or b"null") == {"fromVersion": 3, "language": "eng-GB"}, f"body {body!r}"):
                return
            return self.send(200, json.dumps({"objectId": 57, "version": 4, "status": "draft", "creatorId": 14,
                                              "mine": True, "created": "2026-12-17T10:00:00+00:00",
                                              "modified": "2026-12-17T10:00:00+00:00", "initialLanguage": "eng-GB",
                                              "languages": ["eng-GB"]}).encode())
        if path == "/editorial/objects/57/versions/4/publish":
            if not self.expect(body == b"", f"no body, got {body!r}"):
                return
            return self.send(200, json.dumps({"objectId": 57, "version": 4, "status": "published",
                                              "publishAt": None, "takeDownAt": None, "deferred": False}).encode())
        return self.problem(404, "not_found", "Not found", path)

    def do_GET(self):
        path, query = self.begin()
        if path is None:
            return

        if path == "/version":
            if self.headers.get("If-None-Match") == ETAG:
                self.send_response(304)
                self.send_header("ETag", ETAG)
                self.send_header("Content-Length", "0")
                self.end_headers()
                return
            return self.send(200, fixture("version.json"))
        if path == "/access/check":
            # a list, comma separated; this user may not
            if not self.expect(query == {"functions": "content/read,content/edit"}, f"query {query}"):
                return
            return self.problem(403, "forbidden", "Forbidden", "Not allowed for this user")
        if path == "/content/57":
            if not self.expect(query == {"lang": "eng-GB"}, f"query {query}"):
                return
            return self.send(200, fixture("content.json"))
        if path == "/content/58":
            return self.send(200, fixture("content-long.json"))
        if path == "/content/remote/r58":
            return self.send(200, fixture("content-long.json"))
        if path == "/locations/59":
            return self.send(200, fixture("content.json"))
        if path == "/resolve":
            # the alias as urlAlias and as the deprecated path, for kernels before the 6.0.15 contract
            if not self.expect(query == {"urlAlias": "/about/company", "path": "/about/company"}, f"query {query}"):
                return
            return self.send(200, fixture("content.json"))
        if path == "/classes/article":
            return self.send(200, fixture("class.json"))
        if path == "/locations/2/children":
            # Two pages: the first with a next cursor, the second (cursor given) without; the limit is the
            # capacity of EXPPAGE (20) when the program gives none.
            want_limit = "20"
            if not self.expect(query.get("limit") == want_limit, f"limit {query.get('limit')}"):
                return
            if self.headers.get("Authorization") not in (None, "Bearer expk_test"):
                return self.problem(401, "unauthorized", "Unauthorized")
            page = json.loads(fixture("page.json"))
            if "cursor" in query:
                if not self.expect(query["cursor"] == "ZXhwOjk=", f"cursor {query['cursor']}"):
                    return
                page["nextCursor"] = None
                page["offset"] = 2
            return self.send(200, json.dumps(page).encode())
        if path == "/search":
            want = {"q": "hello world", "parentLocationId": "2", "limit": "5"}
            if not self.expect(query == want, f"query {query}"):
                return
            page = json.loads(fixture("page.json"))
            page["nextCursor"] = None
            return self.send(200, json.dumps(page).encode())
        if path == "/content/999":
            return self.problem(404, "not_found", "Not found", "No content 999")
        if path == "/content/502":
            return self.send(502, b"<h1>Bad gateway</h1>", "text/html")
        return self.problem(404, "not_found", "Not found", path)


def main():
    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    port = server.server_address[1]
    pathlib.Path(sys.argv[1]).write_text(str(port))
    print(f"mock: listening on 127.0.0.1:{port}", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
