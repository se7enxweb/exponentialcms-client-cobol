      *****************************************************************
      * EXPREAD - reads one content by its id and writes it to a
      * report file: the header, then every field. A field cut to the
      * record (rich text, long text) is read whole with EXPCFTXT, in
      * chunks of 1000 bytes, and written as lines of 100 bytes.
      *
      * Input (environment):  EXP_URL, EXP_API_KEY, EXP_SITEACCESS,
      *                       EXP_CONTENT_ID, EXP_LANG (optional)
      * Output: the report on DD EXPRPT (GnuCOBOL: DD_EXPRPT=file).
      * Return code: 0 done, 4 a value was cut in the record (the
      *              report still has the whole field text), 8 refused,
      *              12 no answer, 16 wrong input.
      * Licensed MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
      * (REUSE.toml).
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EXPREAD.
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT REPORT-FILE ASSIGN TO "EXPRPT"
               ORGANIZATION IS LINE SEQUENTIAL
               FILE STATUS IS WS-FS.
       DATA DIVISION.
       FILE SECTION.
       FD  REPORT-FILE.
       01  REPORT-LINE             PIC X(132).
       WORKING-STORAGE SECTION.
       COPY EXPCTL.
       COPY EXPREQ.
       COPY EXPCONT.
       COPY EXPFTXT.
       01  WS-ENV                  PIC X(256).
       01  WS-FS                   PIC XX.
       01  WS-RC                   PIC 9(4) VALUE 0.
       01  WS-I                    PIC 9(4).
       01  WS-POS                  PIC 9(4).
       01  WS-END                  PIC 9(4).
       01  WS-ITEM                 PIC S9(9) COMP-5 VALUE 0.
       01  WS-SHOW-ID              PIC -(10)9.
       01  LABEL-LINE.
           05 LL-LABEL             PIC X(12).
           05 LL-VALUE             PIC X(120).
       01  FIELD-LINE.
           05 FILLER               PIC X(6) VALUE "FIELD ".
           05 FL-NAME              PIC X(32).
           05 FILLER               PIC X VALUE SPACE.
           05 FL-KIND              PIC X(8).
           05 FILLER               PIC X(7) VALUE " BYTES ".
           05 FL-LEN               PIC Z(8)9.
       01  TEXT-LINE.
           05 FILLER               PIC X(4) VALUE SPACES.
           05 TX-TEXT              PIC X(128).
       PROCEDURE DIVISION.
       MAIN-PARA.
           PERFORM OPEN-CLIENT
           IF WS-RC < 16
               CALL "EXPCGETC" USING EXP-CONTROL EXP-REQUEST
                   EXP-CONTENT
               MOVE RETURN-CODE TO WS-RC
               IF WS-RC >= 8
                   MOVE "ERROR" TO LL-LABEL
                   MOVE EXP-CTL-MESSAGE TO LL-VALUE
                   WRITE REPORT-LINE FROM LABEL-LINE
               ELSE
                   PERFORM WRITE-HEADER
                   PERFORM WRITE-FIELD VARYING WS-I FROM 1 BY 1
                       UNTIL WS-I > EXP-CON-FLD-CNT
               END-IF
               CLOSE REPORT-FILE
               CALL "EXPCCLOS" USING EXP-CONTROL
           END-IF
           MOVE WS-RC TO RETURN-CODE
           STOP RUN.

       OPEN-CLIENT.
           INITIALIZE EXP-CONTROL EXP-REQUEST
           MOVE SPACES TO WS-ENV
           ACCEPT WS-ENV FROM ENVIRONMENT "EXP_URL"
           MOVE WS-ENV TO EXP-CTL-BASE-URL
           MOVE SPACES TO WS-ENV
           ACCEPT WS-ENV FROM ENVIRONMENT "EXP_API_KEY"
           MOVE WS-ENV TO EXP-CTL-API-KEY
           MOVE SPACES TO WS-ENV
           ACCEPT WS-ENV FROM ENVIRONMENT "EXP_SITEACCESS"
           MOVE WS-ENV TO EXP-CTL-SITEACCESS
           MOVE SPACES TO WS-ENV
           ACCEPT WS-ENV FROM ENVIRONMENT "EXP_LANG"
           MOVE WS-ENV TO EXP-REQ-LANG
           MOVE SPACES TO WS-ENV
           ACCEPT WS-ENV FROM ENVIRONMENT "EXP_CONTENT_ID"
           IF WS-ENV = SPACES
               DISPLAY "EXPREAD: set EXP_CONTENT_ID" UPON SYSERR
               MOVE 16 TO WS-RC
           ELSE
               COMPUTE EXP-REQ-CONTENT-ID = FUNCTION NUMVAL(WS-ENV)
               CALL "EXPCOPEN" USING EXP-CONTROL
               IF RETURN-CODE NOT = 0
                   DISPLAY "EXPREAD: " EXP-CTL-MESSAGE UPON SYSERR
                   MOVE 16 TO WS-RC
               ELSE
                   OPEN OUTPUT REPORT-FILE
                   IF WS-FS NOT = "00"
                       DISPLAY "EXPREAD: cannot open EXPRPT, status "
                           WS-FS UPON SYSERR
                       MOVE 16 TO WS-RC
                   END-IF
               END-IF
           END-IF.

       WRITE-HEADER.
           MOVE "ID" TO LL-LABEL
           MOVE EXP-CON-ID TO WS-SHOW-ID
           MOVE WS-SHOW-ID TO LL-VALUE
           WRITE REPORT-LINE FROM LABEL-LINE
           MOVE "NAME" TO LL-LABEL
           MOVE EXP-CON-NAME TO LL-VALUE
           WRITE REPORT-LINE FROM LABEL-LINE
           MOVE "CLASS" TO LL-LABEL
           MOVE EXP-CON-CLASS-IDENTIFIER TO LL-VALUE
           WRITE REPORT-LINE FROM LABEL-LINE
           MOVE "LANGUAGE" TO LL-LABEL
           MOVE EXP-CON-LANGUAGE TO LL-VALUE
           WRITE REPORT-LINE FROM LABEL-LINE
           MOVE "PUBLISHED" TO LL-LABEL
           MOVE EXP-CON-PUBLISHED TO LL-VALUE
           WRITE REPORT-LINE FROM LABEL-LINE
           MOVE "MODIFIED" TO LL-LABEL
           MOVE EXP-CON-MODIFIED TO LL-VALUE
           WRITE REPORT-LINE FROM LABEL-LINE
           MOVE "URL" TO LL-LABEL
           MOVE EXP-CON-URL TO LL-VALUE
           WRITE REPORT-LINE FROM LABEL-LINE
           IF NOT EXP-CON-LOCATION-NULL
               MOVE "LOCATION" TO LL-LABEL
               MOVE EXP-CON-LOC-ID TO WS-SHOW-ID
               MOVE WS-SHOW-ID TO LL-VALUE
               WRITE REPORT-LINE FROM LABEL-LINE
               MOVE "PATH" TO LL-LABEL
               MOVE EXP-CON-LOC-PATH-STRING TO LL-VALUE
               WRITE REPORT-LINE FROM LABEL-LINE
           END-IF.

       WRITE-FIELD.
           MOVE EXP-CON-FLD-NAME(WS-I) TO FL-NAME
           MOVE EXP-CON-FLD-KIND(WS-I) TO FL-KIND
           MOVE EXP-CON-FLD-LEN(WS-I) TO FL-LEN
           WRITE REPORT-LINE FROM FIELD-LINE
           IF EXP-CON-FLD-IS-CUT(WS-I)
               PERFORM WRITE-WHOLE-FIELD
           ELSE
               PERFORM VARYING WS-POS FROM 1 BY 128
                       UNTIL WS-POS > EXP-CON-FLD-LEN(WS-I)
                          OR WS-POS > 512
                   MOVE EXP-CON-FLD-TEXT(WS-I)(WS-POS:128) TO TX-TEXT
                   WRITE REPORT-LINE FROM TEXT-LINE
               END-PERFORM
           END-IF.

       WRITE-WHOLE-FIELD.
           INITIALIZE EXP-FIELD-TEXT
           MOVE EXP-CON-FLD-NAME(WS-I) TO EXP-FTX-NAME
           MOVE 0 TO EXP-FTX-OFFSET
           MOVE "Y" TO EXP-FTX-MORE
           PERFORM UNTIL NOT EXP-FTX-MORE-YES
               CALL "EXPCFTXT" USING BY REFERENCE EXP-CONTROL
                   BY VALUE WS-ITEM BY REFERENCE EXP-FIELD-TEXT
               IF RETURN-CODE NOT = 0
                   MOVE "N" TO EXP-FTX-MORE
               ELSE
                   INSPECT EXP-FTX-CHUNK REPLACING ALL X"0A" BY SPACE
                   MOVE EXP-FTX-CHUNK-LEN TO WS-END
                   PERFORM VARYING WS-POS FROM 1 BY 100
                           UNTIL WS-POS > WS-END
                       MOVE EXP-FTX-CHUNK(WS-POS:100) TO TX-TEXT
                       WRITE REPORT-LINE FROM TEXT-LINE
                   END-PERFORM
                   ADD EXP-FTX-CHUNK-LEN TO EXP-FTX-OFFSET
               END-IF
           END-PERFORM.
