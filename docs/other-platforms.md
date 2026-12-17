# Other COBOL platforms (notes only)

These platforms are not built or tested here. The notes say how the pieces of this repository fit them.

## Micro Focus / Rocket Visual COBOL and Enterprise Developer

- The copybooks in `copy/` are fixed-format COBOL with DISPLAY fields only and compile unchanged (`SOURCEFORMAT"FIXED"`).
- The bridge is C: build `libexponentialcms` and `src/expcobol*.c` into a shared library (Linux: `.so`, Windows:
  `.dll`) and let the run-time load it: on Linux `cob -x MYPROG.cbl -L. -lexpcobol -lcurl`, or a dynamic `CALL` after
  `CALL "libexpcobol"` (Micro Focus loads a shared object by its name and then resolves `EXPCOPEN` and the others).
  On Windows build the C sources with the Microsoft compiler and libcurl for Windows, and export the entry points
  (`EXPCOPEN`, `EXPCCLOS`, `EXPCVERS`, `EXPCGETC`, `EXPCGETR`, `EXPCGETL`, `EXPCRSLV`, `EXPCLIST`, `EXPCSRCH`,
  `EXPCCLAS`, `EXPCFTXT`, `EXPCLAYO`) with a `.def` file. The calling convention is the C default (cdecl); in
  Micro Focus, `CALL ... USING BY REFERENCE` and `BY VALUE` of a `PIC S9(9) COMP-5` match the C prototypes in
  `src/expcobol.h`.
- The example programs use `ORGANIZATION LINE SEQUENTIAL` and `ASSIGN TO "EXPRPT"`; Micro Focus maps the name through
  the environment variable `dd_EXPRPT`, as GnuCOBOL does.
- Visual COBOL for .NET or JVM can instead use the .NET (`exponentialcms-client-dotnet`) or Java client of the family
  and move the values into the same copybook records.

## IBM i (ILE COBOL)

Two ways, both without this repository's C library:

- **SQL HTTP functions (IBM i 7.3 TR and later, the QSYS2 versions)**: embed SQL in the COBOL program:
  `EXEC SQL SET :BODY = QSYS2.HTTP_GET(:URL, :OPTIONS) END-EXEC`, with the options as JSON text
  (`{"header":"Accept,application/json","sslCertificateStoreFile":"..."}`), and read the answer with `JSON_TABLE`
  into host variables: `SELECT ID, NAME FROM JSON_TABLE(:BODY, '$.items[*]' COLUMNS(ID INTEGER PATH '$.id', NAME
  VARCHAR(255) PATH '$.name'))`. The host variables can be the fields of the copybooks in `copy/` (for example
  `EXP-ITM-ID`, `EXP-ITM-NAME`). Db2 for i converts from UTF-8 to the job's CCSID; run the job with a CCSID other
  than 65535.
- **HTTPAPI** (Scott Klement's open source HTTP library for ILE): `http_req('GET': url: *omit: body)` from ILE COBOL
  through its prototypes, then `YAJL` (also by Scott Klement) or `JSON_TABLE` for the JSON. TLS uses the Digital
  Certificate Manager's `*SYSTEM` store; HTTPAPI's `https_init` names the application id.
- The EBCDIC rules of the z/OS notes apply: the API speaks UTF-8 (CCSID 1208), the job runs in an EBCDIC CCSID (37,
  273, 297, ...), and a character outside it becomes a substitute.
- The copybooks compile with ILE COBOL as they are (`CRTBNDCBL` with `SRCSTMF` or a source member, fixed format).
