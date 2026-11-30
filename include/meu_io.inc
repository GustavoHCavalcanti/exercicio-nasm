; =====================================================================
; meu_io.inc - rotinas de entrada e saida que SUBSTITUEM as do Paul Carter
; (asm_io.inc / asm_io.asm). Usam apenas chamadas de sistema do Linux
; 64 bits (instrucao syscall). Nao dependem de C nem de nenhuma biblioteca.
;
; Convencao (igual a do Carter, mas com registradores de 64 bits):
;   print_string : RAX = endereco de uma string terminada em 0
;   print_int    : RAX = numero inteiro (com sinal, 64 bits) a imprimir
;   print_nl     : imprime uma quebra de linha
;   read_int     : le um inteiro do teclado e devolve em RAX
; Todas preservam os outros registradores (so read_int altera RAX).
;
; Diferencas em relacao a versao de 32 bits:
;   - "int 0x80" virou "syscall" (forma de chamar o Linux em 64 bits).
;   - Os numeros das chamadas mudaram: read=0, write=1, exit=60
;     (em 32 bits eram read=3, write=4, exit=1).
;   - Os argumentos vao em RDI, RSI, RDX (em 32 bits: EBX, ECX, EDX);
;     o numero da chamada continua indo no acumulador (RAX).
;   - pusha/popa nao existem em 64 bits: cada rotina faz push dos
;     registradores que usa e pop na ordem inversa.
;   - A instrucao syscall APAGA o RCX e o R11 (o processador guarda ali o
;     endereco de retorno e os flags), por isso eles tambem sao salvos.
; =====================================================================

; ---------- macros de linha (%define): apenas dao nome a numeros ----------
%define SYS_READ   0          ; numero da chamada de sistema "read"  (64 bits)
%define SYS_WRITE  1          ; numero da chamada de sistema "write" (64 bits)
%define SYS_EXIT   60         ; numero da chamada de sistema "exit"  (64 bits)
%define STDIN      0          ; descritor do teclado (entrada padrao)
%define STDOUT     1          ; descritor da tela (saida padrao)

; ---------- macro multilinha (%macro): escreve bytes na tela ----------
; Uso: escrever endereco, tamanho
; O montador troca cada uso de "escrever" por estas 5 instrucoes.
; RSI e RDX sao preenchidos PRIMEIRO de proposito: assim o parametro pode
; estar em RDI ou RAX sem ser apagado antes de ser copiado.
%macro escrever 2
    mov  rsi, %1              ; RSI = endereco dos bytes (1o parametro)
    mov  rdx, %2              ; RDX = quantos bytes (2o parametro)
    mov  rax, SYS_WRITE       ; RAX = qual chamada de sistema (write)
    mov  rdi, STDOUT          ; RDI = onde escrever (tela)
    syscall                   ; pede ao Linux para executar o write
%endmacro

; ---------- dados usados pelas rotinas ----------
segment .data
sinal_menos  db "-"           ; caractere '-' para numeros negativos
nova_linha   db 10            ; caractere de quebra de linha (codigo 10)

segment .bss
buffer_num   resb 20          ; espaco para os digitos (64 bits = ate 19 digitos)
char_lido    resb 1           ; guarda o caractere lido do teclado

segment .text

; ---------------------------------------------------------------------
; print_string: imprime a string (terminada em 0) cujo endereco esta em RAX
; ---------------------------------------------------------------------
print_string:
    push rax                  ; salva os registradores que vamos mudar
    push rcx                  ; (RCX e R11 porque o syscall os apaga)
    push rdx
    push rsi
    push rdi
    push r11
    mov  rsi, rax             ; RSI = endereco do inicio da string
    mov  rdx, 0               ; RDX = contador de caracteres (comeca em 0)
.conta:
    cmp  byte [rsi+rdx], 0    ; o caractere atual e o 0 final?
    je   .escreve             ; se sim, terminou de contar
    inc  rdx                  ; senao, conta mais um caractere
    jmp  .conta               ; e olha o proximo
.escreve:
    escrever rsi, rdx         ; escreve RDX bytes a partir de RSI
    pop  r11                  ; restaura os registradores (ordem inversa)
    pop  rdi
    pop  rsi
    pop  rdx
    pop  rcx
    pop  rax
    ret                       ; volta para quem chamou

; ---------------------------------------------------------------------
; print_nl: imprime uma quebra de linha
; ---------------------------------------------------------------------
print_nl:
    push rax                  ; salva os registradores que o write usa
    push rcx
    push rdx
    push rsi
    push rdi
    push r11
    escrever nova_linha, 1    ; escreve 1 byte: o caractere 10
    pop  r11                  ; restaura (ordem inversa)
    pop  rdi
    pop  rsi
    pop  rdx
    pop  rcx
    pop  rax
    ret

