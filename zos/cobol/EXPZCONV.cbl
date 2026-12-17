      *****************************************************************
      * EXPZCONV - converts the answer in EXPZ-BODY from UTF-8 to EBCDIC
      * (IBM-1047) in place, with FUNCTION NATIONAL-OF (CCSID 1208,
      * UTF-8) and FUNCTION DISPLAY-OF (CCSID 1047). A character that
      * 1047 cannot hold becomes the substitute character X'3F'.
      * Change 1047 here for another EBCDIC code page (zos/README.md).
      * Enterprise COBOL only: GnuCOBOL 3.1 has neither intrinsic, so
      * the CI syntax check leaves this member out.
      * Not tested on a mainframe (zos/README.md).
      * Licensed MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
      * (REUSE.toml).
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EXPZCONV.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  ZV-CHARS                    PIC 9(9) BINARY.
       01  ZV-EBCDIC                   PIC X(524288).
       LINKAGE SECTION.
       COPY EXPZHPRM.
       PROCEDURE DIVISION USING EXPZ-BODY.
       MAIN-PARA.
           IF EXPZ-B-LEN > 0
               COMPUTE ZV-CHARS = FUNCTION LENGTH(FUNCTION NATIONAL-OF(
                   EXPZ-B-DATA(1:EXPZ-B-LEN), 1208))
               MOVE FUNCTION DISPLAY-OF(FUNCTION NATIONAL-OF(
                   EXPZ-B-DATA(1:EXPZ-B-LEN), 1208), 1047) TO ZV-EBCDIC
               MOVE ZV-EBCDIC(1:ZV-CHARS) TO EXPZ-B-DATA(1:ZV-CHARS)
               MOVE ZV-CHARS TO EXPZ-B-LEN
           END-IF
           GOBACK.
