//EXPZREAD JOB (ACCT),'EXPONENTIAL READ',CLASS=A,MSGCLASS=X,
//         NOTIFY=&SYSUID
//*********************************************************************
//* Reads content 57 and writes it to EXPRPT. Return code: 0 done,
//* 4 a value was cut, 8 refused (404, 401), 12 no answer, 16 input.
//* KEYRING: a SAF key ring of the job's user holding the CA that
//* signed the site's certificate (RACDCERT ID(user) CONNECT(CERTAUTH
//* LABEL('...') RING(EXPRING))); leave it out under AT-TLS.
//* Not tested on a mainframe: see zos/README.md.
//*********************************************************************
//READ     EXEC PGM=EXPZREAD,PARM='57'
//STEPLIB  DD DISP=SHR,DSN=YOUR.HLQ.EXPCOBOL.LOAD
//SYSOUT   DD SYSOUT=*
//EXPRPT   DD SYSOUT=*,DCB=(RECFM=FB,LRECL=132)
//SYSIN    DD *
* The site and the settings, one KEY=VALUE per card
HOST=https://www.example.com
APIROOT=/api/content/v1
KEYRING=EXPRING
LANG=eng-GB
TIMEOUT=30
/*
