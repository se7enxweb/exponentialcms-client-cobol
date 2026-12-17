      *****************************************************************
      * EXPZHPRM - the parameters of EXPZHTTP (z/OS): one GET of the
      * content REST API through the z/OS Client Web Enablement
      * Toolkit (HWTHTTP), and the area the answer is read into.
      * Licensed MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
      * (REUSE.toml).
      *****************************************************************
       01  EXPZ-HTTP.
      *    in: scheme, host and port: https://www.example.com:443
           05 EXPZ-H-HOST              PIC X(256).
      *    in: the API root on that host: /api/content/v1
           05 EXPZ-H-API-ROOT          PIC X(64).
      *    in: the SAF key ring for System SSL (RACF: owner/ring or
      *    ring); spaces: TLS is left to AT-TLS or not used (http://)
           05 EXPZ-H-KEYRING           PIC X(64).
      *    in: an API key (expk_...) or OAuth2 token; spaces: none
           05 EXPZ-H-API-KEY           PIC X(256).
      *    in: sent as X-Siteaccess; spaces: the host's
           05 EXPZ-H-SITEACCESS        PIC X(64).
      *    in: seconds to wait for the server; 0: 30
           05 EXPZ-H-TIMEOUT           PIC 9(4).
      *    in: the path and query below the API root: /content/57
           05 EXPZ-H-PATH              PIC X(1024).
      *    in: Y traces the toolkit's calls (HWTH-OPT-VERBOSE)
           05 EXPZ-H-TRACE             PIC X.
      *    out: the HTTP status, 0 when there was no answer
           05 EXPZ-H-STATUS            PIC 9(3).
      *    out: 0 done, 8 HTTP 4xx, 12 no answer or HTTP 5xx,
      *    16 wrong input
           05 EXPZ-H-RC                PIC 9(4).
      *    out: why the call failed
           05 EXPZ-H-MESSAGE           PIC X(256).
       01  EXPZ-BODY.
      *    out: the bytes of the answer in EXPZ-B-DATA, as EBCDIC
      *    (IBM-1047) after the conversion from UTF-8
           05 EXPZ-B-LEN               PIC 9(9) BINARY.
      *    out: Y when the answer was longer than EXPZ-B-DATA
           05 EXPZ-B-OVER              PIC X.
           05 EXPZ-B-DATA              PIC X(524288).
