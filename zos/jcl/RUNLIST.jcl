//EXPZLIST JOB (ACCT),'EXPONENTIAL LIST',CLASS=A,MSGCLASS=X,
//         NOTIFY=&SYSUID
//*********************************************************************
//* Lists the children of location 2 (all pages) to a data set.
//* APIKEY: an API key of the site (expk_...) for content that is not
//* public; keep the job's SYSIN protected when it holds one.
//* Not tested on a mainframe: see zos/README.md.
//*********************************************************************
//LIST     EXEC PGM=EXPZLIST,PARM='2'
//STEPLIB  DD DISP=SHR,DSN=YOUR.HLQ.EXPCOBOL.LOAD
//SYSOUT   DD SYSOUT=*
//EXPRPT   DD DSN=YOUR.HLQ.EXPCOBOL.CHILDREN,DISP=(NEW,CATLG),
//            UNIT=SYSDA,SPACE=(TRK,(15,15)),
//            DCB=(RECFM=FB,LRECL=132,BLKSIZE=0)
//SYSIN    DD *
HOST=https://www.example.com
KEYRING=EXPRING
/*
