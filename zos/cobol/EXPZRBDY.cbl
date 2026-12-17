      *****************************************************************
      * EXPZRBDY - the response body exit of EXPZHTTP (HWTHTTP option
      * HWTH-OPT-RESPONSEBODY-EXIT): appends the bytes of the answer
      * to EXPZ-BODY, whose address EXPZHTTP passed as the user data.
      * Not tested on a mainframe (zos/README.md).
      * Licensed MIT OR LGPL-2.1-or-later OR GPL-2.0-or-later
      * (REUSE.toml).
      *****************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. EXPZRBDY.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  ZR-ROOM                     PIC 9(9) BINARY.
       01  ZR-TAKE                     PIC 9(9) BINARY.
       LINKAGE SECTION.
       01  LS-RESP-LINE                PIC X(256).
       01  LS-EXIT-FLAGS               PIC 9(9) BINARY.
       01  LS-BODY-PTR                 POINTER.
       01  LS-BODY-LEN                 PIC 9(9) BINARY.
       01  LS-USER-PTR                 POINTER.
       01  LS-USER-LEN                 PIC 9(9) BINARY.
       01  LS-CHUNK                    PIC X(524288).
       01  LS-USER-BODY-PTR            POINTER.
       COPY EXPZHPRM.
       PROCEDURE DIVISION USING LS-RESP-LINE LS-EXIT-FLAGS
           LS-BODY-PTR LS-BODY-LEN LS-USER-PTR LS-USER-LEN.
       MAIN-PARA.
           SET ADDRESS OF LS-USER-BODY-PTR TO LS-USER-PTR
           SET ADDRESS OF EXPZ-BODY TO LS-USER-BODY-PTR
           SET ADDRESS OF LS-CHUNK TO LS-BODY-PTR
           COMPUTE ZR-ROOM = LENGTH OF EXPZ-B-DATA - EXPZ-B-LEN
           MOVE LS-BODY-LEN TO ZR-TAKE
           IF ZR-TAKE > ZR-ROOM
               MOVE ZR-ROOM TO ZR-TAKE
               MOVE "Y" TO EXPZ-B-OVER
           END-IF
           IF ZR-TAKE > 0
               MOVE LS-CHUNK(1:ZR-TAKE)
                   TO EXPZ-B-DATA(EXPZ-B-LEN + 1:ZR-TAKE)
               ADD ZR-TAKE TO EXPZ-B-LEN
           END-IF
           MOVE 0 TO RETURN-CODE
           GOBACK.
