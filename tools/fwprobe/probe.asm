; probe the 6128 firmware maths jumpblock: results stored at &9000 on
        org     $8000
OUT     equ     $9000
INTEGER_TO_REAL equ $BD64
BINARY_TO_REAL equ $BD67
REAL_TO_INTEGER equ $BD6A
REAL_TO_BINARY equ $BD6D
REAL_FIX equ $BD70
REAL_INT equ $BD73
REAL_PREP equ $BD76
REAL_10A equ $BD79
REAL_ADD equ $BD7C
REAL_RND equ $BD7F
REAL_RSUB equ $BD82
REAL_MUL equ $BD85
REAL_DIV equ $BD88
REAL_CMP equ $BD8E
REAL_NEG equ $BD91
REAL_SGN equ $BD94
REAL_PI equ $BD9A
REAL_SQR equ $BD9D
REAL_POW equ $BDA0
REAL_5B equ $BDB8
start:
        ld      hl,OUT
        ld      (outp),hl
        ; T1: INTEGER_TO_REAL HL=1234 A=0 DE=r1
        ld      hl,1234
        xor     a
        ld      de,r1
        call    INTEGER_TO_REAL
        call    save            ; regs after
        ld      hl,r1
        call    save5
        ; T2: INTEGER_TO_REAL HL=1234 A=$80 DE=r2
        ld      hl,1234
        ld      a,$80
        ld      de,r2
        call    INTEGER_TO_REAL
        call    save
        ld      hl,r2
        call    save5
        ; T3: REAL_TO_INTEGER HL=r2 (-1234)
        ld      hl,r2
        call    REAL_TO_INTEGER
        call    save
        ; T4: ADD: HL=r1 DE=r3 (r3 = 1234 too) → 
        ld      hl,1000
        xor     a
        ld      de,r3
        call    INTEGER_TO_REAL
        ld      hl,r1
        ld      de,r3
        call    REAL_ADD
        call    save
        ld      hl,r1
        call    save5           ; r1 should be 2234?
        ld      hl,r3
        call    save5
        ; T5: DIV: HL=r1 (2234) DE=r3 (1000)
        ld      hl,r1
        ld      de,r3
        call    REAL_DIV
        call    save
        ld      hl,r1
        call    save5
        ld      hl,r1
        call    REAL_TO_INTEGER   ; 2 ?
        call    save
        ; T6: RSUB HL=r4(5) DE=r5(3)
        ld      hl,5
        xor     a
        ld      de,r4
        call    INTEGER_TO_REAL
        ld      hl,3
        xor     a
        ld      de,r5
        call    INTEGER_TO_REAL
        ld      hl,r4
        ld      de,r5
        call    REAL_RSUB
        call    save
        ld      hl,r4
        call    REAL_TO_INTEGER
        call    save            ; HL magnitude, A sign
        ; T7: CMP HL=r5(3) vs DE=r3(1000)
        ld      hl,r5
        ld      de,r3
        call    REAL_CMP
        call    save
        ld      hl,r3
        ld      de,r5
        call    REAL_CMP
        call    save
        ; T8: SGN of r2 (-1234)
        ld      hl,r2
        call    REAL_SGN
        call    save
        ; T9: PREP for decimal of r6 = 1234 (fresh)
        ld      hl,1234
        xor     a
        ld      de,r6
        call    INTEGER_TO_REAL
        ld      hl,r6
        call    REAL_PREP
        call    save
        ld      hl,r6
        call    save5
        ; T10: 10A: r7=3, A=2 -> 300
        ld      hl,3
        xor     a
        ld      de,r7
        call    INTEGER_TO_REAL
        ld      hl,r7
        ld      a,2
        call    REAL_10A
        call    save
        ld      hl,r7
        call    REAL_TO_INTEGER
        call    save
        ; T11: REAL_TO_BINARY of r7 (300)
        ld      hl,r7
        call    REAL_TO_BINARY
        call    save
        ld      hl,r7
        call    save5
        ; T12: PREP of 0.5 : r8 = 1/2
        ld      hl,1
        xor     a
        ld      de,r8
        call    INTEGER_TO_REAL
        ld      hl,2
        xor     a
        ld      de,r9
        call    INTEGER_TO_REAL
        ld      hl,r8
        ld      de,r9
        call    REAL_DIV
        ld      hl,r8
        call    REAL_PREP
        call    save
        ld      hl,r8
        call    save5
        ; T13: PREP of PI
        ld      hl,r9
        call    REAL_PI
        ld      hl,r9
        call    REAL_PREP
        call    save
        ld      hl,r9
        call    save5
        ret
save:   ; store AF BC DE HL (8 bytes) at (outp)
        push    hl
        push    de
        push    bc
        push    af
        ld      hl,(outp)
        ld      b,4
sv1:    pop     de
        ld      (hl),e
        inc     hl
        ld      (hl),d
        inc     hl
        djnz    sv1
        ld      (outp),hl
        ; restore: values gone from stack; reload not needed
        ret
save5:  push    bc
        push    de
        ld      de,(outp)
        ld      bc,5
        ldir
        inc     de
        inc     de
        inc     de
        ld      (outp),de
        pop     de
        pop     bc
        ret
outp: dw 0
r1: ds 5
r2: ds 5
r3: ds 5
r4: ds 5
r5: ds 5
r6: ds 5
r7: ds 5
r8: ds 5
r9: ds 5
