;; far_A.asm - ROM A's far calls: each is called by the name of the routine in the other ROM
;; (made by tools/split.js)

LOAD_read_parameters:
        call    FAR_TO_B
        defw    ROMB.LOAD_read_parameters
_convert_line_addresses_to_line_numbers_24:
        call    FAR_TO_B
        defw    ROMB._convert_line_addresses_to_line_numbers_24
command_DELETE:
        call    FAR_TO_B
        defw    ROMB.command_DELETE
command_LIST:
        call    FAR_TO_B
        defw    ROMB.command_LIST
command_LOAD:
        call    FAR_TO_B
        defw    ROMB.command_LOAD
command_MERGE:
        call    FAR_TO_B
        defw    ROMB.command_MERGE
command_RENUM:
        call    FAR_TO_B
        defw    ROMB.command_RENUM
command_SAVE:
        call    FAR_TO_B
        defw    ROMB.command_SAVE
detokenise_line_atHL_to_buffer:
        call    FAR_TO_B
        defw    ROMB.detokenise_line_atHL_to_buffer
detokenise_line_from_line_number:
        call    FAR_TO_B
        defw    ROMB.detokenise_line_from_line_number
do_DELETE_find_first_line:
        call    FAR_TO_B
        defw    ROMB.do_DELETE_find_first_line
do_DELETE_find_last_line:
        call    FAR_TO_B
        defw    ROMB.do_DELETE_find_last_line
read_filename_and_open_for_input:
        call    FAR_TO_B
        defw    ROMB.read_filename_and_open_for_input
tokenise_a_BASIC_line:
        call    FAR_TO_B
        defw    ROMB.tokenise_a_BASIC_line
validate_and_LOAD_BASIC:
        call    FAR_TO_B
        defw    ROMB.validate_and_LOAD_BASIC
validate_and_MERGE:
        call    FAR_TO_B
        defw    ROMB.validate_and_MERGE