; ---------------------------------------------------------------------
; print_int: imprime o numero inteiro (com sinal) que esta em RAX
; Ideia: divide por 10 varias vezes; cada resto e um digito.
; Os digitos saem de tras para frente, entao preenchemos o buffer do fim
; para o comeco.
; ---------------------------------------------------------------------
print_int:
    push rax                  ; salva os registradores que vamos mudar
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r11
    mov  rdi, buffer_num + 20 ; RDI aponta para logo depois do fim do buffer
    cmp  rax, 0               ; o numero e negativo?
    jge  .positivo            ; se for >= 0, pula a parte do sinal
    push rax                  ; guarda o numero (escrever vai mudar RAX)
    push rdi                  ; guarda o ponteiro (escrever muda RDI)
    escrever sinal_menos, 1   ; imprime o '-'
    pop  rdi                  ; recupera o ponteiro
    pop  rax                  ; recupera o numero
    neg  rax                  ; troca o sinal: -5 vira 5
.positivo:
    mov  rbx, 10              ; RBX = 10 (vamos dividir por 10)
.proximo_digito:
    mov  rdx, 0               ; zera RDX antes de dividir (div usa RDX:RAX)
    div  rbx                  ; RAX = RAX / 10   e   RDX = resto (0 a 9)
    add  dl, '0'              ; transforma o resto em caractere ('0' a '9')
    dec  rdi                  ; anda uma posicao para tras no buffer
    mov  [rdi], dl            ; guarda o caractere no buffer
    cmp  rax, 0               ; ainda sobrou numero?
    jne  .proximo_digito      ; se sim, pega o proximo digito
    mov  rdx, buffer_num + 20 ; RDX = fim do buffer
    sub  rdx, rdi             ; RDX = fim - inicio = quantidade de digitos
    escrever rdi, rdx         ; imprime os digitos
    pop  r11                  ; restaura os registradores (ordem inversa)
    pop  rdi
    pop  rsi
    pop  rdx
    pop  rcx
    pop  rbx
    pop  rax
    ret

; ---------------------------------------------------------------------
; read_int: le uma linha do teclado e devolve o numero em RAX
; Le UM caractere por vez ate encontrar Enter (10) ou o fim da entrada.
; Aceita '-' para numeros negativos. Ignora caracteres que nao sao digitos.
; ---------------------------------------------------------------------
read_int:
    push rbx                  ; salva os registradores que vamos usar
    push rcx                  ; (RAX nao e salvo: e nele que vai o resultado)
    push rdx
    push rsi
    push rdi
    push r8
    push r11
    mov  rbx, 0               ; RBX = numero sendo montado (comeca em 0)
    mov  r8, 0                ; R8 = 1 se apareceu '-', senao 0
                              ; (R8 e um registrador extra que so existe em 64 bits)
.le_caractere:
    mov  rax, SYS_READ        ; chamada de sistema read
    mov  rdi, STDIN           ; ler do teclado
    mov  rsi, char_lido       ; guardar o caractere em char_lido
    mov  rdx, 1               ; ler apenas 1 byte
    syscall                   ; pede ao Linux; RAX = bytes lidos
    cmp  rax, 1               ; conseguiu ler 1 byte?
    jne  .terminou            ; se nao (fim da entrada), termina
    mov  al, [char_lido]      ; AL = caractere lido
    cmp  al, 10               ; e o Enter?
    je   .terminou            ; se sim, a linha acabou
    cmp  al, '-'              ; e o sinal de menos?
    je   .achou_menos
    cmp  al, '0'              ; menor que '0'? nao e digito
    jb   .le_caractere        ; ignora e le o proximo
    cmp  al, '9'              ; maior que '9'? nao e digito
    ja   .le_caractere        ; ignora e le o proximo
    sub  al, '0'              ; transforma o caractere em valor (ex: '7' -> 7)
    movzx rax, al             ; RAX = esse valor (zera o resto de RAX)
    imul rbx, rbx, 10         ; numero = numero * 10
    add  rbx, rax             ; numero = numero + digito
    jmp  .le_caractere        ; vai para o proximo caractere
.achou_menos:
    mov  r8, 1                ; marca que o numero e negativo
    jmp  .le_caractere
.terminou:
    mov  rax, rbx             ; RAX = numero montado
    cmp  r8, 1                ; era negativo?
    jne  .fim                 ; se nao, ja esta pronto
    neg  rax                  ; se sim, troca o sinal
.fim:
    pop  r11                  ; restaura os registradores (ordem inversa)
    pop  r8
    pop  rdi
    pop  rsi
    pop  rdx
    pop  rcx
    pop  rbx
    ret
