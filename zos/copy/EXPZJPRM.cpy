      *****************************************************************
      * EXPZJPRM - the parameters of EXPZJSON (z/OS): one step of
      * reading a parsed answer with the toolkit's JSON parser
      * (HWTJSON). Set EXPZ-J-FUNC and the inputs, CALL "EXPZJSON"
      * USING EXPZ-JSON EXPZ-BODY.
      *   INIT     start a parser            PARSE  parse EXPZ-BODY
      *   MEMBER   the member EXPZ-J-NAME of the object EXPZ-J-HANDLE
      *            (0: the root) into EXPZ-J-RESULT, 0 when absent
      *   TYPE     the type of EXPZ-J-HANDLE into EXPZ-J-TYPE
      *   TEXT     a string or number EXPZ-J-HANDLE into EXPZ-J-TEXT
      *            (and EXPZ-J-NUMBER for a number)
      *   BOOLEAN  Y or N into EXPZ-J-TEXT(1:1)
      *   COUNT    the entries of an object or array
      *   ELEMENT  the element EXPZ-J-INDEX (0 first) of an array
      *   ENTRY    the member EXPZ-J-INDEX of an object: its name
      *            into EXPZ-J-NAME, its value into EXPZ-J-RESULT
      *   TERM     end the parser
      * Licensed MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
      * (REUSE.toml).
      *****************************************************************
       01  EXPZ-JSON.
           05 EXPZ-J-FUNC              PIC X(8).
           05 EXPZ-J-PARSER            PIC X(12).
           05 EXPZ-J-HANDLE            PIC 9(9) BINARY.
           05 EXPZ-J-NAME              PIC X(64).
           05 EXPZ-J-INDEX             PIC 9(9) BINARY.
           05 EXPZ-J-RESULT            PIC 9(9) BINARY.
           05 EXPZ-J-TYPE              PIC X(8).
           05 EXPZ-J-COUNT             PIC 9(9) BINARY.
           05 EXPZ-J-TEXT-LEN          PIC 9(9) BINARY.
           05 EXPZ-J-TEXT              PIC X(1024).
           05 EXPZ-J-NUMBER            PIC S9(11) SIGN LEADING
                                       SEPARATE.
      *    out: 0 done, 8 not found or of another type, 12 the
      *    parser failed (EXPZ-J-DIAG says why)
           05 EXPZ-J-RC                PIC 9(4).
           05 EXPZ-J-DIAG              PIC X(128).
