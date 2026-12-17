# Changelog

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
