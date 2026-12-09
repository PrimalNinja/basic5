;; data_fr.asm - BASIC5X.DATA, French: BASIC5's error messages and online help (CAT HELP).
;; © 2026 Cyborg Unicorn Pty Ltd
;;
;; The code is inc/datacode.asm; the text is help/gen_fr.asm, which tools/mkhelp.js makes from
;; help/help.txt, help/words.txt and help/errors.txt. Fit one of the BASIC5X.DATA ROMs (any
;; slot from 1 to 251): they all have the same name, and BASIC5 uses the first it finds.
		output "basic5x_data_fr.rom"
		include "inc/datacode.asm"
		include "help/gen_fr.asm"
		ds #10000 - $, #FF
