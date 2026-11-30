; =====================================================================
; first.asm - exemplo "first.asm" do Paul Carter ADAPTADO para rodar
; sozinho no Linux 64 bits (x86-64), sem asm_io (Carter) e sem driver em C.
;
; O que mudou em relacao ao original (que era de 32 bits):
;   - %include "asm_io.inc"  ->  %include "meu_io.inc" (rotinas proprias)
;   - _asm_main era chamado pelo driver.c; agora _start (ponto de entrada
;     do Linux) chama asm_main e depois encerra o programa com "exit".
;   - dump_regs / dump_mem  ->  bloco %ifdef DEBUG (ativado com -dDEBUG)
;   - Registradores de 32 bits (EAX, EBX...) -> 64 bits (RAX, RBX...)
;   - input1/input2: resd (4 bytes) -> resq (8 bytes), para caber 64 bits
;   - int 0x80 -> syscall, com os numeros de chamada do Linux 64 bits
;   - pusha/popa (nao existem em 64 bits) -> push/pop do que for usado
;
; Montar:  nasm -f elf64 -I include/ first.asm -o first.o
; Ligar:   ld first.o -o first
; Rodar:   ./first
; =====================================================================

%include "meu_io.inc"         ; procurado nas pastas passadas com -I

; macro de linha: da nome ao codigo de saida "deu certo"
%define CODIGO_SUCESSO 0

; macro multilinha: encerra o programa com o codigo dado
; Uso: sair codigo
%macro sair 1
    mov  rdi, %1              ; RDI = codigo de saida do programa
    mov  rax, SYS_EXIT        ; RAX = chamada de sistema exit (60)
    syscall                   ; pede ao Linux para encerrar o programa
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
input1 resq 1                 ; 1 quad word (8 bytes) para o 1o numero
input2 resq 1                 ; 1 quad word (8 bytes) para o 2o numero

segment .text                 ; codigo
    global _start             ; torna _start visivel para o ligador (ld)

; Ponto de entrada: o Linux comeca a executar o programa aqui.
; (No original quem fazia este papel era o driver.c, chamando asm_main.)
_start:
    call asm_main             ; executa o programa do Carter
    sair rax                  ; encerra usando o valor devolvido em RAX

; A partir daqui o codigo e o mesmo do exemplo da aula (em 64 bits).
asm_main:
    enter 0,0                 ; prepara a pilha da funcao
    push rbx                  ; salva RBX (no original: pusha, que nao
                              ; existe em 64 bits; RBX e o unico que muda)

    mov  rax, prompt1         ; RAX = endereco da 1a mensagem
    call print_string         ; imprime "Enter a number: "
    call read_int             ; le o numero; resultado em RAX
    mov  [input1], rax        ; guarda o numero em input1

    mov  rax, prompt2         ; RAX = endereco da 2a mensagem
    call print_string         ; imprime "Enter another number: "
    call read_int             ; le o 2o numero
    mov  [input2], rax        ; guarda em input2

    mov  rax, [input1]        ; RAX = input1
    add  rax, [input2]        ; RAX = input1 + input2
    mov  rbx, rax             ; RBX = soma (guardada para depois)

%ifdef DEBUG
    ; substitui o dump_regs/dump_mem do Carter: mostra a soma calculada
    mov  rax, dbgmsg          ; RAX = "DEBUG: soma = "
    call print_string         ; imprime a mensagem
    mov  rax, rbx             ; RAX = soma
    call print_int            ; imprime a soma
    call print_nl             ; quebra de linha
%endif

    mov  rax, outmsg1         ; imprime "You entered "
    call print_string
    mov  rax, [input1]        ; imprime o 1o numero
    call print_int
    mov  rax, outmsg2         ; imprime " and "
    call print_string
    mov  rax, [input2]        ; imprime o 2o numero
    call print_int
    mov  rax, outmsg3         ; imprime ", the sum of these is "
    call print_string
    mov  rax, rbx             ; imprime a soma
    call print_int
    call print_nl             ; quebra de linha

    pop  rbx                  ; restaura RBX (no original: popa)
    mov  rax, CODIGO_SUCESSO  ; valor de retorno = 0 (deu certo)
    leave                     ; desfaz o "enter"
    ret                       ; volta para o _start
