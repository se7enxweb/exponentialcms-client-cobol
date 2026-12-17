      *****************************************************************
      * EXPZHTTP - one GET of the Exponential content REST API on z/OS
      * through the Client Web Enablement Toolkit (HWTHTTP), native:
      * no C library. CALL "EXPZHTTP" USING EXPZ-HTTP EXPZ-BODY
      * (copy EXPZHPRM). The answer arrives as UTF-8 through the body
      * exit EXPZRBDY and is converted to EBCDIC (IBM-1047) here with
      * NATIONAL-OF (CCSID 1208) and DISPLAY-OF (CCSID 1047), so the
      * JSON parser and the program read EBCDIC; a character that 1047
      * cannot hold becomes the substitute character X'3F'.
      *
      * TLS: with EXPZ-H-KEYRING set, System SSL uses that SAF key ring
      * (its CA certificates must sign the server's certificate);
      * without, use AT-TLS (a policy for the job) or plain http://.
      *
      * Not tested on a mainframe: written against the documented
      * toolkit interface (z/OS 2.2 and later), checked with
      * cobc -fsyntax-only -std=ibm only. See zos/README.md.
      * Licensed MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
      * (REUSE.toml).
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EXPZHTTP.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY HWTHICOB.
       01  ZH-RC                       PIC 9(9) BINARY.
       01  ZH-CONN                     PIC X(12).
       01  ZH-RQST                     PIC X(12).
       01  ZH-SLIST                    PIC 9(9) BINARY.
       01  ZH-DIAG.
           05 ZH-DIAG-SERVICE          PIC 9(9) BINARY.
           05 ZH-DIAG-REASON           PIC 9(9) BINARY.
           05 ZH-DIAG-DESC             PIC X(128).
       01  ZH-OPTION                   PIC 9(9) BINARY.
       01  ZH-VALUE-PTR                POINTER.
       01  ZH-VALUE-LEN                PIC 9(9) BINARY.
       01  ZH-NUMBER                   PIC 9(9) BINARY.
       01  ZH-HTTP-STATUS              PIC 9(9) BINARY.
       01  ZH-HTTP-REASON              PIC X(128).
       01  ZH-EXIT-PTR                 PROCEDURE-POINTER.
       01  ZH-BODY-PTR                 POINTER.
       01  ZH-TEXT                     PIC X(1400).
       01  ZH-LEN                      PIC 9(9) BINARY.
       01  ZH-STEP                     PIC X(8).
       01  ZH-SHOW                     PIC Z(8)9.
       01  ZH-CHARS                    PIC 9(9) BINARY.
       01  ZH-EBCDIC                   PIC X(524288).
       01  ZH-AGENT                    PIC X(48) VALUE
           "User-Agent: exponentialcms-client-cobol-zos/0.0.1".
       01  ZH-ACCEPT                   PIC X(24) VALUE
           "Accept: application/json".
       LINKAGE SECTION.
       COPY EXPZHPRM.
       PROCEDURE DIVISION USING EXPZ-HTTP EXPZ-BODY.
       MAIN-PARA.
           MOVE 0 TO EXPZ-H-STATUS EXPZ-H-RC EXPZ-B-LEN
           MOVE "N" TO EXPZ-B-OVER
           MOVE SPACES TO EXPZ-H-MESSAGE
           IF EXPZ-H-HOST = SPACES
               MOVE 16 TO EXPZ-H-RC
               MOVE "EXPZ-H-HOST is empty" TO EXPZ-H-MESSAGE
               GOBACK
           END-IF
           PERFORM CONNECT-PARA
           IF EXPZ-H-RC = 0
               PERFORM REQUEST-PARA
               CALL "HWTHDISC" USING ZH-RC ZH-CONN ZH-DIAG
           END-IF
           CALL "HWTHTERM" USING ZH-RC ZH-CONN HWTH-NOFORCE ZH-DIAG
           IF EXPZ-H-RC = 0 AND EXPZ-B-LEN > 0
               PERFORM TO-EBCDIC
           END-IF
           GOBACK.

       CONNECT-PARA.
           MOVE "HWTHINIT" TO ZH-STEP
           CALL "HWTHINIT" USING ZH-RC HWTH-HANDLETYPE-CONNECTION
               ZH-CONN ZH-DIAG
           PERFORM CHECK-RC
           MOVE EXPZ-H-HOST TO ZH-TEXT
           PERFORM TEXT-LENGTH
           MOVE HWTH-OPT-URI TO ZH-OPTION
           PERFORM SET-TEXT-OPTION
           IF EXPZ-H-KEYRING NOT = SPACES
               MOVE HWTH-OPT-USE-SSL TO ZH-OPTION
               MOVE HWTH-SSL-USE TO ZH-NUMBER
               PERFORM SET-NUMBER-OPTION
               MOVE HWTH-OPT-SSLKEYTYPE TO ZH-OPTION
               MOVE HWTH-SSLKEYTYPE-KEYRINGNAME TO ZH-NUMBER
               PERFORM SET-NUMBER-OPTION
               MOVE EXPZ-H-KEYRING TO ZH-TEXT
               PERFORM TEXT-LENGTH
               MOVE HWTH-OPT-SSLKEY TO ZH-OPTION
               PERFORM SET-TEXT-OPTION
           END-IF
           MOVE EXPZ-H-TIMEOUT TO ZH-NUMBER
           IF ZH-NUMBER = 0
               MOVE 30 TO ZH-NUMBER
           END-IF
           MOVE HWTH-OPT-SNDTIMEOUTVAL TO ZH-OPTION
           PERFORM SET-NUMBER-OPTION
           MOVE HWTH-OPT-RCVTIMEOUTVAL TO ZH-OPTION
           PERFORM SET-NUMBER-OPTION
           IF EXPZ-H-TRACE = "Y"
               MOVE HWTH-OPT-VERBOSE TO ZH-OPTION
               MOVE HWTH-VERBOSE-ON TO ZH-NUMBER
               PERFORM SET-NUMBER-OPTION
           END-IF
           IF EXPZ-H-RC = 0
               MOVE "HWTHCONN" TO ZH-STEP
               CALL "HWTHCONN" USING ZH-RC ZH-CONN ZH-DIAG
               PERFORM CHECK-RC
           END-IF.

       REQUEST-PARA.
           MOVE "HWTHINIT" TO ZH-STEP
           CALL "HWTHINIT" USING ZH-RC HWTH-HANDLETYPE-HTTPREQUEST
               ZH-RQST ZH-DIAG
           PERFORM CHECK-RC
           MOVE HWTH-OPT-REQUESTMETHOD TO ZH-OPTION
           MOVE HWTH-HTTP-REQUEST-GET TO ZH-NUMBER
           PERFORM SET-NUMBER-OPTION-RQST
           MOVE SPACES TO ZH-TEXT
           STRING EXPZ-H-API-ROOT DELIMITED BY SPACE
                  EXPZ-H-PATH DELIMITED BY SPACE
               INTO ZH-TEXT
           PERFORM TEXT-LENGTH
           MOVE HWTH-OPT-URI TO ZH-OPTION
           PERFORM SET-TEXT-OPTION-RQST
           PERFORM HEADERS-PARA
           MOVE HWTH-OPT-TRANSLATE-RESPBODY TO ZH-OPTION
           MOVE HWTH-XLATE-RESPBODY-NONE TO ZH-NUMBER
           PERFORM SET-NUMBER-OPTION-RQST
           SET ZH-EXIT-PTR TO ENTRY "EXPZRBDY"
           MOVE HWTH-OPT-RESPONSEBODY-EXIT TO ZH-OPTION
           SET ZH-VALUE-PTR TO ADDRESS OF ZH-EXIT-PTR
           MOVE LENGTH OF ZH-EXIT-PTR TO ZH-VALUE-LEN
           PERFORM SET-OPTION-RQST
           SET ZH-BODY-PTR TO ADDRESS OF EXPZ-BODY
           MOVE HWTH-OPT-RESPONSEBODY-USERDATA TO ZH-OPTION
           SET ZH-VALUE-PTR TO ADDRESS OF ZH-BODY-PTR
           MOVE LENGTH OF ZH-BODY-PTR TO ZH-VALUE-LEN
           PERFORM SET-OPTION-RQST
           IF EXPZ-H-RC = 0
               MOVE "HWTHRQST" TO ZH-STEP
               CALL "HWTHRQST" USING ZH-RC ZH-CONN ZH-RQST
                   ZH-HTTP-STATUS ZH-HTTP-REASON ZH-DIAG
               PERFORM CHECK-RC
           END-IF
           IF EXPZ-H-RC = 0
               MOVE ZH-HTTP-STATUS TO EXPZ-H-STATUS
               EVALUATE TRUE
                   WHEN EXPZ-B-OVER = "Y"
                       MOVE 12 TO EXPZ-H-RC
                       MOVE "the answer is longer than EXPZ-B-DATA"
                           TO EXPZ-H-MESSAGE
                   WHEN ZH-HTTP-STATUS >= 400 AND ZH-HTTP-STATUS < 500
                       MOVE 8 TO EXPZ-H-RC
                       MOVE ZH-HTTP-REASON TO EXPZ-H-MESSAGE
                   WHEN ZH-HTTP-STATUS < 200 OR ZH-HTTP-STATUS > 299
                       MOVE 12 TO EXPZ-H-RC
                       MOVE ZH-HTTP-REASON TO EXPZ-H-MESSAGE
               END-EVALUATE
           END-IF
           CALL "HWTHSLST" USING ZH-RC ZH-RQST HWTH-SLST-FREE
               ZH-SLIST ZH-VALUE-PTR ZH-VALUE-LEN ZH-DIAG
           CALL "HWTHTERM" USING ZH-RC ZH-RQST HWTH-NOFORCE ZH-DIAG.

       HEADERS-PARA.
           MOVE ZH-ACCEPT TO ZH-TEXT
           PERFORM TEXT-LENGTH
           SET ZH-VALUE-PTR TO ADDRESS OF ZH-TEXT
           MOVE ZH-LEN TO ZH-VALUE-LEN
           CALL "HWTHSLST" USING ZH-RC ZH-RQST HWTH-SLST-NEW
               ZH-SLIST ZH-VALUE-PTR ZH-VALUE-LEN ZH-DIAG
           MOVE ZH-AGENT TO ZH-TEXT
           PERFORM APPEND-HEADER
           IF EXPZ-H-API-KEY NOT = SPACES
               MOVE SPACES TO ZH-TEXT
               STRING "Authorization: Bearer " DELIMITED BY SIZE
                      EXPZ-H-API-KEY DELIMITED BY SPACE INTO ZH-TEXT
               PERFORM APPEND-HEADER
           END-IF
           IF EXPZ-H-SITEACCESS NOT = SPACES
               MOVE SPACES TO ZH-TEXT
               STRING "X-Siteaccess: " DELIMITED BY SIZE
                      EXPZ-H-SITEACCESS DELIMITED BY SPACE
                   INTO ZH-TEXT
               PERFORM APPEND-HEADER
           END-IF
           MOVE HWTH-OPT-HTTPHEADERS TO ZH-OPTION
           SET ZH-VALUE-PTR TO ADDRESS OF ZH-SLIST
           MOVE LENGTH OF ZH-SLIST TO ZH-VALUE-LEN
           PERFORM SET-OPTION-RQST.

       APPEND-HEADER.
           PERFORM TEXT-LENGTH
           SET ZH-VALUE-PTR TO ADDRESS OF ZH-TEXT
           MOVE ZH-LEN TO ZH-VALUE-LEN
           CALL "HWTHSLST" USING ZH-RC ZH-RQST HWTH-SLST-APPEND
               ZH-SLIST ZH-VALUE-PTR ZH-VALUE-LEN ZH-DIAG.

       TEXT-LENGTH.
           MOVE LENGTH OF ZH-TEXT TO ZH-LEN
           PERFORM UNTIL ZH-LEN = 0 OR ZH-TEXT(ZH-LEN:1) NOT = SPACE
               SUBTRACT 1 FROM ZH-LEN
           END-PERFORM.

       SET-TEXT-OPTION.
           SET ZH-VALUE-PTR TO ADDRESS OF ZH-TEXT
           MOVE ZH-LEN TO ZH-VALUE-LEN
           PERFORM SET-OPTION.

       SET-NUMBER-OPTION.
           SET ZH-VALUE-PTR TO ADDRESS OF ZH-NUMBER
           MOVE LENGTH OF ZH-NUMBER TO ZH-VALUE-LEN
           PERFORM SET-OPTION.

       SET-OPTION.
           IF EXPZ-H-RC = 0
               MOVE "HWTHSET" TO ZH-STEP
               CALL "HWTHSET" USING ZH-RC ZH-CONN ZH-OPTION
                   ZH-VALUE-PTR ZH-VALUE-LEN ZH-DIAG
               PERFORM CHECK-RC
           END-IF.

       SET-TEXT-OPTION-RQST.
           SET ZH-VALUE-PTR TO ADDRESS OF ZH-TEXT
           MOVE ZH-LEN TO ZH-VALUE-LEN
           PERFORM SET-OPTION-RQST.

       SET-NUMBER-OPTION-RQST.
           SET ZH-VALUE-PTR TO ADDRESS OF ZH-NUMBER
           MOVE LENGTH OF ZH-NUMBER TO ZH-VALUE-LEN
           PERFORM SET-OPTION-RQST.

       SET-OPTION-RQST.
           IF EXPZ-H-RC = 0
               MOVE "HWTHSET" TO ZH-STEP
               CALL "HWTHSET" USING ZH-RC ZH-RQST ZH-OPTION
                   ZH-VALUE-PTR ZH-VALUE-LEN ZH-DIAG
               PERFORM CHECK-RC
           END-IF.

       CHECK-RC.
           IF ZH-RC NOT = HWTH-OK AND EXPZ-H-RC = 0
               MOVE 12 TO EXPZ-H-RC
               MOVE ZH-RC TO ZH-SHOW
               STRING ZH-STEP DELIMITED BY SPACE
                      " rc " DELIMITED BY SIZE
                      ZH-SHOW DELIMITED BY SIZE
                      ": " DELIMITED BY SIZE
                      ZH-DIAG-DESC DELIMITED BY SIZE
                   INTO EXPZ-H-MESSAGE
           END-IF.

       TO-EBCDIC.
           COMPUTE ZH-CHARS = FUNCTION LENGTH(FUNCTION NATIONAL-OF(
               EXPZ-B-DATA(1:EXPZ-B-LEN), 1208))
           MOVE FUNCTION DISPLAY-OF(FUNCTION NATIONAL-OF(
               EXPZ-B-DATA(1:EXPZ-B-LEN), 1208), 1047) TO ZH-EBCDIC
           MOVE ZH-EBCDIC(1:ZH-CHARS) TO EXPZ-B-DATA(1:ZH-CHARS)
           MOVE ZH-CHARS TO EXPZ-B-LEN.
