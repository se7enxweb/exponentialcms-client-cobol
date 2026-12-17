//EXPZCOMP JOB (ACCT),'EXPONENTIAL COBOL',CLASS=A,MSGCLASS=X,
//         NOTIFY=&SYSUID
//*********************************************************************
//* Compiles and links the z/OS programs of exponentialcms-client-cobol
//* with Enterprise COBOL 6 (IGYWCL). Change the data set names:
//*   &HLQ..EXPCOBOL.SOURCE  zos/cobol/*.cbl, one member each
//*                          (EXPZHTTP EXPZRBDY EXPZJSON EXPZCFG
//*                           EXPZREAD EXPZLIST)
//*   &HLQ..EXPCOBOL.COPY    copy/*.cpy and zos/copy/*.cpy (EXPCONT
//*                          EXPPAGE ... EXPZHPRM EXPZJPRM), FB 80
//*   &HLQ..EXPCOBOL.LOAD    the load library (PDSE)
//* SYS1.MACLIB holds IBM's HWTHICOB and HWTJICOB; SYS1.CSSLIB the
//* callable service stubs of HWTHTTP and HWTJSON (z/OS 2.2 and later).
//* Upload the sources as text: ASCII to EBCDIC IBM-1047.
//* Not tested on a mainframe: see zos/README.md.
//*********************************************************************
//         SET HLQ=YOUR.HLQ
//*
//SUB      PROC MEM=
//COB      EXEC IGYWC,PARM.COBOL='LIB,RENT,CODEPAGE(1047)'
//COBOL.SYSIN  DD DISP=SHR,DSN=&HLQ..EXPCOBOL.SOURCE(&MEM)
//COBOL.SYSLIB DD DISP=SHR,DSN=&HLQ..EXPCOBOL.COPY
//             DD DISP=SHR,DSN=SYS1.MACLIB
//COBOL.SYSLIN DD DSN=&&OBJ(&MEM),DISP=(MOD,PASS),
//             UNIT=SYSDA,SPACE=(TRK,(10,10,10)),DSNTYPE=LIBRARY
//         PEND
//*
//HTTP     EXEC SUB,MEM=EXPZHTTP
//RBDY     EXEC SUB,MEM=EXPZRBDY
//JSON     EXEC SUB,MEM=EXPZJSON
//CFG      EXEC SUB,MEM=EXPZCFG
//READ     EXEC SUB,MEM=EXPZREAD
//LIST     EXEC SUB,MEM=EXPZLIST
//*
//LKED     EXEC PGM=IEWL,PARM='LIST,MAP,XREF,RENT'
//SYSPRINT DD SYSOUT=*
//SYSLIB   DD DISP=SHR,DSN=CEE.SCEELKED
//         DD DISP=SHR,DSN=SYS1.CSSLIB
//OBJ      DD DSN=&&OBJ,DISP=(OLD,DELETE)
//SYSLMOD  DD DISP=SHR,DSN=&HLQ..EXPCOBOL.LOAD
//SYSLIN   DD *
  INCLUDE OBJ(EXPZREAD)
  INCLUDE OBJ(EXPZHTTP)
  INCLUDE OBJ(EXPZRBDY)
  INCLUDE OBJ(EXPZJSON)
  INCLUDE OBJ(EXPZCFG)
  ENTRY EXPZREAD
  NAME EXPZREAD(R)
  INCLUDE OBJ(EXPZLIST)
  INCLUDE OBJ(EXPZHTTP)
  INCLUDE OBJ(EXPZRBDY)
  INCLUDE OBJ(EXPZJSON)
  INCLUDE OBJ(EXPZCFG)
  ENTRY EXPZLIST
  NAME EXPZLIST(R)
/*
