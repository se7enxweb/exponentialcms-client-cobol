      *****************************************************************
      * EXPLIST - lists the children of a location to a report file,
      * page by page (the next cursor), as a batch step.
      *
      * Input (environment):  EXP_URL       the site or the API root
      *                       EXP_API_KEY   optional
      *                       EXP_SITEACCESS optional
      *                       EXP_LOCATION  the location id (2: root)
      *                       EXP_LANG      optional (eng-GB)
      * Output: the report on DD EXPRPT (GnuCOBOL: DD_EXPRPT=file).
      * Return code: 0 done, 4 a value was cut, 8 refused (404, 401),
      *              12 no answer, 16 wrong input.
      * Licensed MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
      * (REUSE.toml).
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EXPLIST.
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
       COPY EXPPAGE.
       01  WS-ENV                  PIC X(256).
       01  WS-FS                   PIC XX.
       01  WS-RC                   PIC 9(4) VALUE 0.
       01  WS-CALL-RC              PIC 9(4).
       01  WS-PAGES                PIC 9(4) VALUE 0.
       01  WS-COUNT                PIC 9(9) VALUE 0.
       01  WS-I                    PIC 9(4).
       01  WS-DONE                 PIC X VALUE "N".
           88 DONE                 VALUE "Y".
       01  WS-TODAY                PIC X(21).
       01  HEADING-1.
           05 FILLER               PIC X(29)
               VALUE "EXPLIST  CHILDREN OF LOCATION".
           05 FILLER               PIC X VALUE SPACE.
           05 H1-LOCATION          PIC Z(10)9.
           05 FILLER               PIC X(4) VALUE SPACES.
           05 H1-DATE              PIC X(10).
       01  HEADING-2.
           05 FILLER PIC X(12) VALUE "         ID ".
           05 FILLER PIC X(12) VALUE "   LOCATION ".
           05 FILLER PIC X(21) VALUE "CLASS".
           05 FILLER PIC X(26) VALUE "MODIFIED".
           05 FILLER PIC X(4)  VALUE "NAME".
       01  DETAIL-LINE.
           05 DL-ID                PIC -(10)9.
           05 FILLER               PIC X VALUE SPACE.
           05 DL-LOCATION          PIC -(10)9.
           05 FILLER               PIC X VALUE SPACE.
           05 DL-CLASS             PIC X(20).
           05 FILLER               PIC X VALUE SPACE.
           05 DL-MODIFIED          PIC X(25).
           05 FILLER               PIC X VALUE SPACE.
           05 DL-NAME              PIC X(61).
       01  TRAILER-LINE.
           05 FILLER               PIC X(6) VALUE "TOTAL ".
           05 TL-COUNT             PIC Z(8)9.
           05 FILLER               PIC X(8) VALUE " ITEMS, ".
           05 TL-PAGES             PIC Z(3)9.
           05 FILLER               PIC X(9) VALUE " PAGES, ".
           05 FILLER               PIC X(3) VALUE "RC ".
           05 TL-RC                PIC Z9.
       01  ERROR-LINE.
           05 FILLER               PIC X(6) VALUE "ERROR ".
           05 EL-HTTP              PIC 9(3).
           05 FILLER               PIC X VALUE SPACE.
           05 EL-MESSAGE           PIC X(122).
       PROCEDURE DIVISION.
       MAIN-PARA.
           PERFORM OPEN-CLIENT
           IF WS-RC < 16
               PERFORM LIST-PAGE UNTIL DONE
               PERFORM CLOSE-ALL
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
           ACCEPT WS-ENV FROM ENVIRONMENT "EXP_LOCATION"
           IF WS-ENV = SPACES
               MOVE "2" TO WS-ENV
           END-IF
           COMPUTE EXP-REQ-LOCATION-ID = FUNCTION NUMVAL(WS-ENV)
           CALL "EXPCOPEN" USING EXP-CONTROL
           IF RETURN-CODE NOT = 0
               DISPLAY "EXPLIST: " EXP-CTL-MESSAGE UPON SYSERR
               MOVE 16 TO WS-RC
           ELSE
               OPEN OUTPUT REPORT-FILE
               IF WS-FS NOT = "00"
                   DISPLAY "EXPLIST: cannot open EXPRPT, status "
                       WS-FS UPON SYSERR
                   MOVE 16 TO WS-RC
               ELSE
                   MOVE FUNCTION CURRENT-DATE TO WS-TODAY
                   STRING WS-TODAY(1:4) "-" WS-TODAY(5:2) "-"
                       WS-TODAY(7:2) DELIMITED BY SIZE INTO H1-DATE
                   MOVE EXP-REQ-LOCATION-ID TO H1-LOCATION
                   WRITE REPORT-LINE FROM HEADING-1
                   WRITE REPORT-LINE FROM HEADING-2
               END-IF
           END-IF.

       LIST-PAGE.
           CALL "EXPCLIST" USING EXP-CONTROL EXP-REQUEST EXP-PAGE
           MOVE RETURN-CODE TO WS-CALL-RC
           IF WS-CALL-RC > WS-RC
               MOVE WS-CALL-RC TO WS-RC
           END-IF
           IF WS-CALL-RC >= 8
               MOVE EXP-CTL-HTTP-STATUS TO EL-HTTP
               MOVE EXP-CTL-MESSAGE TO EL-MESSAGE
               WRITE REPORT-LINE FROM ERROR-LINE
               SET DONE TO TRUE
           ELSE
               ADD 1 TO WS-PAGES
               PERFORM VARYING WS-I FROM 1 BY 1
                       UNTIL WS-I > EXP-PAG-ITEMS-CNT
                   MOVE EXP-ITM-ID(WS-I) TO DL-ID
                   MOVE EXP-ITM-LOC-ID(WS-I) TO DL-LOCATION
                   MOVE EXP-ITM-CLASS-IDENTIFIER(WS-I) TO DL-CLASS
                   MOVE EXP-ITM-MODIFIED(WS-I) TO DL-MODIFIED
                   MOVE EXP-ITM-NAME(WS-I) TO DL-NAME
                   WRITE REPORT-LINE FROM DETAIL-LINE
                   ADD 1 TO WS-COUNT
               END-PERFORM
               IF EXP-PAG-NEXT-CURSOR = SPACES OR WS-PAGES >= 1000
                   SET DONE TO TRUE
               ELSE
                   MOVE EXP-PAG-NEXT-CURSOR TO EXP-REQ-CURSOR
               END-IF
           END-IF.

       CLOSE-ALL.
           MOVE WS-COUNT TO TL-COUNT
           MOVE WS-PAGES TO TL-PAGES
           MOVE WS-RC TO TL-RC
           WRITE REPORT-LINE FROM TRAILER-LINE
           CLOSE REPORT-FILE
           CALL "EXPCCLOS" USING EXP-CONTROL.
