      *****************************************************************
      * HWTJICOB - A STAND-IN FOR THE CI SYNTAX CHECK ONLY. NOT IBM'S
      * COPYBOOK: it declares the names the z/OS programs use, with
      * placeholder values (0), so cobc -fsyntax-only -std=ibm can
      * check them off the mainframe. Never use it on z/OS: compile
      * with IBM's HWTJICOB from SYS1.MACLIB (zos/jcl/COMPILE.jcl).
      *****************************************************************
       01  HWTJ-OK                            PIC 9(9) BINARY VALUE 0.
       01  HWTJ-NOFORCE                       PIC 9(9) BINARY VALUE 0.
       01  HWTJ-SEARCHTYPE-OBJECT             PIC 9(9) BINARY VALUE 0.
       01  HWTJ-STRING-TYPE                   PIC 9(9) BINARY VALUE 0.
       01  HWTJ-NUMBER-TYPE                   PIC 9(9) BINARY VALUE 0.
       01  HWTJ-BOOLEAN-TYPE                  PIC 9(9) BINARY VALUE 0.
       01  HWTJ-OBJECT-TYPE                   PIC 9(9) BINARY VALUE 0.
       01  HWTJ-ARRAY-TYPE                    PIC 9(9) BINARY VALUE 0.
       01  HWTJ-TRUE                          PIC X VALUE X"01".
