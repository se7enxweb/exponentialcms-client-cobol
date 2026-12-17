      *****************************************************************
      * EXPZCFG - reads the settings of a job step from DD SYSIN, one
      * KEY=VALUE per card, into EXPZ-HTTP (copy EXPZHPRM) and the
      * language: HOST=https://www.example.com  APIROOT=/api/content/v1
      * KEYRING=  APIKEY=  SITEACCESS=  TIMEOUT=30  LANG=eng-GB
      * TRACE=Y. A card starting with * is a comment.
      * CALL "EXPZCFG" USING EXPZ-HTTP ZC-LANG; RETURN-CODE 16 when
      * SYSIN cannot be read or HOST is missing.
      * Not tested on a mainframe (zos/README.md).
      * Licensed MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
      * (REUSE.toml).
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EXPZCFG.
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT CARD-FILE ASSIGN TO SYSIN
               FILE STATUS IS ZC-FS.
       DATA DIVISION.
       FILE SECTION.
       FD  CARD-FILE RECORDING MODE F.
       01  CARD                        PIC X(80).
       WORKING-STORAGE SECTION.
       01  ZC-FS                       PIC XX.
       01  ZC-KEY                      PIC X(16).
       01  ZC-VALUE                    PIC X(80).
       01  ZC-EOF                      PIC X VALUE "N".
       01  ZC-POS                      PIC 9(4) BINARY.
       LINKAGE SECTION.
       COPY EXPZHPRM.
       01  ZC-LANG                     PIC X(16).
       PROCEDURE DIVISION USING EXPZ-HTTP ZC-LANG.
       MAIN-PARA.
           MOVE SPACES TO EXPZ-H-HOST EXPZ-H-KEYRING EXPZ-H-API-KEY
               EXPZ-H-SITEACCESS EXPZ-H-PATH ZC-LANG
           MOVE "/api/content/v1" TO EXPZ-H-API-ROOT
           MOVE 30 TO EXPZ-H-TIMEOUT
           MOVE "N" TO EXPZ-H-TRACE
           MOVE 0 TO RETURN-CODE
           OPEN INPUT CARD-FILE
           IF ZC-FS NOT = "00"
               MOVE 16 TO RETURN-CODE
               GOBACK
           END-IF
           PERFORM UNTIL ZC-EOF = "Y"
               READ CARD-FILE
                   AT END MOVE "Y" TO ZC-EOF
                   NOT AT END PERFORM CARD-PARA
               END-READ
           END-PERFORM
           CLOSE CARD-FILE
           IF EXPZ-H-HOST = SPACES
               MOVE 16 TO RETURN-CODE
           END-IF
           GOBACK.

       CARD-PARA.
           IF CARD(1:1) NOT = "*" AND CARD NOT = SPACES
               MOVE SPACES TO ZC-KEY ZC-VALUE
               MOVE 0 TO ZC-POS
               INSPECT CARD TALLYING ZC-POS
                   FOR CHARACTERS BEFORE INITIAL "="
               IF ZC-POS > 0 AND ZC-POS < 79
                   MOVE CARD(1:ZC-POS) TO ZC-KEY
                   MOVE CARD(ZC-POS + 2:) TO ZC-VALUE
               END-IF
               EVALUATE ZC-KEY
                   WHEN "HOST"       MOVE ZC-VALUE TO EXPZ-H-HOST
                   WHEN "APIROOT"    MOVE ZC-VALUE TO EXPZ-H-API-ROOT
                   WHEN "KEYRING"    MOVE ZC-VALUE TO EXPZ-H-KEYRING
                   WHEN "APIKEY"     MOVE ZC-VALUE TO EXPZ-H-API-KEY
                   WHEN "SITEACCESS" MOVE ZC-VALUE TO EXPZ-H-SITEACCESS
                   WHEN "TIMEOUT"
                       COMPUTE EXPZ-H-TIMEOUT =
                           FUNCTION NUMVAL(ZC-VALUE)
                   WHEN "LANG"       MOVE ZC-VALUE TO ZC-LANG
                   WHEN "TRACE"      MOVE ZC-VALUE TO EXPZ-H-TRACE
               END-EVALUATE
           END-IF.
