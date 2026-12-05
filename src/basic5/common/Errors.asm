;; Errors.asm - in both ROMs (each has its own copy)
byte_following_call_is_error_code:  ; 1.1: &CB45
        ex      (sp),hl
        ld      a,(hl)
        jp      raise_error

;;========================================================================
;; Error: Syntax Error
Error_Syntax_Error:  ; 1.1: &CB49
        ld      a,$02             ;Syntax error error
        jp      raise_error       ;(+$08)

;;========================================================================
;; Error: Improper Argument

Error_Improper_Argument:  ; 1.1: &CB4D
        ld      a,$05             ;Improper argument error
        jp      raise_error       ;(+$04)

;;========================================================================
;; command ERROR
