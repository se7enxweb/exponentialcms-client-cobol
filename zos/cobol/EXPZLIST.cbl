      *****************************************************************
      * EXPZLIST - z/OS batch: lists the children of a location page
      * by page (20 a page, the next cursor) with the Client Web
      * Enablement Toolkit (EXPZHTTP, EXPZJSON) into the record
      * EXP-PAGE (copy EXPPAGE, generated) and writes them to DD
      * EXPRPT.
      *   //LIST   EXEC PGM=EXPZLIST,PARM='2'
      *   //SYSIN  DD *   HOST=https://www.example.com, KEYRING=...
      * Return code: 0 done, 4 a value was cut, 8 refused, 12 no
      * answer, 16 wrong input.
      * Not tested on a mainframe (zos/README.md).
      * Licensed MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
      * (REUSE.toml).
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EXPZLIST.
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT REPORT-FILE ASSIGN TO EXPRPT
               FILE STATUS IS ZL-FS.
       DATA DIVISION.
       FILE SECTION.
       FD  REPORT-FILE RECORDING MODE F.
       01  REPORT-LINE                 PIC X(132).
       WORKING-STORAGE SECTION.
       COPY EXPZHPRM.
       COPY EXPZJPRM.
       COPY EXPPAGE.
       01  ZL-FS                       PIC XX.
       01  ZL-RC                       PIC 9(4) VALUE 0.
       01  ZL-LANG                     PIC X(16).
       01  ZL-LOCATION                 PIC 9(11).
       01  ZL-LOCATION-SHOW            PIC Z(10)9.
       01  ZL-CURSOR                   PIC X(255).
       01  ZL-CURSOR-ENC               PIC X(800).
       01  ZL-C                        PIC 9(4) BINARY.
       01  ZL-PTR                      PIC 9(4) BINARY.
       01  ZL-E                        PIC 9(4) BINARY.
       01  ZL-ITEMS                    PIC 9(9) BINARY.
       01  ZL-ITEM                     PIC 9(9) BINARY.
       01  ZL-I                        PIC 9(9) BINARY.
       01  ZL-N                        PIC 9(4).
       01  ZL-PAGES                    PIC 9(4) VALUE 0.
       01  ZL-COUNT                    PIC 9(9) VALUE 0.
       01  ZL-DONE                     PIC X VALUE "N".
       01  ZL-ID-SHOW                  PIC -(10)9.
       01  ZL-OBJ                      PIC 9(9) BINARY.
       01  ZL-MEMBER                   PIC X(64).
       01  DETAIL-LINE.
           05 DL-ID                    PIC -(10)9.
           05 FILLER                   PIC X VALUE SPACE.
           05 DL-CLASS                 PIC X(20).
           05 FILLER                   PIC X VALUE SPACE.
           05 DL-MODIFIED              PIC X(25).
           05 FILLER                   PIC X VALUE SPACE.
           05 DL-NAME                  PIC X(73).
       01  TRAILER-LINE.
           05 FILLER                   PIC X(6) VALUE "TOTAL ".
           05 TL-COUNT                 PIC Z(8)9.
           05 FILLER                   PIC X(7) VALUE " ITEMS ".
           05 TL-MESSAGE               PIC X(110).
       LINKAGE SECTION.
       01  PARM-AREA.
           05 PARM-LEN                 PIC S9(4) COMP.
           05 PARM-TEXT                PIC X(100).
       PROCEDURE DIVISION USING PARM-AREA.
       MAIN-PARA.
           CALL "EXPZCFG" USING EXPZ-HTTP ZL-LANG
           IF RETURN-CODE NOT = 0
               DISPLAY "EXPZLIST: SYSIN needs HOST="
               MOVE 16 TO RETURN-CODE
               GOBACK
           END-IF
           MOVE 2 TO ZL-LOCATION
           IF PARM-LEN > 0
               COMPUTE ZL-LOCATION =
                   FUNCTION NUMVAL(PARM-TEXT(1:PARM-LEN))
           END-IF
           MOVE ZL-LOCATION TO ZL-LOCATION-SHOW
           MOVE SPACES TO ZL-CURSOR TL-MESSAGE
           OPEN OUTPUT REPORT-FILE
           PERFORM PAGE-PARA UNTIL ZL-DONE = "Y"
           MOVE ZL-COUNT TO TL-COUNT
           WRITE REPORT-LINE FROM TRAILER-LINE
           CLOSE REPORT-FILE
           MOVE ZL-RC TO RETURN-CODE
           GOBACK.

       PAGE-PARA.
           MOVE SPACES TO EXPZ-H-PATH
           MOVE 1 TO ZL-PTR
           STRING "/locations/" FUNCTION TRIM(ZL-LOCATION-SHOW)
               "/children?limit=20" DELIMITED BY SIZE
               INTO EXPZ-H-PATH WITH POINTER ZL-PTR
           IF ZL-LANG NOT = SPACES
               STRING "&lang=" DELIMITED BY SIZE
                   ZL-LANG DELIMITED BY SPACE
                   INTO EXPZ-H-PATH WITH POINTER ZL-PTR
           END-IF
           IF ZL-CURSOR NOT = SPACES
               PERFORM ENCODE-CURSOR
               STRING "&cursor=" DELIMITED BY SIZE
                   ZL-CURSOR-ENC DELIMITED BY SPACE
                   INTO EXPZ-H-PATH WITH POINTER ZL-PTR
           END-IF
           CALL "EXPZHTTP" USING EXPZ-HTTP EXPZ-BODY
           IF EXPZ-H-RC NOT = 0
               MOVE EXPZ-H-RC TO ZL-RC
               MOVE EXPZ-H-MESSAGE TO TL-MESSAGE
               MOVE "Y" TO ZL-DONE
           ELSE
               ADD 1 TO ZL-PAGES
               PERFORM READ-PAGE
               IF ZL-CURSOR = SPACES OR ZL-PAGES >= 1000
                   MOVE "Y" TO ZL-DONE
               END-IF
           END-IF.

      * A cursor is base64: + / and = are percent-encoded in the query.
       ENCODE-CURSOR.
           MOVE SPACES TO ZL-CURSOR-ENC
           MOVE 1 TO ZL-E
           PERFORM VARYING ZL-C FROM 1 BY 1
                   UNTIL ZL-C > 255 OR ZL-CURSOR(ZL-C:1) = SPACE
               EVALUATE ZL-CURSOR(ZL-C:1)
                   WHEN "+"
                       MOVE "%2B" TO ZL-CURSOR-ENC(ZL-E:3)
                       ADD 3 TO ZL-E
                   WHEN "/"
                       MOVE "%2F" TO ZL-CURSOR-ENC(ZL-E:3)
                       ADD 3 TO ZL-E
                   WHEN "="
                       MOVE "%3D" TO ZL-CURSOR-ENC(ZL-E:3)
                       ADD 3 TO ZL-E
                   WHEN OTHER
                       MOVE ZL-CURSOR(ZL-C:1) TO ZL-CURSOR-ENC(ZL-E:1)
                       ADD 1 TO ZL-E
               END-EVALUATE
           END-PERFORM.

       READ-PAGE.
           INITIALIZE EXP-PAGE
           MOVE SPACES TO ZL-CURSOR
           MOVE "INIT" TO EXPZ-J-FUNC
           CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
           MOVE "PARSE" TO EXPZ-J-FUNC
           CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
           IF EXPZ-J-RC NOT = 0
               MOVE 12 TO ZL-RC
               MOVE EXPZ-J-DIAG TO TL-MESSAGE
               MOVE "Y" TO ZL-DONE
           ELSE
               MOVE 0 TO ZL-OBJ
               MOVE "total" TO ZL-MEMBER
               PERFORM MEMBER-TEXT
               MOVE EXPZ-J-NUMBER TO EXP-PAG-TOTAL
               MOVE "nextCursor" TO ZL-MEMBER
               PERFORM MEMBER-TEXT
               MOVE EXPZ-J-TEXT TO EXP-PAG-NEXT-CURSOR ZL-CURSOR
               MOVE 0 TO EXPZ-J-HANDLE
               MOVE "items" TO EXPZ-J-NAME
               MOVE "MEMBER" TO EXPZ-J-FUNC
               CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
               IF EXPZ-J-RC = 0
                   MOVE EXPZ-J-RESULT TO ZL-ITEMS EXPZ-J-HANDLE
                   MOVE "COUNT" TO EXPZ-J-FUNC
                   CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
                   PERFORM ITEM-PARA VARYING ZL-I FROM 0 BY 1
                       UNTIL ZL-I >= EXPZ-J-COUNT OR ZL-I >= 20
               END-IF
               MOVE "TERM" TO EXPZ-J-FUNC
               CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
               IF EXP-PAG-TRUNC > 0 AND ZL-RC = 0
                   MOVE 4 TO ZL-RC
               END-IF
           END-IF.

       ITEM-PARA.
           ADD 1 TO EXP-PAG-ITEMS-CNT
           MOVE EXP-PAG-ITEMS-CNT TO ZL-N
           MOVE ZL-ITEMS TO EXPZ-J-HANDLE
           MOVE ZL-I TO EXPZ-J-INDEX
           MOVE "ELEMENT" TO EXPZ-J-FUNC
           CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
           MOVE EXPZ-J-RESULT TO ZL-ITEM ZL-OBJ
           MOVE "id" TO ZL-MEMBER
           PERFORM MEMBER-TEXT
           MOVE EXPZ-J-NUMBER TO EXP-ITM-ID(ZL-N)
           MOVE "classIdentifier" TO ZL-MEMBER
           PERFORM MEMBER-TEXT
           MOVE EXPZ-J-TEXT TO EXP-ITM-CLASS-IDENTIFIER(ZL-N)
           MOVE "modified" TO ZL-MEMBER
           PERFORM MEMBER-TEXT
           MOVE EXPZ-J-TEXT TO EXP-ITM-MODIFIED(ZL-N)
           MOVE "name" TO ZL-MEMBER
           PERFORM MEMBER-TEXT
           IF EXPZ-J-TEXT-LEN > LENGTH OF EXP-ITM-NAME(1)
               ADD 1 TO EXP-PAG-TRUNC
           END-IF
           MOVE EXPZ-J-TEXT TO EXP-ITM-NAME(ZL-N)
           MOVE EXP-ITM-ID(ZL-N) TO DL-ID
           MOVE EXP-ITM-CLASS-IDENTIFIER(ZL-N) TO DL-CLASS
           MOVE EXP-ITM-MODIFIED(ZL-N) TO DL-MODIFIED
           MOVE EXP-ITM-NAME(ZL-N) TO DL-NAME
           WRITE REPORT-LINE FROM DETAIL-LINE
           ADD 1 TO ZL-COUNT.

       MEMBER-TEXT.
           MOVE SPACES TO EXPZ-J-TEXT
           MOVE 0 TO EXPZ-J-NUMBER EXPZ-J-TEXT-LEN
           MOVE ZL-OBJ TO EXPZ-J-HANDLE
           MOVE ZL-MEMBER TO EXPZ-J-NAME
           MOVE "MEMBER" TO EXPZ-J-FUNC
           CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
           IF EXPZ-J-RC = 0
               MOVE EXPZ-J-RESULT TO EXPZ-J-HANDLE
               MOVE "TEXT" TO EXPZ-J-FUNC
               CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
           END-IF.
