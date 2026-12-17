      *****************************************************************
      * EXPSRCH - searches with the search engine of the site and
      * writes the hits (at most EXP_LIMIT, up to 20) to a report.
      *
      * Input (environment):  EXP_URL, EXP_API_KEY, EXP_SITEACCESS,
      *                       EXP_QUERY     the words to search for
      *                       EXP_PARENT    optional: below this location
      *                       EXP_CLASS     optional: article,folder
      *                       EXP_LIMIT     optional: 1 to 20
      * Output: the report on DD EXPRPT (GnuCOBOL: DD_EXPRPT=file).
      * Return code: 0 done, 4 a value was cut, 8 refused, 12 no
      *              answer, 16 wrong input.
      * Licensed MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
      * (REUSE.toml).
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EXPSRCH.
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
       01  WS-I                    PIC 9(4).
       01  HEADING-1.
           05 FILLER               PIC X(17) VALUE "EXPSRCH  QUERY: ".
           05 H1-QUERY             PIC X(80).
       01  DETAIL-LINE.
           05 DL-ID                PIC -(10)9.
           05 FILLER               PIC X VALUE SPACE.
           05 DL-CLASS             PIC X(20).
           05 FILLER               PIC X VALUE SPACE.
           05 DL-NAME              PIC X(50).
           05 FILLER               PIC X VALUE SPACE.
           05 DL-URL               PIC X(48).
       01  TRAILER-LINE.
           05 FILLER               PIC X(6) VALUE "SHOWN ".
           05 TL-SHOWN             PIC Z(3)9.
           05 FILLER               PIC X(4) VALUE " OF ".
           05 TL-TOTAL             PIC Z(10)9.
       01  ERROR-LINE.
           05 FILLER               PIC X(6) VALUE "ERROR ".
           05 EL-HTTP              PIC 9(3).
           05 FILLER               PIC X VALUE SPACE.
           05 EL-MESSAGE           PIC X(122).
       PROCEDURE DIVISION.
       MAIN-PARA.
           PERFORM OPEN-CLIENT
           IF WS-RC < 16
               CALL "EXPCSRCH" USING EXP-CONTROL EXP-REQUEST EXP-PAGE
               MOVE RETURN-CODE TO WS-RC
               IF WS-RC >= 8
                   MOVE EXP-CTL-HTTP-STATUS TO EL-HTTP
                   MOVE EXP-CTL-MESSAGE TO EL-MESSAGE
                   WRITE REPORT-LINE FROM ERROR-LINE
               ELSE
                   PERFORM VARYING WS-I FROM 1 BY 1
                           UNTIL WS-I > EXP-PAG-ITEMS-CNT
                       MOVE EXP-ITM-ID(WS-I) TO DL-ID
                       MOVE EXP-ITM-CLASS-IDENTIFIER(WS-I) TO DL-CLASS
                       MOVE EXP-ITM-NAME(WS-I) TO DL-NAME
                       MOVE EXP-ITM-URL(WS-I) TO DL-URL
                       WRITE REPORT-LINE FROM DETAIL-LINE
                   END-PERFORM
                   MOVE EXP-PAG-ITEMS-CNT TO TL-SHOWN
                   MOVE EXP-PAG-TOTAL TO TL-TOTAL
                   WRITE REPORT-LINE FROM TRAILER-LINE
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
           ACCEPT WS-ENV FROM ENVIRONMENT "EXP_CLASS"
           MOVE WS-ENV TO EXP-REQ-CLASS
           MOVE SPACES TO WS-ENV
           ACCEPT WS-ENV FROM ENVIRONMENT "EXP_PARENT"
           IF WS-ENV NOT = SPACES
               COMPUTE EXP-REQ-PARENT-LOCATION-ID =
                   FUNCTION NUMVAL(WS-ENV)
           END-IF
           MOVE SPACES TO WS-ENV
           ACCEPT WS-ENV FROM ENVIRONMENT "EXP_LIMIT"
           IF WS-ENV NOT = SPACES
               COMPUTE EXP-REQ-LIMIT = FUNCTION NUMVAL(WS-ENV)
           END-IF
           MOVE SPACES TO WS-ENV
           ACCEPT WS-ENV FROM ENVIRONMENT "EXP_QUERY"
           MOVE WS-ENV TO EXP-REQ-Q H1-QUERY
           IF WS-ENV = SPACES
               DISPLAY "EXPSRCH: set EXP_QUERY" UPON SYSERR
               MOVE 16 TO WS-RC
           ELSE
               CALL "EXPCOPEN" USING EXP-CONTROL
               IF RETURN-CODE NOT = 0
                   DISPLAY "EXPSRCH: " EXP-CTL-MESSAGE UPON SYSERR
                   MOVE 16 TO WS-RC
               ELSE
                   OPEN OUTPUT REPORT-FILE
                   IF WS-FS NOT = "00"
                       DISPLAY "EXPSRCH: cannot open EXPRPT, status "
                           WS-FS UPON SYSERR
                       MOVE 16 TO WS-RC
                   ELSE
                       WRITE REPORT-LINE FROM HEADING-1
                   END-IF
               END-IF
           END-IF.
