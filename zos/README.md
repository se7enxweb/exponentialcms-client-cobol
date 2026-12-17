# z/OS: Enterprise COBOL with the Client Web Enablement Toolkit

**Not tested on a mainframe.** These programs are written against IBM's documented interface of the z/OS Client Web
Enablement Toolkit (z/OS 2.2 and later) and checked in CI with `cobc -fsyntax-only -std=ibm` only, against stand-in
copybooks (`zos/ci-stubs/`) that declare the toolkit's names with placeholder values. That check finds COBOL syntax
errors; it cannot find a wrong parameter order, a wrong constant or a behaviour of the toolkit. Expect to adjust them
on the first run on a real system, and please report what you had to change.

They are native: no C library, no Language Environment C runtime beyond what COBOL uses. The toolkit does HTTP and TLS
(HWTHTTP) and parses JSON (HWTJSON); the programs fill the same generated records as the GnuCOBOL set (`copy/*.cpy`).

| Member | What it does |
|---|---|
| `EXPZHTTP` | one GET: connection, request, headers (Accept, User-Agent, Authorization, X-Siteaccess), the body through the exit, the conversion to EBCDIC |
| `EXPZRBDY` | the response body exit: appends the answer to `EXPZ-BODY` (512 KB; a longer answer ends with return code 12) |
| `EXPZCONV` | converts the answer from UTF-8 to EBCDIC 1047 in place (not in the CI syntax check: GnuCOBOL 3.1 lacks `NATIONAL-OF` and `DISPLAY-OF`) |
| `EXPZJSON` | one step of reading the parsed answer: member, type, text, number, boolean, count, array element, object entry |
| `EXPZCFG` | reads the settings from `DD SYSIN`, one `KEY=VALUE` per card |
| `EXPZREAD` | content by id (`PARM='57'`) into `EXP-CONTENT`, report on `DD EXPRPT` |
| `EXPZLIST` | the children of a location (`PARM='2'`), every page by cursor, into `EXP-PAGE`, report on `DD EXPRPT` |

The parameter copybooks `EXPZHPRM` and `EXPZJPRM` are in `zos/copy/`; the record copybooks in `copy/`.

## Build and run

1. Upload `zos/cobol/*.cbl` to a source PDS (one member each), `copy/*.cpy` and `zos/copy/*.cpy` to a copy PDS (FB
   80), as text: ASCII to EBCDIC IBM-1047. Do not upload `zos/ci-stubs/`: on z/OS the programs copy IBM's `HWTHICOB`
   and `HWTJICOB` from `SYS1.MACLIB`.
2. `zos/jcl/COMPILE.jcl`: compiles the seven members with IGYWC and binds `EXPZREAD` and `EXPZLIST` with
   `SYS1.CSSLIB` (the callable service stubs) into a load library.
3. `zos/jcl/RUNREAD.jcl` and `zos/jcl/RUNLIST.jcl`: the settings in `SYSIN`, the id in `PARM`, the report on
   `EXPRPT` (FB 132). Return codes as in the GnuCOBOL set: 0, 4 (a value was cut), 8 (HTTP 4xx), 12 (no answer,
   HTTP 5xx, an answer that is not JSON), 16 (wrong input).

`SYSIN` cards: `HOST=https://www.example.com` (scheme, host, port), `APIROOT=/api/content/v1`, `KEYRING=`, `APIKEY=`,
`SITEACCESS=`, `TIMEOUT=30`, `LANG=eng-GB`, `TRACE=Y` (the toolkit's verbose trace). Protect a `SYSIN` that holds an
API key like any other credential (a RACF-protected data set rather than inline cards).

## TLS: System SSL key ring or AT-TLS

- **Key ring** (`KEYRING=`): the toolkit uses System SSL with a SAF key ring of the job's user. The ring must hold the
  certificate authority that signed the site's certificate, for example:

  ```
  RACDCERT ID(BATCHID) ADDRING(EXPRING)
  RACDCERT ID(BATCHID) CONNECT(CERTAUTH LABEL('ISRG Root X1') RING(EXPRING) USAGE(CERTAUTH))
  SETROPTS RACLIST(DIGTCERT DIGTRING) REFRESH
  ```

  The user needs READ on `IRR.DIGTCERT.LISTRING` in class FACILITY (or the ring-specific RDATALIB profile). With
  `KEYRING=` set the programs switch the connection to TLS (`HWTH-OPT-USE-SSL`, `HWTH-SSLKEYTYPE-KEYRINGNAME`).
- **AT-TLS**: leave `KEYRING=` out and let a Policy Agent rule for the job (or the port 443 of the site) add TLS
  outside the program; the toolkit then talks plain HTTP to the AT-TLS layer. Use `HOST=http://...:443` as your
  AT-TLS rule expects. This keeps certificates and ciphers in the hands of the security team.

## Code pages: EBCDIC 1047 and UTF-8

The API speaks UTF-8. `EXPZHTTP` sets `HWTH-OPT-TRANSLATE-RESPBODY` to no translation, takes the answer as UTF-8, and
`EXPZCONV` converts it once with `FUNCTION DISPLAY-OF(FUNCTION NATIONAL-OF(body, 1208), 1047)`: CCSID 1208 is UTF-8, 1047 the
EBCDIC Latin-1 code page of z/OS UNIX and most COBOL shops. The JSON parser then reads EBCDIC, and the records hold
EBCDIC. A character 1047 cannot hold (anything outside Latin-1) becomes the substitute character `X'3F'`.

- Use another EBCDIC code page (273 German, 285 UK, 297 French, 1140 US with euro, 1141 German with euro) by changing
  1047 in `EXPZCONV`; compile with `CODEPAGE(...)` to match.
- Request URIs and headers are EBCDIC in the program; the toolkit translates them to ASCII.
- Lengths in the records are bytes of EBCDIC, one byte per character, so nothing is cut inside a character.
- A content name or text with characters outside the code page (Cyrillic, Greek, CJK) arrives with substitutes. Keep
  it in `NATIONAL` (UTF-16) items instead if your programs need it: `NATIONAL-OF(body, 1208)` without `DISPLAY-OF`.

## What is filled

`EXPZREAD` fills the header of `EXP-CONTENT` (id, remote id, class, name, language, modified, URL), the location id
and path, and the field table (strings, numbers, booleans, and the `text`, `url` or `name` of an object), cut to the
field with `-FLD-CUT` and `-TRUNC` set. `EXPZLIST` fills id, class, modified and name of each item, the total and the
next cursor. The other fields of the records stay at their initial values; extend the programs with more
`MEMBER-TEXT` steps as you need them.
