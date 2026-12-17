      *****************************************************************
      * EXPZREAD - z/OS batch: reads one content by its id with the
      * Client Web Enablement Toolkit (EXPZHTTP, EXPZJSON) into the
      * record EXP-CONTENT (copy EXPCONT, the same generated copybook
      * as the GnuCOBOL programs) and writes it to DD EXPRPT.
      *   //READ   EXEC PGM=EXPZREAD,PARM='57'
      *   //SYSIN  DD *   HOST=https://www.example.com, KEYRING=...
      * Fills the header, the location and the field table (strings,
      * numbers, and the "text", "url" or "name" of an object, cut to
      * the field with EXP-CON-FLD-CUT and EXP-CON-TRUNC set).
      * Return code: 0 done, 4 a value was cut, 8 refused, 12 no
      * answer, 16 wrong input.
      * Not tested on a mainframe (zos/README.md).
      * Licensed MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
      * (REUSE.toml).
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EXPZREAD.
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT REPORT-FILE ASSIGN TO EXPRPT
               FILE STATUS IS ZR-FS.
       DATA DIVISION.
       FILE SECTION.
       FD  REPORT-FILE RECORDING MODE F.
       01  REPORT-LINE                 PIC X(132).
       WORKING-STORAGE SECTION.
       COPY EXPZHPRM.
       COPY EXPZJPRM.
       COPY EXPCONT.
       01  ZR-FS                       PIC XX.
       01  ZR-RC                       PIC 9(4) VALUE 0.
       01  ZR-LANG                     PIC X(16).
       01  ZR-ID                       PIC 9(11).
       01  ZR-ID-SHOW                  PIC Z(10)9.
       01  ZR-OBJ                      PIC 9(9) BINARY.
       01  ZR-FIELDS                   PIC 9(9) BINARY.
       01  ZR-MEMBER                   PIC X(64).
       01  ZR-I                        PIC 9(9) BINARY.
       01  ZR-N                        PIC 9(4).
       01  ZR-SIZE                     PIC 9(9) BINARY.
       01  LABEL-LINE.
           05 LL-LABEL                 PIC X(12).
           05 LL-VALUE                 PIC X(120).
       01  FIELD-LINE.
           05 FILLER                   PIC X(6) VALUE "FIELD ".
           05 FL-NAME                  PIC X(32).
           05 FILLER                   PIC X VALUE SPACE.
           05 FL-KIND                  PIC X(8).
           05 FILLER                   PIC X VALUE SPACE.
           05 FL-TEXT                  PIC X(84).
       LINKAGE SECTION.
       01  PARM-AREA.
           05 PARM-LEN                 PIC S9(4) COMP.
           05 PARM-TEXT                PIC X(100).
       PROCEDURE DIVISION USING PARM-AREA.
       MAIN-PARA.
           CALL "EXPZCFG" USING EXPZ-HTTP ZR-LANG
           IF RETURN-CODE NOT = 0 OR PARM-LEN < 1
               DISPLAY "EXPZREAD: SYSIN needs HOST=, PARM the id"
               MOVE 16 TO RETURN-CODE
               GOBACK
           END-IF
           COMPUTE ZR-ID = FUNCTION NUMVAL(PARM-TEXT(1:PARM-LEN))
           MOVE ZR-ID TO ZR-ID-SHOW
           MOVE SPACES TO EXPZ-H-PATH
           IF ZR-LANG = SPACES
               STRING "/content/" FUNCTION TRIM(ZR-ID-SHOW)
                   DELIMITED BY SIZE INTO EXPZ-H-PATH
           ELSE
               STRING "/content/" FUNCTION TRIM(ZR-ID-SHOW)
                   "?lang=" DELIMITED BY SIZE
                   ZR-LANG DELIMITED BY SPACE INTO EXPZ-H-PATH
           END-IF
           OPEN OUTPUT REPORT-FILE
           CALL "EXPZHTTP" USING EXPZ-HTTP EXPZ-BODY
           MOVE EXPZ-H-RC TO ZR-RC
           IF ZR-RC NOT = 0
               MOVE "ERROR" TO LL-LABEL
               MOVE EXPZ-H-MESSAGE TO LL-VALUE
               WRITE REPORT-LINE FROM LABEL-LINE
           ELSE
               PERFORM PARSE-PARA
               PERFORM REPORT-PARA
           END-IF
           CLOSE REPORT-FILE
           MOVE ZR-RC TO RETURN-CODE
           GOBACK.

       PARSE-PARA.
           MOVE "INIT" TO EXPZ-J-FUNC
           CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
           MOVE "PARSE" TO EXPZ-J-FUNC
           CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
           IF EXPZ-J-RC NOT = 0
               MOVE 12 TO ZR-RC
               MOVE EXPZ-J-DIAG TO EXPZ-H-MESSAGE
           ELSE
               INITIALIZE EXP-CONTENT
               MOVE 0 TO ZR-OBJ
               MOVE "id" TO ZR-MEMBER
               PERFORM MEMBER-TEXT
               MOVE EXPZ-J-NUMBER TO EXP-CON-ID
               MOVE "remoteId" TO ZR-MEMBER
               PERFORM MEMBER-TEXT
               MOVE EXPZ-J-TEXT TO EXP-CON-REMOTE-ID
               MOVE "classIdentifier" TO ZR-MEMBER
               PERFORM MEMBER-TEXT
               MOVE EXPZ-J-TEXT TO EXP-CON-CLASS-IDENTIFIER
               MOVE "name" TO ZR-MEMBER
               PERFORM MEMBER-TEXT
               MOVE LENGTH OF EXP-CON-NAME TO ZR-SIZE
               PERFORM COUNT-CUT
               MOVE EXPZ-J-TEXT TO EXP-CON-NAME
               MOVE "language" TO ZR-MEMBER
               PERFORM MEMBER-TEXT
               MOVE EXPZ-J-TEXT TO EXP-CON-LANGUAGE
               MOVE "modified" TO ZR-MEMBER
               PERFORM MEMBER-TEXT
               MOVE EXPZ-J-TEXT TO EXP-CON-MODIFIED
               MOVE "url" TO ZR-MEMBER
               PERFORM MEMBER-TEXT
               MOVE EXPZ-J-TEXT TO EXP-CON-URL
               PERFORM LOCATION-PARA
               PERFORM FIELDS-PARA
               MOVE "TERM" TO EXPZ-J-FUNC
               CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
               IF EXP-CON-TRUNC > 0
                   MOVE 4 TO ZR-RC
               END-IF
           END-IF.

       MEMBER-TEXT.
           MOVE SPACES TO EXPZ-J-TEXT
           MOVE 0 TO EXPZ-J-NUMBER EXPZ-J-TEXT-LEN
           MOVE ZR-OBJ TO EXPZ-J-HANDLE
           MOVE ZR-MEMBER TO EXPZ-J-NAME
           MOVE "MEMBER" TO EXPZ-J-FUNC
           CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
           IF EXPZ-J-RC = 0
               MOVE EXPZ-J-RESULT TO EXPZ-J-HANDLE
               MOVE "TEXT" TO EXPZ-J-FUNC
               CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
           END-IF.

       COUNT-CUT.
           IF EXPZ-J-TEXT-LEN > ZR-SIZE
               ADD 1 TO EXP-CON-TRUNC
           END-IF.

       LOCATION-PARA.
           MOVE "Y" TO EXP-CON-LOCATION-IND
           MOVE 0 TO EXPZ-J-HANDLE
           MOVE "location" TO EXPZ-J-NAME
           MOVE "MEMBER" TO EXPZ-J-FUNC
           CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
           IF EXPZ-J-RC = 0 AND EXPZ-J-TYPE = "OBJECT"
               MOVE "N" TO EXP-CON-LOCATION-IND
               MOVE EXPZ-J-RESULT TO ZR-OBJ
               MOVE "id" TO ZR-MEMBER
               PERFORM MEMBER-TEXT
               MOVE EXPZ-J-NUMBER TO EXP-CON-LOC-ID
               MOVE "pathString" TO ZR-MEMBER
               PERFORM MEMBER-TEXT
               MOVE EXPZ-J-TEXT TO EXP-CON-LOC-PATH-STRING
               MOVE 0 TO ZR-OBJ
           END-IF.

       FIELDS-PARA.
           MOVE 0 TO EXP-CON-FLD-CNT
           MOVE 0 TO EXPZ-J-HANDLE
           MOVE "fields" TO EXPZ-J-NAME
           MOVE "MEMBER" TO EXPZ-J-FUNC
           CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
           IF EXPZ-J-RC = 0 AND EXPZ-J-TYPE = "OBJECT"
               MOVE EXPZ-J-RESULT TO ZR-FIELDS EXPZ-J-HANDLE
               MOVE "COUNT" TO EXPZ-J-FUNC
               CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
               PERFORM FIELD-PARA VARYING ZR-I FROM 0 BY 1
                   UNTIL ZR-I >= EXPZ-J-COUNT
           END-IF.

       FIELD-PARA.
           IF EXP-CON-FLD-CNT = 32
               ADD 1 TO EXP-CON-TRUNC
               MOVE EXPZ-J-COUNT TO ZR-I
           ELSE
               ADD 1 TO EXP-CON-FLD-CNT
               MOVE EXP-CON-FLD-CNT TO ZR-N
               MOVE ZR-FIELDS TO EXPZ-J-HANDLE
               MOVE ZR-I TO EXPZ-J-INDEX
               MOVE "ENTRY" TO EXPZ-J-FUNC
               CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
               MOVE EXPZ-J-NAME TO EXP-CON-FLD-NAME(ZR-N)
               MOVE EXPZ-J-RESULT TO EXPZ-J-HANDLE ZR-OBJ
               MOVE "TYPE" TO EXPZ-J-FUNC
               CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
               MOVE FUNCTION LOWER-CASE(EXPZ-J-TYPE)
                   TO EXP-CON-FLD-KIND(ZR-N)
               MOVE SPACES TO EXPZ-J-TEXT
               MOVE 0 TO EXPZ-J-TEXT-LEN
               EVALUATE EXPZ-J-TYPE
                   WHEN "STRING"
                   WHEN "NUMBER"
                       MOVE "TEXT" TO EXPZ-J-FUNC
                       CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
                   WHEN "BOOLEAN"
                       MOVE "BOOLEAN" TO EXPZ-J-FUNC
                       CALL "EXPZJSON" USING EXPZ-JSON EXPZ-BODY
                       MOVE 1 TO EXPZ-J-TEXT-LEN
                   WHEN "OBJECT"
                       MOVE "text" TO ZR-MEMBER
                       PERFORM MEMBER-TEXT
                       IF EXPZ-J-RC NOT = 0
                           MOVE "url" TO ZR-MEMBER
                           PERFORM MEMBER-TEXT
                       END-IF
                       IF EXPZ-J-RC NOT = 0
                           MOVE "name" TO ZR-MEMBER
                           PERFORM MEMBER-TEXT
                       END-IF
               END-EVALUATE
               MOVE 0 TO ZR-OBJ
               MOVE EXPZ-J-TEXT-LEN TO EXP-CON-FLD-LEN(ZR-N)
               MOVE EXPZ-J-TEXT TO EXP-CON-FLD-TEXT(ZR-N)
               MOVE "N" TO EXP-CON-FLD-CUT(ZR-N)
               MOVE LENGTH OF EXP-CON-FLD-TEXT(1) TO ZR-SIZE
               IF EXPZ-J-TEXT-LEN > ZR-SIZE
                   MOVE "Y" TO EXP-CON-FLD-CUT(ZR-N)
                   ADD 1 TO EXP-CON-TRUNC
               END-IF
           END-IF.

       REPORT-PARA.
           MOVE "ID" TO LL-LABEL
           MOVE EXP-CON-ID TO ZR-ID
           MOVE ZR-ID TO ZR-ID-SHOW
           MOVE ZR-ID-SHOW TO LL-VALUE
           WRITE REPORT-LINE FROM LABEL-LINE
           MOVE "NAME" TO LL-LABEL
           MOVE EXP-CON-NAME TO LL-VALUE
           WRITE REPORT-LINE FROM LABEL-LINE
           MOVE "CLASS" TO LL-LABEL
           MOVE EXP-CON-CLASS-IDENTIFIER TO LL-VALUE
           WRITE REPORT-LINE FROM LABEL-LINE
           MOVE "MODIFIED" TO LL-LABEL
           MOVE EXP-CON-MODIFIED TO LL-VALUE
           WRITE REPORT-LINE FROM LABEL-LINE
           MOVE "URL" TO LL-LABEL
           MOVE EXP-CON-URL TO LL-VALUE
           WRITE REPORT-LINE FROM LABEL-LINE
           MOVE "PATH" TO LL-LABEL
           MOVE EXP-CON-LOC-PATH-STRING TO LL-VALUE
           WRITE REPORT-LINE FROM LABEL-LINE
           PERFORM VARYING ZR-N FROM 1 BY 1
                   UNTIL ZR-N > EXP-CON-FLD-CNT
               MOVE EXP-CON-FLD-NAME(ZR-N) TO FL-NAME
               MOVE EXP-CON-FLD-KIND(ZR-N) TO FL-KIND
               MOVE EXP-CON-FLD-TEXT(ZR-N) TO FL-TEXT
               WRITE REPORT-LINE FROM FIELD-LINE
           END-PERFORM.
