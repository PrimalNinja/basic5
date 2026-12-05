;; errors.asm - BASIC's error numbers (as BASIC 1.1)

E_NEXT          equ     1
E_SYNTAX        equ     2
E_RETURN        equ     3
E_DATA          equ     4
E_IMPROPER      equ     5
E_OVERFLOW      equ     6
E_MEMORY        equ     7
E_LINE          equ     8
E_SUBSCRIPT     equ     9
E_DIMMED        equ     10
E_DIV0          equ     11
E_DIRECT        equ     12
E_TYPE          equ     13
E_STRSPACE      equ     14
E_STRLONG       equ     15
E_COMPLEX       equ     16
E_CONT          equ     17
E_FN            equ     18
E_RESUME_MISS   equ     19
E_RESUME        equ     20
E_DIRECT_FOUND  equ     21
E_OPERAND       equ     22
E_LINE_LONG     equ     23
E_EOF           equ     24
E_FILETYPE      equ     25
E_NEXT_MISS     equ     26
E_OPEN          equ     27
E_UNKNOWN_CMD   equ     28
E_WEND_MISS     equ     29
E_WEND          equ     30
E_NOT_OPEN      equ     31
E_FILE          equ     32
E_TAG_NOT_FOUND equ     33              ;BASIC5's own: the data memory
E_TAG_EXISTS    equ     34
E_DATA_FULL     equ     35
E_ENDIF_MISSING equ     36
E_DATA_INUSE    equ     37
E_KEY           equ     38              ;ROM D's (KEY and DATA's network words): its text is at ZMSG
E_BREAK         equ     $ff             ;not an error number: "Break"

