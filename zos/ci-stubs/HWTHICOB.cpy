      *****************************************************************
      * HWTHICOB - A STAND-IN FOR THE CI SYNTAX CHECK ONLY. NOT IBM'S
      * COPYBOOK: it declares the names the z/OS programs use, with
      * placeholder values (0), so cobc -fsyntax-only -std=ibm can
      * check them off the mainframe. Never use it on z/OS: compile
      * with IBM's HWTHICOB from SYS1.MACLIB (zos/jcl/COMPILE.jcl).
      *****************************************************************
       01  HWTH-OK                            PIC 9(9) BINARY VALUE 0.
       01  HWTH-NOFORCE                       PIC 9(9) BINARY VALUE 0.
       01  HWTH-HANDLETYPE-CONNECTION         PIC 9(9) BINARY VALUE 0.
       01  HWTH-HANDLETYPE-HTTPREQUEST        PIC 9(9) BINARY VALUE 0.
       01  HWTH-OPT-URI                       PIC 9(9) BINARY VALUE 0.
       01  HWTH-OPT-USE-SSL                   PIC 9(9) BINARY VALUE 0.
       01  HWTH-SSL-USE                       PIC 9(9) BINARY VALUE 0.
       01  HWTH-OPT-SSLKEYTYPE                PIC 9(9) BINARY VALUE 0.
       01  HWTH-SSLKEYTYPE-KEYRINGNAME        PIC 9(9) BINARY VALUE 0.
       01  HWTH-OPT-SSLKEY                    PIC 9(9) BINARY VALUE 0.
       01  HWTH-OPT-SNDTIMEOUTVAL             PIC 9(9) BINARY VALUE 0.
       01  HWTH-OPT-RCVTIMEOUTVAL             PIC 9(9) BINARY VALUE 0.
       01  HWTH-OPT-VERBOSE                   PIC 9(9) BINARY VALUE 0.
       01  HWTH-VERBOSE-ON                    PIC 9(9) BINARY VALUE 0.
       01  HWTH-OPT-REQUESTMETHOD             PIC 9(9) BINARY VALUE 0.
       01  HWTH-HTTP-REQUEST-GET              PIC 9(9) BINARY VALUE 0.
       01  HWTH-OPT-TRANSLATE-RESPBODY        PIC 9(9) BINARY VALUE 0.
       01  HWTH-XLATE-RESPBODY-NONE           PIC 9(9) BINARY VALUE 0.
       01  HWTH-OPT-RESPONSEBODY-EXIT         PIC 9(9) BINARY VALUE 0.
       01  HWTH-OPT-RESPONSEBODY-USERDATA     PIC 9(9) BINARY VALUE 0.
       01  HWTH-SLST-FREE                     PIC 9(9) BINARY VALUE 0.
       01  HWTH-SLST-NEW                      PIC 9(9) BINARY VALUE 0.
       01  HWTH-SLST-APPEND                   PIC 9(9) BINARY VALUE 0.
       01  HWTH-OPT-HTTPHEADERS               PIC 9(9) BINARY VALUE 0.
