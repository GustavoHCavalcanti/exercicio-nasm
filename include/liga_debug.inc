; liga_debug.inc - arquivo usado so para demonstrar a opcao -P (pre-include).
; "nasm -P include/liga_debug.inc first.asm" faz o NASM ler este arquivo
; ANTES do first.asm, como se ele estivesse escrito no comeco do programa.
%define DEBUG                 ; liga o bloco %ifdef DEBUG do first.asm
