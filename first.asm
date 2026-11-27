; =====================================================================
; first.asm - exemplo "first.asm" do Paul Carter ADAPTADO para rodar
; sozinho no Linux 32 bits, sem asm_io (Carter) e sem driver em C.
;
; O que mudou em relacao ao original:
;   - %include "asm_io.inc"  ->  %include "meu_io.inc" (rotinas proprias)
;   - _asm_main era chamado pelo driver.c; agora _start (ponto de entrada
;     do Linux) chama asm_main e depois encerra o programa com "exit".
;   - dump_regs / dump_mem  ->  bloco %ifdef DEBUG (ativado com -dDEBUG)
;
; Montar:  nasm -f elf32 -I include/ first.asm -o first.o
; Ligar:   ld -m elf_i386 first.o -o first
; Rodar:   ./first
; =====================================================================

%include "meu_io.inc"         ; procurado nas pastas passadas com -I

; macro de linha: da nome ao codigo de saida "deu certo"
%define CODIGO_SUCESSO 0

; macro multilinha: encerra o programa com o codigo dado
; Uso: sair codigo
%macro sair 1
    mov  ebx, %1              ; EBX = codigo de saida do programa
    mov  eax, SYS_EXIT        ; EAX = chamada de sistema exit
    int  0x80                 ; pede ao Linux para encerrar o programa
%endmacro

; aviso opcional: so aparece se montar com -dAVISO (usado nos testes de -w)
%ifdef AVISO
    %warning "first.asm montado com AVISO definido"
%endif

segment .data                 ; dados com valor inicial
prompt1 db "Enter a number: ", 0
prompt2 db "Enter another number: ", 0
outmsg1 db "You entered ", 0
outmsg2 db " and ", 0
outmsg3 db ", the sum of these is ", 0
%ifdef DEBUG
dbgmsg  db "DEBUG: soma = ", 0    ; so existe na versao de depuracao
%endif

segment .bss                  ; dados sem valor inicial (so reserva espaco)
input1 resd 1                 ; 1 double word (4 bytes) para o 1o numero
input2 resd 1                 ; 1 double word (4 bytes) para o 2o numero

segment .text                 ; codigo
    global _start             ; torna _start visivel para o ligador (ld)

; Ponto de entrada: o Linux comeca a executar o programa aqui.
; (No original quem fazia este papel era o driver.c, chamando asm_main.)
_start:
    call asm_main             ; executa o programa do Carter
    sair eax                  ; encerra usando o valor devolvido em EAX

; A partir daqui o codigo e o mesmo do exemplo da aula.
asm_main:
    enter 0,0                 ; prepara a pilha da funcao
    pusha                     ; salva todos os registradores

    mov  eax, prompt1         ; EAX = endereco da 1a mensagem
    call print_string         ; imprime "Enter a number: "
    call read_int             ; le o numero; resultado em EAX
    mov  [input1], eax        ; guarda o numero em input1

    mov  eax, prompt2         ; EAX = endereco da 2a mensagem
    call print_string         ; imprime "Enter another number: "
    call read_int             ; le o 2o numero
    mov  [input2], eax        ; guarda em input2

    mov  eax, [input1]        ; EAX = input1
    add  eax, [input2]        ; EAX = input1 + input2
    mov  ebx, eax             ; EBX = soma (guardada para depois)

%ifdef DEBUG
    ; substitui o dump_regs/dump_mem do Carter: mostra a soma calculada
    mov  eax, dbgmsg          ; EAX = "DEBUG: soma = "
    call print_string         ; imprime a mensagem
    mov  eax, ebx             ; EAX = soma
    call print_int            ; imprime a soma
    call print_nl             ; quebra de linha
%endif

    mov  eax, outmsg1         ; imprime "You entered "
    call print_string
    mov  eax, [input1]        ; imprime o 1o numero
    call print_int
    mov  eax, outmsg2         ; imprime " and "
    call print_string
    mov  eax, [input2]        ; imprime o 2o numero
    call print_int
    mov  eax, outmsg3         ; imprime ", the sum of these is "
    call print_string
    mov  eax, ebx             ; imprime a soma
    call print_int
    call print_nl             ; quebra de linha

    popa                      ; restaura os registradores
    mov  eax, CODIGO_SUCESSO  ; valor de retorno = 0 (deu certo)
    leave                     ; desfaz o "enter"
    ret                       ; volta para o _start
