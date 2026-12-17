# Changelog

## 0.0.2

- Updated: The client is generated from the kernel's core contract `share/api/exponential-core.openapi.json` (schema
  `32822b8b68a6`, published by se7enxweb/exponential since `d867300022`, before `da5fb4df49c5`), the read API with
  the editorial, media and access feature sets. The scripts take `CONTRACT=core|extended` (default core).
- Added: The operations of the editorial, media and access feature sets: drafts, versions, diff, locks, locations,
  translations, approval, scheduling, preview tokens, uploads, image aliases and focal points, access checks.
- Updated: `GET /resolve` takes `urlAlias`; `path` is deprecated and still accepted.
- Updated: `Content` is one object schema instead of an `allOf`, every cacheable GET takes `If-None-Match`, and
  eztags fields carry `<field>_tags`.
- Added: An entry point for every operation of the contract, GET, POST and DELETE alike (`EXPCDNEW`, `EXPCDPUB`,
  `EXPCLKAQ`, `EXPCMUPS`, `EXPCACHK` and the rest; `src/expcobol_gen.c` lists them), with a record for every answer
  (`EXPEVER`, `EXPESRS`, `EXPACHK`, ... and `EXPDOC` for `/openapi.json` as JSON text). An operation or answer that
  `scripts/layout.json` does not name gets a stable generated name.
- Added: `EXP-REQ-BODY`, the JSON body of a POST, PUT, PATCH or DELETE; list parameters (`EXP-REQ-FUNCTIONS`,
  `-NODE-IDS`, `-ALIASES`) as values separated by commas, sent comma separated; booleans as Y or N.
- Added: `EXP-REQ-IF-NONE-MATCH` and `EXP-CTL-ETAG`: an answer that has not changed (HTTP 304) ends with the new
  return code 2, not modified.
- Added: `EXP-CTL-PROBLEM-CODE`, `-PROBLEM-TYPE` and `-REQUEST-ID`: the problem of a refused call (return code 8).
- Updated: `EXPCRSLV` sends the URL alias as `urlAlias` and as the deprecated `path` (whichever of
  `EXP-REQ-URL-ALIAS` and `EXP-REQ-PATH` is given): kernels before the 6.0.15 contract know only `path`.
- Updated: A value a record cannot hold field by field (a free object, a union, a list of lists) is compact JSON
  text instead of a generation failure; a data name longer than 30 characters is shortened and numbered.
- Updated: libexponentialcms 0.0.2 (`make deps` clones its tag v0.0.2), which sends every method with a JSON body
  and If-None-Match and decodes problems. The control block and the request grew: compile every program that copies
  them again.
- Added: Tests: a POST with a JSON body, a POST without one, If-None-Match and return code 2, a 403 problem with its
  code, `/resolve` with `urlAlias` and `path`.

## 0.0.1

- Added: The COBOL connector of the content REST API `/api/content/v1`. Fixed-length record layouts generated from
  the kernel's core contract (OpenAPI 3.1, schema da5fb4df49c5) by `scripts/generate.py`: the copybooks `EXPVERS`,
  `EXPCONT`, `EXPPAGE` and `EXPCLAS` for the answers, `EXPREQ` with every path and query parameter, `EXPCTL` (the
  control block) and `EXPFTXT` (a chunk of field text); DISPLAY fields only (`PIC X`, `PIC S9 SIGN LEADING
  SEPARATE`), `OCCURS` for lists, null indicators, and a field table for the fields of a content.
- Added: Documented truncation rules: strings cut at the last whole UTF-8 character, lists at their `OCCURS`, each
  cut counted in the record's `-TRUNC` and reported as return code 4; the whole text of a long or rich text field
  through `EXPCFTXT` in chunks of 1000 bytes; ISO-8859-1 output with `CHARSET LATIN1`.
- Added: GnuCOBOL 3.x set on libexponentialcms 0.0.1 (libcurl): the C bridge `src/expcobol.c` with the entry points
  `EXPCOPEN`, `EXPCVERS`, `EXPCGETC`, `EXPCGETR`, `EXPCGETL`, `EXPCRSLV`, `EXPCLIST`, `EXPCSRCH`, `EXPCCLAS`,
  `EXPCFTXT`, `EXPCLAYO` and `EXPCCLOS`, called BY REFERENCE and BY VALUE, with batch return codes 0, 4, 8, 12, 16.
- Added: The batch example programs `EXPLIST` (a location's children, every page, to a report), `EXPREAD` (content by
  id with the whole text of every field) and `EXPSRCH` (search), with their reports on DD `EXPRPT`.
- Added: IBM z/OS source set for Enterprise COBOL on the z/OS Client Web Enablement Toolkit (HWTHTTP, HWTJSON),
  native and without a C library: `EXPZREAD`, `EXPZLIST` and their subprograms, JCL to compile, bind and run, notes
  on System SSL key rings, AT-TLS and the EBCDIC 1047 / UTF-8 conversion. Not tested on a mainframe; CI checks it
  with `cobc -fsyntax-only -std=ibm`.
- Added: Notes for Micro Focus / Rocket Visual COBOL and IBM i (ILE COBOL with the SQL HTTP functions or HTTPAPI).
- Added: CI on GitHub-hosted runners: the contract is valid OpenAPI 3.1, the generated files are current, every COBOL
  line fits in 72 columns, REUSE compliance, and the COBOL test program and the examples against a mock of the API
  with GnuCOBOL on Linux, macOS and Windows (MSYS2). The Contract workflow regenerates the records from the kernel's
  current contract every day and opens a pull request when it changed.
