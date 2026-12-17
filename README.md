# exponentialcms-client (COBOL)

The COBOL connector of the [Exponential](https://github.com/se7enxweb/exponential) content REST API
(`/api/content/v1`), for the older systems that are still in service and still run the business: batch steps that
read the content tree into fixed-length records and write sequential reports, the way COBOL shops work.

The record layouts are generated from the kernel's headless contract: the OpenAPI 3.1 document every installation
serves at `/api/openapi.json` and the kernel keeps as `share/api/exponential-core.openapi.json` (copied to `schema/`,
with its source commit and schema hash in `schema/SOURCE.json`). `scripts/generate.sh` turns it into the COPY books in
`copy/` and the matching C tables in `src/expcobol_gen.[ch]`; CI fails when the committed files differ from what the
contract generates, and the Contract workflow takes the kernel's current contract every day and opens a pull request
when it changed.

Two source sets:

| | GnuCOBOL 3.x (Linux, the BSDs, macOS, Windows) | IBM z/OS, Enterprise COBOL |
|---|---|---|
| HTTP, TLS, JSON | [libexponentialcms](https://github.com/se7enxweb/exponentialcms-client-c) 0.0.1 (libcurl), through the C bridge `src/expcobol.c` | the z/OS Client Web Enablement Toolkit (HWTHTTP, HWTJSON), no C library |
| Records | `copy/*.cpy` | the same `copy/*.cpy` |
| Programs | `examples/EXPLIST`, `EXPREAD`, `EXPSRCH` | `zos/cobol/EXPZLIST`, `EXPZREAD`, with JCL in `zos/jcl/` |
| Tested | built and tested in CI on Linux, macOS and Windows (MSYS2) against a mock of the API | **not tested on a mainframe**: CI checks it with `cobc -fsyntax-only -std=ibm` only ([zos/README.md](zos/README.md)) |

COBOL never parses JSON. In the GnuCOBOL set libexponentialcms does the request, TLS and JSON, and the bridge copies
each answer field by field into the record at the offsets the generator computed. Micro Focus / Rocket Visual COBOL
and IBM i (ILE COBOL): [docs/other-platforms.md](docs/other-platforms.md) (notes only).

## Requirements

- GnuCOBOL 3.1 or later (`cobc`), a C compiler, GNU make, libcurl with its headers, pkg-config, git
- Python 3 for the tests (the mock server) and for `scripts/generate.sh`
- libexponentialcms: `make deps` clones its release tag v0.0.1 into `deps/`, and the build compiles it in with the
  User-Agent `exponentialcms-client-cobol/0.0.1`

## Install

Linux (Debian, Ubuntu):

```sh
sudo apt-get install gnucobol libcurl4-openssl-dev pkg-config make git python3
git clone https://github.com/se7enxweb/exponentialcms-client-cobol && cd exponentialcms-client-cobol
make deps && make && make check
sudo make install    # libexpcobol.a, the copybooks in /usr/local/share/exponentialcms-cobol/copy, the examples
```

Fedora and RHEL: `dnf install gnucobol libcurl-devel`. FreeBSD: `pkg install gnucobol curl gmake`, then `gmake`.

macOS (Homebrew, the system libcurl):

```sh
brew install gnucobol
make deps && make CURL_CFLAGS= CURL_LIBS=-lcurl && make check CURL_CFLAGS= CURL_LIBS=-lcurl
```

Windows (MSYS2, UCRT64 shell):

```sh
pacman -S git make mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-gnucobol mingw-w64-ucrt-x86_64-curl mingw-w64-ucrt-x86_64-pkgconf mingw-w64-ucrt-x86_64-python
make deps && make EXE=.exe && make check EXE=.exe
```

A program of yours links with `libexpcobol.a` and libcurl:

```sh
cobc -x -fstatic-call -I /usr/local/share/exponentialcms-cobol/copy MYPROG.cbl -L/usr/local/lib -lexpcobol `pkg-config --libs libcurl` -lm
```

`-fstatic-call` makes every `CALL "EXPCxxxx"` a direct call into the bridge.

## Quick start

```sh
export EXP_URL=https://www.example.com      # the site, or the API root .../api/content/v1
export EXP_API_KEY=expk_...                   # optional: content that is not public
EXP_LOCATION=2 DD_EXPRPT=children.rpt bin/EXPLIST; echo "rc $?"
EXP_CONTENT_ID=57 EXP_LANG=eng-GB DD_EXPRPT=content.rpt bin/EXPREAD
EXP_QUERY="annual report" EXP_LIMIT=10 DD_EXPRPT=hits.rpt bin/EXPSRCH
```

Each program writes its report to the file `DD_EXPRPT` names (GnuCOBOL maps the `ASSIGN TO "EXPRPT"` name like a DD
statement) and ends with a return code a scheduler can test: 0 done, 4 done but a value was cut to its field, 8 the
server refused (404, 401, 403, 400), 12 no answer (network, TLS, HTTP 5xx), 16 wrong input.

In a program:

```cobol
       WORKING-STORAGE SECTION.
       COPY EXPCTL.
       COPY EXPREQ.
       COPY EXPCONT.
       PROCEDURE DIVISION.
           INITIALIZE EXP-CONTROL EXP-REQUEST
           MOVE "https://www.example.com" TO EXP-CTL-BASE-URL
           CALL "EXPCOPEN" USING EXP-CONTROL
           MOVE 57 TO EXP-REQ-CONTENT-ID
           CALL "EXPCGETC" USING EXP-CONTROL EXP-REQUEST EXP-CONTENT
           IF RETURN-CODE < 8
               DISPLAY EXP-CON-NAME
           ELSE
               DISPLAY "ERROR " EXP-CTL-HTTP-STATUS " " EXP-CTL-MESSAGE
           END-IF
           CALL "EXPCCLOS" USING EXP-CONTROL
```

## Calls

Every call takes the control block `EXP-CONTROL` (`COPY EXPCTL`) BY REFERENCE, returns its return code in
`RETURN-CODE` and in `EXP-CTL-RC`, and sets `EXP-CTL-HTTP-STATUS`, `EXP-CTL-MESSAGE` and `EXP-CTL-SERVED-SCHEMA`.

| CALL | USING | Operation |
|---|---|---|
| `EXPCOPEN` | control | opens a client from `BASE-URL`, `API-KEY`, `SITEACCESS`, `TIMEOUT`, `VERIFY`, `CHARSET`; sets `HANDLE` (up to 16 open) |
| `EXPCVERS` | control, request, `EXP-VERSION` | `GET /version` |
| `EXPCGETC` | control, request, `EXP-CONTENT` | `GET /content/{contentId}` (`EXP-REQ-CONTENT-ID`, `-LANG`, `-IMAGE-ALIASES`) |
| `EXPCGETR` | control, request, `EXP-CONTENT` | `GET /content/remote/{remoteId}` |
| `EXPCGETL` | control, request, `EXP-CONTENT` | `GET /locations/{locationId}` |
| `EXPCRSLV` | control, request, `EXP-CONTENT` | `GET /resolve` (`EXP-REQ-PATH`, a URL alias) |
| `EXPCLIST` | control, request, `EXP-PAGE` | `GET /locations/{locationId}/children` (limit, offset, cursor, sort, order, class, depth) |
| `EXPCSRCH` | control, request, `EXP-PAGE` | `GET /search` (`EXP-REQ-Q`, class, parent location, limit, offset, cursor) |
| `EXPCCLAS` | control, request, `EXP-CLASS` | `GET /classes/{identifier}` |
| `EXPCFTXT` | control BY REFERENCE, item number BY VALUE (`PIC S9(9) COMP-5`), `EXP-FIELD-TEXT` | the whole text of one field in chunks of 1000 bytes: item 0 is the last content read, 1 to 20 the items of the last page |
| `EXPCCLOS` | control | closes the client |

The request `EXP-REQUEST` (`COPY EXPREQ`) holds every path and query parameter of the contract: fill what the call
takes and leave the rest at spaces or zero, which mean "not given". A list call asks for at most as many items as
`EXP-PAGE` holds (20): an `EXP-REQ-LIMIT` of 0 or above 20 becomes 20. For the next page, move `EXP-PAG-NEXT-CURSOR`
to `EXP-REQ-CURSOR` and call again until it is spaces.

## Records and truncation

The records are fixed-length and DISPLAY usage only, so they print, sort and land in a sequential file as they are,
and the same copybooks compile with GnuCOBOL, Enterprise COBOL and Micro Focus.

| Contract | COBOL |
|---|---|
| string | `PIC X(n)` filled with spaces; `n` per field in `scripts/layout.json` (URLs 512, names 255, ids 64, dates 25) |
| integer | `PIC S9(11) SIGN LEADING SEPARATE` |
| number | `PIC S9(11)V9(6) SIGN LEADING SEPARATE`, rounded to 6 decimals |
| boolean | `PIC X`, `Y` or `N` (a space when absent), with the conditions `-YES` and `-NO` |
| null integer, number or object | the indicator `-IND` (`Y` when null or absent) with the condition `-NULL` |
| list | `-CNT PIC 9(4)` and `OCCURS n` (languages 8, page items 20, class fields 64) |
| object | a group |
| the fields of a content | the field table `-FLD`: `NAME`, `KIND` (string, number, boolean, null, object, array), `LEN`, `CUT` and `TEXT` (512 bytes and 32 fields in `EXP-CONTENT`; 256 bytes and 16 fields per page item) |

What does not fit, the same for every record:

- A string longer than its field is cut at the last whole UTF-8 character that fits: no half character is left at
  the end. Control characters (newline, tab) become spaces in a record field.
- An integer with more digits than its field becomes all nines; a list longer than its `OCCURS` keeps its first
  entries; a content with more fields than the field table keeps the first ones.
- Each of these adds 1 to the record's `-TRUNC` counter, and the call ends with return code 4 instead of 0. A program
  that must not lose data looks closer on 4; a report that only needs the first characters can take it as success.
- The text of a field is: a string as it is; a number as written in the answer; `true` or `false`; for an object its
  `text` (a rich text field: its plain text), else its `url`, `name`, `title` or `value`, else the object as compact
  JSON; for a list the text of each element, joined by `; `.
- Long text and rich text are not lost: `-FLD-LEN` holds the length of the whole text and `-FLD-CUT` is `Y` when
  `TEXT` holds only its beginning. `EXPCFTXT` returns the whole text of a field in chunks of 1000 bytes, never
  splitting a character: set `EXP-FTX-NAME` and `EXP-FTX-OFFSET` (0), call, write
  `EXP-FTX-CHUNK(1:EXP-FTX-CHUNK-LEN)`, add `EXP-FTX-CHUNK-LEN` to the offset and call again while `EXP-FTX-MORE-YES`.
  `EXPREAD` does exactly this. A chunk keeps the newlines of the text.
- `EXP-CTL-CHARSET` `LATIN1` delivers ISO-8859-1 (one byte per character, a character outside Latin-1 becomes `?`) for
  systems and files that are not UTF-8; the default is UTF-8.

To change a length or an `OCCURS`, edit `scripts/layout.json` and run `scripts/generate.sh`: the copybook and the C
table change together. Compile every program that copies the record again; `CALL "EXPCLAYO" USING name BY VALUE
length` returns 16 when a program and the bridge disagree on the length of a record (the test program checks all
seven).

## Tests

`make check` starts `tests/mock_server.py`, runs the COBOL test program `tests/TESTEXP.cbl` (record layouts, every
call, the return codes 0, 4, 8, 12 and 16, the truncation rules, `EXPCFTXT`, paging by cursor, LATIN1) and then the
three example programs as batch steps, and checks their return codes and reports. CI runs it with GnuCOBOL on Linux,
macOS and Windows.

## Contract drift

The records come from the contract in `schema/`; `schema/SOURCE.json` names its kernel commit and schema hash, and
`EXP-CTL-CLIENT-SCHEMA` carries that hash at run time. When `EXP-CTL-SERVED-SCHEMA` (the server's
`X-Exponential-Schema`) differs, the installation serves a newer contract: regenerate. The Contract workflow does this
every day and opens a pull request. The bridge reads every answer by the contract's property names, so it keeps
working with a libexponentialcms generated from an older contract; CI warns when the two hashes differ.

## Other clients

The same contract, generated for other platforms. The contract itself is described in the
[headless guides](https://github.com/se7enxweb/exponential/tree/main/doc/eng-us/headless) and on
[eZpedia](https://ezpedia.exponential.earth/en/exp/headless).

- Go: [github.com/se7enxweb/exponentialcms-client-go](https://pkg.go.dev/github.com/se7enxweb/exponentialcms-client-go)
- TypeScript: [@exponentialcms/client-typescript](https://www.npmjs.com/package/@exponentialcms/client-typescript) on npm
- Python: [exponentialcms-client](https://pypi.org/project/exponentialcms-client/) on PyPI
- Dart and Flutter: [exponentialcms_client](https://pub.dev/packages/exponentialcms_client) on pub.dev
- PHP: [se7enxweb/exponentialcms-client-php](https://packagist.org/packages/se7enxweb/exponentialcms-client-php) on Packagist
- Swift and Objective-C: [exponentialcms-client-swift](https://swiftpackageindex.com/se7enxweb/exponentialcms-client-swift) for Swift Package Manager
- C for POSIX and embedded systems: [exponentialcms-client-c](https://github.com/se7enxweb/exponentialcms-client-c) (libexponentialcms)
- C++/Qt (KDE): [exponentialcms-client-qt](https://github.com/se7enxweb/exponentialcms-client-qt)
- Vala/GObject (GNOME): [exponentialcms-client-vala](https://github.com/se7enxweb/exponentialcms-client-vala)
- Haiku: [exponentialcms-client-haiku](https://github.com/se7enxweb/exponentialcms-client-haiku), native C++ on the Network Kit
- Amiga: [exponentialcms-client-amiga](https://github.com/se7enxweb/exponentialcms-client-amiga), AmigaOS 3.x, 4.x and MorphOS
- Zig: [exponentialcms-client-zig](https://github.com/se7enxweb/exponentialcms-client-zig), on std.http.Client
- A Flutter reader app built on the Dart client: [exponentialcms-example-flutter](https://github.com/se7enxweb/exponentialcms-example-flutter)

## Versions

The first version is 0.0.1 (`VERSION`). A version is a tag `v<version>` on `main` with a GitHub release that carries
the source archive and `SHA256SUMS`; a published version is never changed or replaced.

## Licensing

MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later, at your choice. See [LICENSING.md](LICENSING.md). libexponentialcms is
under the same three licenses; libcurl is under the curl license.
