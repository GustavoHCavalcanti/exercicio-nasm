; =====================================================================
; meu_io.inc - rotinas de entrada e saida que SUBSTITUEM as do Paul Carter
; (asm_io.inc / asm_io.asm). Usam apenas chamadas de sistema do Linux
; (int 0x80, modo 32 bits). Nao dependem de C nem de nenhuma biblioteca.
;
; Convencao (igual a do Carter):
;   print_string : EAX = endereco de uma string terminada em 0
;   print_int    : EAX = numero inteiro (com sinal) a imprimir
;   print_nl     : imprime uma quebra de linha
;   read_int     : le um inteiro do teclado e devolve em EAX
; Todas preservam os outros registradores (so read_int altera EAX).
; =====================================================================

; ---------- macros de linha (%define): apenas dao nome a numeros ----------
%define SYS_EXIT   1          ; numero da chamada de sistema "exit"
%define SYS_READ   3          ; numero da chamada de sistema "read"
%define SYS_WRITE  4          ; numero da chamada de sistema "write"
%define STDIN      0          ; descritor do teclado (entrada padrao)
%define STDOUT     1          ; descritor da tela (saida padrao)

; ---------- macro multilinha (%macro): escreve bytes na tela ----------
; Uso: escrever endereco, tamanho
; O montador troca cada uso de "escrever" por estas 5 instrucoes.
%macro escrever 2
    mov  eax, SYS_WRITE       ; EAX = qual chamada de sistema (write)
    mov  ebx, STDOUT          ; EBX = onde escrever (tela)
    mov  ecx, %1              ; ECX = endereco dos bytes (1o parametro)
    mov  edx, %2              ; EDX = quantos bytes (2o parametro)
    int  0x80                 ; pede ao Linux para executar o write
%endmacro

; ---------- dados usados pelas rotinas ----------
segment .data
sinal_menos  db "-"           ; caractere '-' para numeros negativos
nova_linha   db 10            ; caractere de quebra de linha (codigo 10)

segment .bss
buffer_num   resb 12          ; espaco para montar os digitos de um numero
char_lido    resb 1           ; guarda o caractere lido do teclado

segment .text

; ---------------------------------------------------------------------
; print_string: imprime a string (terminada em 0) cujo endereco esta em EAX
; ---------------------------------------------------------------------
print_string:
    pusha                     ; salva todos os registradores na pilha
    mov  esi, eax             ; ESI = endereco do inicio da string
    mov  edx, 0               ; EDX = contador de caracteres (comeca em 0)
.conta:
    cmp  byte [esi+edx], 0    ; o caractere atual e o 0 final?
    je   .escreve             ; se sim, terminou de contar
    inc  edx                  ; senao, conta mais um caractere
    jmp  .conta               ; e olha o proximo
.escreve:
    escrever esi, edx         ; escreve EDX bytes a partir de ESI
    popa                      ; restaura todos os registradores
    ret                       ; volta para quem chamou

; ---------------------------------------------------------------------
; print_nl: imprime uma quebra de linha
; ---------------------------------------------------------------------
print_nl:
    pusha                     ; salva os registradores
    escrever nova_linha, 1    ; escreve 1 byte: o caractere 10
    popa                      ; restaura os registradores
    ret

; ---------------------------------------------------------------------
; print_int: imprime o numero inteiro (com sinal) que esta em EAX
; Ideia: divide por 10 varias vezes; cada resto e um digito.
; Os digitos saem de tras para frente, entao preenchemos o buffer do fim
; para o comeco.
; ---------------------------------------------------------------------
print_int:
    pusha                     ; salva os registradores
    mov  edi, buffer_num + 12 ; EDI aponta para logo depois do fim do buffer
    cmp  eax, 0               ; o numero e negativo?
    jge  .positivo            ; se for >= 0, pula a parte do sinal
    push eax                  ; guarda o numero (escrever vai mudar EAX)
    escrever sinal_menos, 1   ; imprime o '-'
    pop  eax                  ; recupera o numero
    neg  eax                  ; troca o sinal: -5 vira 5
.positivo:
    mov  ebx, 10              ; EBX = 10 (vamos dividir por 10)
.proximo_digito:
    mov  edx, 0               ; zera EDX antes de dividir (div usa EDX:EAX)
    div  ebx                  ; EAX = EAX / 10   e   EDX = resto (0 a 9)
    add  dl, '0'              ; transforma o resto em caractere ('0' a '9')
    dec  edi                  ; anda uma posicao para tras no buffer
    mov  [edi], dl            ; guarda o caractere no buffer
    cmp  eax, 0               ; ainda sobrou numero?
    jne  .proximo_digito      ; se sim, pega o proximo digito
    mov  edx, buffer_num + 12 ; EDX = fim do buffer
    sub  edx, edi             ; EDX = fim - inicio = quantidade de digitos
    escrever edi, edx         ; imprime os digitos
    popa                      ; restaura os registradores
    ret

; ---------------------------------------------------------------------
; read_int: le uma linha do teclado e devolve o numero em EAX
; Le UM caractere por vez ate encontrar Enter (10) ou o fim da entrada.
; Aceita '-' para numeros negativos. Ignora caracteres que nao sao digitos.
; ---------------------------------------------------------------------
read_int:
    push ebx                  ; salva os registradores que vamos usar
    push ecx                  ; (EAX nao e salvo: e nele que vai o resultado)
    push edx
    push esi
    push edi
    mov  esi, 0               ; ESI = numero sendo montado (comeca em 0)
    mov  edi, 0               ; EDI = 1 se apareceu '-', senao 0
.le_caractere:
    mov  eax, SYS_READ        ; chamada de sistema read
    mov  ebx, STDIN           ; ler do teclado
    mov  ecx, char_lido       ; guardar o caractere em char_lido
    mov  edx, 1               ; ler apenas 1 byte
    int  0x80                 ; pede ao Linux; EAX = bytes lidos
    cmp  eax, 1               ; conseguiu ler 1 byte?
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
    movzx eax, al             ; EAX = esse valor (zera o resto de EAX)
    imul esi, esi, 10         ; numero = numero * 10
    add  esi, eax             ; numero = numero + digito
    jmp  .le_caractere        ; vai para o proximo caractere
.achou_menos:
    mov  edi, 1               ; marca que o numero e negativo
    jmp  .le_caractere
.terminou:
    mov  eax, esi             ; EAX = numero montado
    cmp  edi, 1               ; era negativo?
    jne  .fim                 ; se nao, ja esta pronto
    neg  eax                  ; se sim, troca o sinal
.fim:
    pop  edi                  ; restaura os registradores (ordem inversa)
    pop  esi
    pop  edx
    pop  ecx
    pop  ebx
    ret
