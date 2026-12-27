      *****************************************************************
      * TESTEXP - the tests of the COBOL client against the mock of
      * the API (tests/mock_server.py). EXP_URL names the mock.
      * Prints PASS or FAIL per check; RETURN-CODE 1 when one failed.
      * Licensed MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
      * (REUSE.toml).
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. TESTEXP.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY EXPCTL.
       COPY EXPREQ.
       COPY EXPVERS.
       COPY EXPCONT.
       COPY EXPPAGE.
       COPY EXPCLAS.
       COPY EXPFTXT.
       COPY EXPEVER.
       COPY EXPESRS.
       COPY EXPACHK.
       01 WS-URL               PIC X(256).
       01 WS-WHAT              PIC X(50).
       01 WS-FAILS             PIC 9(4) VALUE 0.
       01 WS-CHECKS            PIC 9(4) VALUE 0.
       01 WS-RC                PIC S9(9) COMP-5.
       01 WS-ITEM              PIC S9(9) COMP-5.
       01 WS-LEN               PIC S9(9) COMP-5.
       01 WS-NAME              PIC X(8).
       01 WS-CHUNKS            PIC 9(4).
       01 WS-SUM               PIC 9(9).
       01 WS-FIRST             PIC X(17).
       01 WS-SCHEMA PIC X(64) VALUE SPACES.
       01 WS-IMAGE-URL.
           05 FILLER PIC X(30) VALUE "https://www.example.com/var/si".
           05 FILLER PIC X(27) VALUE "te/storage/images/hello.jpg".
       01 WS-I                 PIC 9(4).
       01 WS-BODY              PIC 9(4).
       01 WS-SHOW-RC           PIC 9(4).
       PROCEDURE DIVISION.
       MAIN-PARA.
           ACCEPT WS-URL FROM ENVIRONMENT "EXP_URL"
      *    The schema hash of schema/SOURCE.json, from tests/run.py
           ACCEPT WS-SCHEMA FROM ENVIRONMENT "EXP_TEST_SCHEMA"
           PERFORM TEST-LAYOUTS
           PERFORM TEST-NOT-OPEN
           PERFORM TEST-OPEN
           PERFORM TEST-VERSION
           PERFORM TEST-NOT-MODIFIED
           PERFORM TEST-CONTENT
           PERFORM TEST-ERRORS
           PERFORM TEST-TRUNCATION
           PERFORM TEST-FIELD-TEXT
           PERFORM TEST-OTHER-READS
           PERFORM TEST-LIST
           PERFORM TEST-SEARCH
           PERFORM TEST-CLASS
           PERFORM TEST-POST
           PERFORM TEST-PROBLEM
           PERFORM TEST-CLOSE
           PERFORM TEST-LATIN1
           DISPLAY WS-CHECKS " checks, " WS-FAILS " failed"
           IF WS-FAILS > 0
               DISPLAY "FAIL TESTEXP"
               MOVE 1 TO RETURN-CODE
           ELSE
               DISPLAY "PASS TESTEXP"
               MOVE 0 TO RETURN-CODE
           END-IF
           STOP RUN.

       PASSED.
           ADD 1 TO WS-CHECKS
           DISPLAY "PASS " WS-WHAT.

       FAILED.
           ADD 1 TO WS-CHECKS
           ADD 1 TO WS-FAILS
           MOVE WS-RC TO WS-SHOW-RC
           DISPLAY "FAIL " WS-WHAT " rc " WS-SHOW-RC " http "
               EXP-CTL-HTTP-STATUS
           DISPLAY "     " EXP-CTL-MESSAGE.

       CHECK-RC.
           MOVE "RETURN-CODE and EXP-CTL-RC agree" TO WS-WHAT
           IF WS-RC = EXP-CTL-RC
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF.

       LAYOUT-ONE.
           CALL "EXPCLAYO" USING BY REFERENCE WS-NAME
               BY VALUE WS-LEN
           MOVE RETURN-CODE TO WS-RC
           MOVE SPACES TO WS-WHAT
           STRING "layout of " WS-NAME DELIMITED BY SIZE INTO WS-WHAT
           IF WS-RC = 0 PERFORM PASSED ELSE PERFORM FAILED END-IF.

       TEST-LAYOUTS.
           MOVE "EXPCTL" TO WS-NAME
           MOVE LENGTH OF EXP-CONTROL TO WS-LEN
           PERFORM LAYOUT-ONE
           MOVE "EXPREQ" TO WS-NAME
           MOVE LENGTH OF EXP-REQUEST TO WS-LEN
           PERFORM LAYOUT-ONE
           MOVE "EXPFTXT" TO WS-NAME
           MOVE LENGTH OF EXP-FIELD-TEXT TO WS-LEN
           PERFORM LAYOUT-ONE
           MOVE "EXPVERS" TO WS-NAME
           MOVE LENGTH OF EXP-VERSION TO WS-LEN
           PERFORM LAYOUT-ONE
           MOVE "EXPCONT" TO WS-NAME
           MOVE LENGTH OF EXP-CONTENT TO WS-LEN
           PERFORM LAYOUT-ONE
           MOVE "EXPPAGE" TO WS-NAME
           MOVE LENGTH OF EXP-PAGE TO WS-LEN
           PERFORM LAYOUT-ONE
           MOVE "EXPCLAS" TO WS-NAME
           MOVE LENGTH OF EXP-CLASS TO WS-LEN
           PERFORM LAYOUT-ONE
           MOVE "EXPEVER" TO WS-NAME
           MOVE LENGTH OF EXP-EDIT-VERSION TO WS-LEN
           PERFORM LAYOUT-ONE
           MOVE "EXPESRS" TO WS-NAME
           MOVE LENGTH OF EXP-SCHEDULE-RESULT TO WS-LEN
           PERFORM LAYOUT-ONE
           MOVE "EXPACHK" TO WS-NAME
           MOVE LENGTH OF EXP-ACCESS-CHECKS TO WS-LEN
           PERFORM LAYOUT-ONE.

       TEST-NOT-OPEN.
           INITIALIZE EXP-CONTROL EXP-REQUEST
           MOVE 57 TO EXP-REQ-CONTENT-ID
           CALL "EXPCGETC" USING EXP-CONTROL EXP-REQUEST EXP-CONTENT
           MOVE RETURN-CODE TO WS-RC
           MOVE "a call before EXPCOPEN ends with 16" TO WS-WHAT
           IF WS-RC = 16 PERFORM PASSED ELSE PERFORM FAILED END-IF.

       TEST-OPEN.
           INITIALIZE EXP-CONTROL
           MOVE WS-URL TO EXP-CTL-BASE-URL
           MOVE "expk_test" TO EXP-CTL-API-KEY
           MOVE 10 TO EXP-CTL-TIMEOUT
           CALL "EXPCOPEN" USING EXP-CONTROL
           MOVE RETURN-CODE TO WS-RC
           MOVE "EXPCOPEN" TO WS-WHAT
           IF WS-RC = 0 AND EXP-CTL-HANDLE > 0
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           MOVE "the client schema and version" TO WS-WHAT
           IF EXP-CTL-CLIENT-SCHEMA = WS-SCHEMA
              AND EXP-CTL-CLIENT-VERSION = "0.0.2"
              AND EXP-CTL-TRANSPORT = "curl"
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF.

       TEST-VERSION.
           CALL "EXPCVERS" USING EXP-CONTROL EXP-REQUEST EXP-VERSION
           MOVE RETURN-CODE TO WS-RC
           PERFORM CHECK-RC
           MOVE "EXPCVERS" TO WS-WHAT
           IF WS-RC = 0 AND EXP-VER-API = 1
              AND EXP-VER-API-VERSIONS-CNT = 1
              AND EXP-VER-API-VERSIONS(1) = 1
              AND EXP-VER-SCHEMA-HASH = "89e87004e090"
              AND EXP-VER-GRAPHQL-ENABLED-YES
              AND EXP-VER-KERNEL = "6.0.15stable"
              AND EXP-VER-CLASSES = 95
              AND EXP-VER-TRUNC = 0
              AND EXP-CTL-HTTP-STATUS = 200
              AND EXP-CTL-SERVED-SCHEMA = WS-SCHEMA
              AND EXP-CTL-ETAG = '"v1"'
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF.

       TEST-NOT-MODIFIED.
           INITIALIZE EXP-REQUEST
           MOVE EXP-CTL-ETAG TO EXP-REQ-IF-NONE-MATCH
           CALL "EXPCVERS" USING EXP-CONTROL EXP-REQUEST EXP-VERSION
           MOVE RETURN-CODE TO WS-RC
           PERFORM CHECK-RC
           MOVE "If-None-Match: 304 ends with 2" TO WS-WHAT
           IF WS-RC = 2 AND EXP-CTL-HTTP-STATUS = 304
              AND EXP-VER-KERNEL = SPACES
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF.

       TEST-CONTENT.
           INITIALIZE EXP-REQUEST
           MOVE 57 TO EXP-REQ-CONTENT-ID
           MOVE "eng-GB" TO EXP-REQ-LANG
           CALL "EXPCGETC" USING EXP-CONTROL EXP-REQUEST EXP-CONTENT
           MOVE RETURN-CODE TO WS-RC
           MOVE "EXPCGETC 57: content" TO WS-WHAT
           IF WS-RC = 0 AND EXP-CON-ID = 57
              AND EXP-CON-NAME = "Hello"
              AND EXP-CON-CLASS-IDENTIFIER = "article"
              AND EXP-CON-LANGUAGES-CNT = 2
              AND EXP-CON-LANGUAGES(2) = "ger-DE"
              AND EXP-CON-OWNER-ID = 14
              AND NOT EXP-CON-OWNER-ID-NULL
              AND EXP-CON-PUBLISHED = "2026-12-04T10:00:00+00:00"
              AND EXP-CON-TRUNC = 0
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           MOVE "EXPCGETC 57: location" TO WS-WHAT
           IF NOT EXP-CON-LOCATION-NULL AND EXP-CON-LOC-ID = 59
              AND EXP-CON-LOC-PARENT-ID = 2
              AND EXP-CON-LOC-PATH-STRING = "/1/2/59/"
              AND EXP-CON-LOC-HIDDEN-NO
              AND EXP-CON-LOC-URL-ALIAS = "news/hello"
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           MOVE "EXPCGETC 57: field table" TO WS-WHAT
           IF EXP-CON-FLD-CNT = 5
              AND EXP-CON-FLD-NAME(1) = "title"
              AND EXP-CON-FLD-KIND(1) = "string"
              AND EXP-CON-FLD-TEXT(1) = "Hello"
              AND EXP-CON-FLD-LEN(1) = 5
              AND EXP-CON-FLD-NAME(2) = "intro"
              AND EXP-CON-FLD-KIND(2) = "object"
              AND EXP-CON-FLD-TEXT(2) = "Hi"
              AND EXP-CON-FLD-TEXT(3) = WS-IMAGE-URL
              AND EXP-CON-FLD-KIND(4) = "array"
              AND EXP-CON-FLD-TEXT(4) = "Other"
              AND EXP-CON-FLD-KIND(5) = "null"
              AND EXP-CON-FLD-TEXT(5) = SPACES
              AND NOT EXP-CON-FLD-IS-CUT(2)
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF.

       TEST-ERRORS.
           INITIALIZE EXP-REQUEST
           MOVE 999 TO EXP-REQ-CONTENT-ID
           CALL "EXPCGETC" USING EXP-CONTROL EXP-REQUEST EXP-CONTENT
           MOVE RETURN-CODE TO WS-RC
           PERFORM CHECK-RC
           MOVE "EXPCGETC 999: 404 ends with 8" TO WS-WHAT
           IF WS-RC = 8 AND EXP-CTL-HTTP-STATUS = 404
              AND EXP-CTL-MESSAGE NOT = SPACES
              AND EXP-CTL-PROBLEM-CODE = "not_found"
              AND EXP-CTL-REQUEST-ID = "req-mock"
              AND EXP-CON-ID = 0 AND EXP-CON-NAME = SPACES
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           MOVE 502 TO EXP-REQ-CONTENT-ID
           CALL "EXPCGETC" USING EXP-CONTROL EXP-REQUEST EXP-CONTENT
           MOVE RETURN-CODE TO WS-RC
           MOVE "EXPCGETC 502: a bad gateway ends with 12" TO WS-WHAT
           IF WS-RC = 12 AND EXP-CTL-HTTP-STATUS = 502
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF.

       TEST-TRUNCATION.
           INITIALIZE EXP-REQUEST
           MOVE 58 TO EXP-REQ-CONTENT-ID
           CALL "EXPCGETC" USING EXP-CONTROL EXP-REQUEST EXP-CONTENT
           MOVE RETURN-CODE TO WS-RC
           PERFORM CHECK-RC
           MOVE "EXPCGETC 58: return code 4 and TRUNC" TO WS-WHAT
           IF WS-RC = 4 AND EXP-CON-TRUNC > 0
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           MOVE "a long name is cut at a whole character" TO WS-WHAT
           IF EXP-CON-NAME(1:2) = X"C384"
              AND EXP-CON-NAME(253:2) = X"C384"
              AND EXP-CON-NAME(255:1) = SPACE
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           MOVE "a long list keeps its OCCURS" TO WS-WHAT
           IF EXP-CON-LANGUAGES-CNT = 8
              AND EXP-CON-LANGUAGES(8) = "rus-RU"
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           MOVE "the field table keeps 32 fields" TO WS-WHAT
           IF EXP-CON-FLD-CNT = 32
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           MOVE 0 TO WS-BODY
           PERFORM VARYING WS-I FROM 1 BY 1 UNTIL WS-I > 32
               IF EXP-CON-FLD-NAME(WS-I) = "body"
                   MOVE WS-I TO WS-BODY
               END-IF
           END-PERFORM
           MOVE "rich text: its plain text, cut" TO WS-WHAT
           IF WS-BODY > 0
              AND EXP-CON-FLD-IS-CUT(WS-BODY)
              AND EXP-CON-FLD-LEN(WS-BODY) > 512
              AND EXP-CON-FLD-TEXT(WS-BODY)(1:14) = "Paragraph 001:"
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           MOVE "numbers, booleans, lists, objects as text" TO WS-WHAT
           IF EXP-CON-FLD-NAME(3) = "price"
              AND EXP-CON-FLD-TEXT(3) = '{"price":12.5,"incVat":14.875}'
              AND EXP-CON-FLD-TEXT(4) = "a; b; c"
              AND EXP-CON-FLD-TEXT(5) = "true"
              AND EXP-CON-FLD-KIND(5) = "boolean"
              AND EXP-CON-FLD-TEXT(6) = "7"
              AND EXP-CON-FLD-KIND(6) = "number"
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF.

       TEST-FIELD-TEXT.
           INITIALIZE EXP-FIELD-TEXT
           MOVE "body" TO EXP-FTX-NAME
           MOVE 0 TO EXP-FTX-OFFSET WS-CHUNKS WS-SUM
           MOVE 0 TO WS-ITEM
           MOVE "Y" TO EXP-FTX-MORE
           PERFORM UNTIL NOT EXP-FTX-MORE-YES OR WS-CHUNKS > 50
               CALL "EXPCFTXT" USING BY REFERENCE EXP-CONTROL
                   BY VALUE WS-ITEM BY REFERENCE EXP-FIELD-TEXT
               MOVE RETURN-CODE TO WS-RC
               IF WS-RC NOT = 0
                   MOVE "N" TO EXP-FTX-MORE
               ELSE
                   IF WS-CHUNKS = 0
                       MOVE EXP-FTX-CHUNK(1:17) TO WS-FIRST
                   END-IF
                   ADD 1 TO WS-CHUNKS
                   ADD EXP-FTX-CHUNK-LEN TO WS-SUM EXP-FTX-OFFSET
               END-IF
           END-PERFORM
           MOVE "EXPCFTXT reads the whole rich text" TO WS-WHAT
           IF WS-RC = 0 AND WS-CHUNKS >= 4
              AND WS-SUM = EXP-FTX-TOTAL-LEN
              AND WS-FIRST = "Paragraph 001: Gr"
              AND EXP-FTX-KIND = "object"
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           MOVE "nothing" TO EXP-FTX-NAME
           MOVE 0 TO EXP-FTX-OFFSET
           CALL "EXPCFTXT" USING BY REFERENCE EXP-CONTROL
               BY VALUE WS-ITEM BY REFERENCE EXP-FIELD-TEXT
           MOVE RETURN-CODE TO WS-RC
           MOVE "EXPCFTXT of an unknown field ends with 8" TO WS-WHAT
           IF WS-RC = 8 PERFORM PASSED ELSE PERFORM FAILED END-IF.

       TEST-OTHER-READS.
           INITIALIZE EXP-REQUEST
           MOVE "r58" TO EXP-REQ-REMOTE-ID
           CALL "EXPCGETR" USING EXP-CONTROL EXP-REQUEST EXP-CONTENT
           MOVE RETURN-CODE TO WS-RC
           MOVE "EXPCGETR by remote id" TO WS-WHAT
           IF WS-RC = 4 AND EXP-CON-ID = 58
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           INITIALIZE EXP-REQUEST
           MOVE 59 TO EXP-REQ-LOCATION-ID
           CALL "EXPCGETL" USING EXP-CONTROL EXP-REQUEST EXP-CONTENT
           MOVE RETURN-CODE TO WS-RC
           MOVE "EXPCGETL by location" TO WS-WHAT
           IF WS-RC = 0 AND EXP-CON-ID = 57
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           INITIALIZE EXP-REQUEST
           MOVE "/about/company" TO EXP-REQ-PATH
           CALL "EXPCRSLV" USING EXP-CONTROL EXP-REQUEST EXP-CONTENT
           MOVE RETURN-CODE TO WS-RC
           MOVE "EXPCRSLV by URL alias" TO WS-WHAT
           IF WS-RC = 0 AND EXP-CON-ID = 57
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF.

       TEST-LIST.
           INITIALIZE EXP-REQUEST
           MOVE 2 TO EXP-REQ-LOCATION-ID
           CALL "EXPCLIST" USING EXP-CONTROL EXP-REQUEST EXP-PAGE
           MOVE RETURN-CODE TO WS-RC
           PERFORM CHECK-RC
           MOVE "EXPCLIST: the first page" TO WS-WHAT
           IF WS-RC = 0 AND EXP-PAG-ITEMS-CNT = 2
              AND EXP-PAG-TOTAL = 42
              AND EXP-PAG-NEXT-CURSOR = "ZXhwOjk="
              AND EXP-ITM-ID(1) = 57
              AND EXP-ITM-NAME(2) = "Second"
              AND EXP-ITM-LOC-ID(1) = 59
              AND EXP-ITM-FLD-TEXT(1, 1) = "Hello"
              AND EXP-PAG-LNK-PREV = SPACES
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           MOVE 2 TO WS-ITEM
           INITIALIZE EXP-FIELD-TEXT
           MOVE "title" TO EXP-FTX-NAME
           CALL "EXPCFTXT" USING BY REFERENCE EXP-CONTROL
               BY VALUE WS-ITEM BY REFERENCE EXP-FIELD-TEXT
           MOVE RETURN-CODE TO WS-RC
           MOVE "EXPCFTXT of item 2 of the page" TO WS-WHAT
           IF WS-RC = 0 AND EXP-FTX-TOTAL-LEN > 0
              AND NOT EXP-FTX-MORE-YES
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           MOVE EXP-PAG-NEXT-CURSOR TO EXP-REQ-CURSOR
           CALL "EXPCLIST" USING EXP-CONTROL EXP-REQUEST EXP-PAGE
           MOVE RETURN-CODE TO WS-RC
           MOVE "EXPCLIST: the last page by cursor" TO WS-WHAT
           IF WS-RC = 0 AND EXP-PAG-ITEMS-CNT = 2
              AND EXP-PAG-NEXT-CURSOR = SPACES
              AND EXP-PAG-OFFSET = 2
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF.

       TEST-SEARCH.
           INITIALIZE EXP-REQUEST
           MOVE "hello world" TO EXP-REQ-Q
           MOVE 2 TO EXP-REQ-PARENT-LOCATION-ID
           MOVE 5 TO EXP-REQ-LIMIT
           CALL "EXPCSRCH" USING EXP-CONTROL EXP-REQUEST EXP-PAGE
           MOVE RETURN-CODE TO WS-RC
           MOVE "EXPCSRCH" TO WS-WHAT
           IF WS-RC = 0 AND EXP-PAG-ITEMS-CNT = 2
              AND EXP-ITM-CLASS-IDENTIFIER(1) = "article"
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF.

       TEST-CLASS.
           INITIALIZE EXP-REQUEST
           MOVE "article" TO EXP-REQ-IDENTIFIER
           CALL "EXPCCLAS" USING EXP-CONTROL EXP-REQUEST EXP-CLASS
           MOVE RETURN-CODE TO WS-RC
           MOVE "EXPCCLAS" TO WS-WHAT
           IF WS-RC = 0 AND EXP-CLS-NAME = "Article"
              AND EXP-CLS-CONTAINER-NO
              AND EXP-CLS-FIELDS-CNT = 3
              AND EXP-CLF-IDENTIFIER(3) = "category"
              AND EXP-CLF-REQUIRED-YES(1)
              AND EXP-CLF-OPTIONS-CNT(3) = 2
              AND EXP-CLO-NAME(3, 2) = "Blog"
              AND EXP-CLO-ID(3, 2) = 1
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF.

       TEST-POST.
           INITIALIZE EXP-REQUEST
           MOVE 57 TO EXP-REQ-OBJECT-ID
           MOVE '{"fromVersion":3,"language":"eng-GB"}' TO EXP-REQ-BODY
           CALL "EXPCDNEW" USING EXP-CONTROL EXP-REQUEST
               EXP-EDIT-VERSION
           MOVE RETURN-CODE TO WS-RC
           PERFORM CHECK-RC
           MOVE "EXPCDNEW: a POST with a JSON body" TO WS-WHAT
           IF WS-RC = 0 AND EXP-EVR-OBJECT-ID = 57
              AND EXP-EVR-VERSION = 4
              AND EXP-EVR-STATUS = "draft"
              AND EXP-EVR-MINE-YES
              AND EXP-EVR-LANGUAGES-CNT = 1
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           INITIALIZE EXP-REQUEST
           MOVE 57 TO EXP-REQ-OBJECT-ID
           MOVE 4 TO EXP-REQ-VERSION
           CALL "EXPCDPUB" USING EXP-CONTROL EXP-REQUEST
               EXP-SCHEDULE-RESULT
           MOVE RETURN-CODE TO WS-RC
           MOVE "EXPCDPUB: a POST without a body" TO WS-WHAT
           IF WS-RC = 0 AND EXP-ESR-STATUS = "published"
              AND EXP-ESR-DEFERRED-NO
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF.

       TEST-PROBLEM.
           INITIALIZE EXP-REQUEST
           MOVE "content/read, content/edit" TO EXP-REQ-FUNCTIONS
           CALL "EXPCACHK" USING EXP-CONTROL EXP-REQUEST
               EXP-ACCESS-CHECKS
           MOVE RETURN-CODE TO WS-RC
           PERFORM CHECK-RC
           MOVE "EXPCACHK: a 403 problem ends with 8" TO WS-WHAT
           IF WS-RC = 8 AND EXP-CTL-HTTP-STATUS = 403
              AND EXP-CTL-PROBLEM-CODE = "forbidden"
              AND EXP-CTL-PROBLEM-TYPE = "about:blank"
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF.

       TEST-CLOSE.
           CALL "EXPCCLOS" USING EXP-CONTROL
           MOVE RETURN-CODE TO WS-RC
           MOVE "EXPCCLOS" TO WS-WHAT
           IF WS-RC = 0 AND EXP-CTL-HANDLE = 0
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           CALL "EXPCVERS" USING EXP-CONTROL EXP-REQUEST EXP-VERSION
           MOVE RETURN-CODE TO WS-RC
           MOVE "a call after EXPCCLOS ends with 16" TO WS-WHAT
           IF WS-RC = 16 PERFORM PASSED ELSE PERFORM FAILED END-IF.

       TEST-LATIN1.
           INITIALIZE EXP-CONTROL
           MOVE WS-URL TO EXP-CTL-BASE-URL
           MOVE "LATIN1" TO EXP-CTL-CHARSET
           CALL "EXPCOPEN" USING EXP-CONTROL
           INITIALIZE EXP-REQUEST
           MOVE 58 TO EXP-REQ-CONTENT-ID
           CALL "EXPCGETC" USING EXP-CONTROL EXP-REQUEST EXP-CONTENT
           MOVE RETURN-CODE TO WS-RC
           MOVE "CHARSET LATIN1: one byte per character" TO WS-WHAT
           IF WS-RC = 4 AND EXP-CON-NAME(1:1) = X"C4"
              AND EXP-CON-NAME(200:1) = X"C4"
              AND EXP-CON-NAME(201:1) = SPACE
               PERFORM PASSED
           ELSE
               PERFORM FAILED
           END-IF
           CALL "EXPCCLOS" USING EXP-CONTROL.
