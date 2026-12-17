      *****************************************************************
      * EXPZJSON - reads a parsed answer with the JSON parser of the
      * z/OS Client Web Enablement Toolkit (HWTJSON), one step per
      * CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY (copy EXPZJPRM, the
      * functions are listed there). The text is EBCDIC (EXPZHTTP
      * converted it), so strings come back as EBCDIC.
      * Not tested on a mainframe (zos/README.md).
      * Licensed MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
      * (REUSE.toml).
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EXPZJSON.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY HWTJICOB.
       01  ZJ-RC                       PIC 9(9) BINARY.
       01  ZJ-DIAG.
           05 ZJ-DIAG-REASON           PIC 9(9) BINARY.
           05 ZJ-DIAG-DESC             PIC X(128).
       01  ZJ-WORKSIZE                 PIC 9(9) BINARY VALUE 0.
       01  ZJ-PTR                      POINTER.
       01  ZJ-LEN                      PIC 9(9) BINARY.
       01  ZJ-START                    PIC 9(9) BINARY VALUE 0.
       01  ZJ-JTYPE                    PIC 9(9) BINARY.
       01  ZJ-VALUE-PTR                POINTER.
       01  ZJ-VALUE-LEN                PIC 9(9) BINARY.
       01  ZJ-BOOL                     PIC X.
       01  ZJ-NAME-LEN                 PIC 9(9) BINARY.
       01  ZJ-NAME-ACTUAL              PIC 9(9) BINARY.
       LINKAGE SECTION.
       COPY EXPZJPRM.
       COPY EXPZHPRM.
       01  LS-VALUE                    PIC X(524288).
       PROCEDURE DIVISION USING EXPZ-JSON EXPZ-BODY.
       MAIN-PARA.
           MOVE 0 TO EXPZ-J-RC
           MOVE SPACES TO EXPZ-J-DIAG
           EVALUATE EXPZ-J-FUNC
               WHEN "INIT"
                   CALL "HWTJINIT" USING ZJ-RC ZJ-WORKSIZE
                       EXPZ-J-PARSER ZJ-DIAG
                   PERFORM CHECK-FAILED
               WHEN "PARSE"
                   SET ZJ-PTR TO ADDRESS OF EXPZ-B-DATA
                   CALL "HWTJPARS" USING ZJ-RC EXPZ-J-PARSER ZJ-PTR
                       EXPZ-B-LEN ZJ-DIAG
                   PERFORM CHECK-FAILED
               WHEN "MEMBER"
                   PERFORM MEMBER-PARA
               WHEN "TYPE"
                   PERFORM TYPE-PARA
               WHEN "TEXT"
                   PERFORM TEXT-PARA
               WHEN "BOOLEAN"
                   CALL "HWTJGBOV" USING ZJ-RC EXPZ-J-PARSER
                       EXPZ-J-HANDLE ZJ-BOOL ZJ-DIAG
                   PERFORM CHECK-MISSING
                   MOVE SPACES TO EXPZ-J-TEXT
                   IF EXPZ-J-RC = 0
                       IF ZJ-BOOL = HWTJ-TRUE
                           MOVE "Y" TO EXPZ-J-TEXT
                       ELSE
                           MOVE "N" TO EXPZ-J-TEXT
                       END-IF
                   END-IF
               WHEN "COUNT"
                   CALL "HWTJGNUE" USING ZJ-RC EXPZ-J-PARSER
                       EXPZ-J-HANDLE EXPZ-J-COUNT ZJ-DIAG
                   PERFORM CHECK-MISSING
               WHEN "ELEMENT"
                   CALL "HWTJGAEN" USING ZJ-RC EXPZ-J-PARSER
                       EXPZ-J-HANDLE EXPZ-J-INDEX EXPZ-J-RESULT ZJ-DIAG
                   PERFORM CHECK-MISSING
               WHEN "ENTRY"
                   MOVE SPACES TO EXPZ-J-NAME
                   SET ZJ-PTR TO ADDRESS OF EXPZ-J-NAME
                   MOVE LENGTH OF EXPZ-J-NAME TO ZJ-NAME-LEN
                   CALL "HWTJGOEN" USING ZJ-RC EXPZ-J-PARSER
                       EXPZ-J-HANDLE EXPZ-J-INDEX ZJ-PTR ZJ-NAME-LEN
                       EXPZ-J-RESULT ZJ-NAME-ACTUAL ZJ-DIAG
                   PERFORM CHECK-MISSING
               WHEN "TERM"
                   CALL "HWTJTERM" USING ZJ-RC EXPZ-J-PARSER
                       HWTJ-NOFORCE ZJ-DIAG
               WHEN OTHER
                   MOVE 16 TO EXPZ-J-RC
                   MOVE "unknown EXPZ-J-FUNC" TO EXPZ-J-DIAG
           END-EVALUATE
           GOBACK.

       MEMBER-PARA.
           MOVE 0 TO EXPZ-J-RESULT
           MOVE LENGTH OF EXPZ-J-NAME TO ZJ-LEN
           PERFORM UNTIL ZJ-LEN = 0
                   OR EXPZ-J-NAME(ZJ-LEN:1) NOT = SPACE
               SUBTRACT 1 FROM ZJ-LEN
           END-PERFORM
           SET ZJ-PTR TO ADDRESS OF EXPZ-J-NAME
           CALL "HWTJSRCH" USING ZJ-RC EXPZ-J-PARSER
               HWTJ-SEARCHTYPE-OBJECT ZJ-PTR ZJ-LEN EXPZ-J-HANDLE
               ZJ-START EXPZ-J-RESULT ZJ-DIAG
           PERFORM CHECK-MISSING
           IF EXPZ-J-RC NOT = 0
               MOVE 0 TO EXPZ-J-RESULT
           ELSE
               MOVE EXPZ-J-RESULT TO EXPZ-J-HANDLE
               PERFORM TYPE-PARA
               IF EXPZ-J-TYPE = "NULL"
                   MOVE 8 TO EXPZ-J-RC
               END-IF
           END-IF.

       TYPE-PARA.
           CALL "HWTJGJST" USING ZJ-RC EXPZ-J-PARSER EXPZ-J-HANDLE
               ZJ-JTYPE ZJ-DIAG
           PERFORM CHECK-MISSING
           EVALUATE TRUE
               WHEN ZJ-JTYPE = HWTJ-STRING-TYPE
                   MOVE "STRING" TO EXPZ-J-TYPE
               WHEN ZJ-JTYPE = HWTJ-NUMBER-TYPE
                   MOVE "NUMBER" TO EXPZ-J-TYPE
               WHEN ZJ-JTYPE = HWTJ-BOOLEAN-TYPE
                   MOVE "BOOLEAN" TO EXPZ-J-TYPE
               WHEN ZJ-JTYPE = HWTJ-OBJECT-TYPE
                   MOVE "OBJECT" TO EXPZ-J-TYPE
               WHEN ZJ-JTYPE = HWTJ-ARRAY-TYPE
                   MOVE "ARRAY" TO EXPZ-J-TYPE
               WHEN OTHER
                   MOVE "NULL" TO EXPZ-J-TYPE
           END-EVALUATE.

       TEXT-PARA.
           MOVE SPACES TO EXPZ-J-TEXT
           MOVE 0 TO EXPZ-J-TEXT-LEN EXPZ-J-NUMBER
           PERFORM TYPE-PARA
           IF EXPZ-J-RC = 0 AND (EXPZ-J-TYPE = "STRING"
                                 OR EXPZ-J-TYPE = "NUMBER")
               CALL "HWTJGVAL" USING ZJ-RC EXPZ-J-PARSER
                   EXPZ-J-HANDLE ZJ-VALUE-PTR ZJ-VALUE-LEN ZJ-DIAG
               PERFORM CHECK-MISSING
           ELSE
               MOVE 8 TO EXPZ-J-RC
           END-IF
           IF EXPZ-J-RC = 0 AND ZJ-VALUE-LEN > 0
               SET ADDRESS OF LS-VALUE TO ZJ-VALUE-PTR
               MOVE ZJ-VALUE-LEN TO EXPZ-J-TEXT-LEN
               IF ZJ-VALUE-LEN > LENGTH OF EXPZ-J-TEXT
                   MOVE LS-VALUE(1:LENGTH OF EXPZ-J-TEXT)
                       TO EXPZ-J-TEXT
               ELSE
                   MOVE LS-VALUE(1:ZJ-VALUE-LEN) TO EXPZ-J-TEXT
               END-IF
               IF EXPZ-J-TYPE = "NUMBER"
                   COMPUTE EXPZ-J-NUMBER =
                       FUNCTION NUMVAL(LS-VALUE(1:ZJ-VALUE-LEN))
               END-IF
           END-IF.

       CHECK-FAILED.
           IF ZJ-RC NOT = HWTJ-OK
               MOVE 12 TO EXPZ-J-RC
               MOVE ZJ-DIAG-DESC TO EXPZ-J-DIAG
           END-IF.

       CHECK-MISSING.
           IF ZJ-RC NOT = HWTJ-OK
               MOVE 8 TO EXPZ-J-RC
               MOVE ZJ-DIAG-DESC TO EXPZ-J-DIAG
           END-IF.
