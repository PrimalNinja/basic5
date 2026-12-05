;; far_B.asm - ROM B's far calls: each is called by the name of the routine in the other ROM
;; (made by tools/split.js)

REPL_Read_Eval_Print_Loop:
        call    FAR_TO_A
        defw    ROMA.REPL_Read_Eval_Print_Loop
_function_instr_70:
        call    FAR_TO_A
        defw    ROMA._function_instr_70
_possibly_validate_input_buffer_is_a_number_12:
        call    FAR_TO_A
        defw    ROMA._possibly_validate_input_buffer_is_a_number_12
_raise_memory_full_error_1:
        call    FAR_TO_A
        defw    ROMA._raise_memory_full_error_1
_reset_basic_19:
        call    FAR_TO_A
        defw    ROMA._reset_basic_19
_reset_basic_22:
        call    FAR_TO_A
        defw    ROMA._reset_basic_22
_reset_basic_33:
        call    FAR_TO_A
        defw    ROMA._reset_basic_33
close_input_and_output_streams:
        call    FAR_TO_A
        defw    ROMA.close_input_and_output_streams
command_CLOSEIN:
        call    FAR_TO_A
        defw    ROMA.command_CLOSEIN
command_CLOSEOUT:
        call    FAR_TO_A
        defw    ROMA.command_CLOSEOUT
command_OPENOUT:
        call    FAR_TO_A
        defw    ROMA.command_OPENOUT
convert_based_number_to_string:
        call    FAR_TO_A
        defw    ROMA.convert_based_number_to_string
convert_float_atHL_to_string:
        call    FAR_TO_A
        defw    ROMA.convert_float_atHL_to_string
convert_int_to_string:
        call    FAR_TO_A
        defw    ROMA.convert_int_to_string
convert_number_a:
        call    FAR_TO_A
        defw    ROMA.convert_number_a
copy_atHL_to_accumulator_type_A:
        call    FAR_TO_A
        defw    ROMA.copy_atHL_to_accumulator_type_A
eval_and_select_txt_stream:
        call    FAR_TO_A
        defw    ROMA.eval_and_select_txt_stream
eval_expr_as_uint:
        call    FAR_TO_A
        defw    ROMA.eval_expr_as_uint
eval_line_number_or_error:
        call    FAR_TO_A
        defw    ROMA.eval_line_number_or_error
eval_line_number_range_params:
        call    FAR_TO_A
        defw    ROMA.eval_line_number_range_params
find_address_of_line:
        call    FAR_TO_A
        defw    ROMA.find_address_of_line
find_address_of_line_or_error:
        call    FAR_TO_A
        defw    ROMA.find_address_of_line_or_error
get_accumulator_data_type:
        call    FAR_TO_A
        defw    ROMA.get_accumulator_data_type
get_end_of_free_space_or_start_of_variables:
        call    FAR_TO_A
        defw    ROMA.get_end_of_free_space_or_start_of_variables
get_output_stream:
        call    FAR_TO_A
        defw    ROMA.get_output_stream
is_accumulator_a_string:
        call    FAR_TO_A
        defw    ROMA.is_accumulator_a_string
move_lower_memory_down:
        call    FAR_TO_A
        defw    ROMA.move_lower_memory_down
output_new_line:
        call    FAR_TO_A
        defw    ROMA.output_new_line
output_raw_char_to_current_stream:
        call    FAR_TO_A
        defw    ROMA.output_raw_char_to_current_stream
prob_grow_all_program_space_pointers_by_BC:
        call    FAR_TO_A
        defw    ROMA.prob_grow_all_program_space_pointers_by_BC
prob_move_vars_and_arrays_back_from_end_of_memory:
        call    FAR_TO_A
        defw    ROMA.prob_move_vars_and_arrays_back_from_end_of_memory
prob_move_vars_and_arrays_to_end_of_memory:
        call    FAR_TO_A
        defw    ROMA.prob_move_vars_and_arrays_to_end_of_memory
raise_error:
        call    FAR_TO_A
        defw    ROMA.raise_error
raise_file_not_open_error_C:
        call    FAR_TO_A
        defw    ROMA.raise_file_not_open_error_C
raise_syntax_error_E:
        call    FAR_TO_A
        defw    ROMA.raise_syntax_error_E
read_filename_and_open_in:
        call    FAR_TO_A
        defw    ROMA.read_filename_and_open_in
read_line_from_cassette_or_disc:
        call    FAR_TO_A
        defw    ROMA.read_line_from_cassette_or_disc
reset_variable_types_and_pointers:
        call    FAR_TO_A
        defw    ROMA.reset_variable_types_and_pointers
select_txt_stream:
        call    FAR_TO_A
        defw    ROMA.select_txt_stream
skip_over_bar_command:
        call    FAR_TO_A
        defw    ROMA.skip_over_bar_command
skip_over_comment:
        call    FAR_TO_A
        defw    ROMA.skip_over_comment
skip_over_numbers:
        call    FAR_TO_A
        defw    ROMA.skip_over_numbers
skip_over_string:
        call    FAR_TO_A
        defw    ROMA.skip_over_string
skip_until_ELSE_THEN_or_next_statement:
        call    FAR_TO_A
        defw    ROMA.skip_until_ELSE_THEN_or_next_statement
skip_until_bit7_set:
        call    FAR_TO_A
        defw    ROMA.skip_until_bit7_set
store_HL_in_accumulator_as_INT:
        call    FAR_TO_A
        defw    ROMA.store_HL_in_accumulator_as_INT
test_for_break_key:
        call    FAR_TO_A
        defw    ROMA.test_for_break_key
undefined_line_n_in_n_error:
        call    FAR_TO_A
        defw    ROMA.undefined_line_n_in_n_error
unknown_alloc_and_move_memory_up:
        call    FAR_TO_A
        defw    ROMA.unknown_alloc_and_move_memory_up
get_free_space_byte_count_in_HL_addr_in_DE:
        call    FAR_TO_A
        defw    ROMA.get_free_space_byte_count_in_HL_addr_in_DE
