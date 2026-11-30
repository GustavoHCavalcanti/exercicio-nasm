# Teste de opções da linha de comando do NASM

**Disciplina:** Software Básico (UnB)
**Ambiente:** NASM 2.16.01 e GNU ld 2.42 num container Ubuntu 24.04 x86-64 (Docker/OrbStack). O programa é de **64 bits (x86-64)**: `nasm -f elf64`, `ld`, chamadas de sistema pela instrução `syscall`.

Todas as saídas mostradas abaixo foram copiadas dos arquivos em `resultados/`, que o script `testar.sh` gera.

---

## 1. Programa base

### O original
O `first.asm` do Paul Carter, de 32 bits, lê dois inteiros e imprime a soma. Ele depende de três coisas externas:

1. **`asm_io.inc` / `asm_io.asm`**: rotinas `print_string`, `print_int`, `read_int`, `print_nl` e as macros `dump_regs`/`dump_mem`. Por dentro, elas chamam `printf`/`scanf` da biblioteca C.
2. **`driver.c`**: um `main()` em C que chama `_asm_main`.
3. **gcc**: para ligar tudo com a biblioteca C.

### O que foi trocado e por quê

| Original (Carter, 32 bits) | Versão adaptada (64 bits) | Motivo |
|---|---|---|
| `%include "asm_io.inc"` | `%include "meu_io.inc"` (em `include/`) | Rotinas próprias, que usam só chamadas de sistema do Linux. |
| `print_string`, `print_int`, `read_int`, `print_nl` com `printf`/`scanf` | Mesmos nomes e mesma convenção (argumento/retorno em `RAX`), feitos com `syscall` | Sem dependência da biblioteca C. |
| `driver.c` chama `_asm_main` | `_start` (ponto de entrada do Linux) faz `call asm_main` e depois usa a macro `sair` (`exit`) | Programa standalone, sem C. |
| `dump_regs 1` / `dump_mem 2, outmsg1, 1` | Bloco `%ifdef DEBUG` que imprime `DEBUG: soma = X` | Essas macros dependem do código C do Carter. O bloco condicional permite demonstrar `-d`/`-u`. |
| Registradores `EAX`, `EBX`... | `RAX`, `RBX`... | Registradores de 64 bits. |
| `input1 resd 1` (4 bytes) | `input1 resq 1` (8 bytes) | Para caber um número de 64 bits. |
| `int 0x80` com `EAX`=número, args em `EBX`, `ECX`, `EDX` | `syscall` com `RAX`=número, args em `RDI`, `RSI`, `RDX` | É assim que o Linux 64 bits recebe chamadas de sistema. |
| `write`=4, `read`=3, `exit`=1 | `write`=1, `read`=0, `exit`=60 | A tabela de números do Linux 64 bits é outra. |
| `pusha` / `popa` | `push`/`pop` de cada registrador usado (o `pop` na ordem inversa) | `pusha`/`popa` não existem em 64 bits. |
| ligação com `gcc` | `ld first.o -o first` | Não existe mais código C para ligar. |

Dois detalhes do modo 64 bits que o código trata:
- **`syscall` apaga `RCX` e `R11`**: o processador guarda ali o endereço de retorno e os flags. Por isso as rotinas também salvam esses dois registradores.
- **Ordem dentro da macro `escrever`**: ela preenche `RSI`/`RDX` antes de `RAX`/`RDI`. Assim, o `print_int` pode passar o ponteiro em `RDI` sem que ele seja apagado antes de ser copiado.

O corpo de `asm_main` continua igual ao da aula: `enter`/`leave`, mesmas mensagens, mesmas variáveis (`prompt1`, `input1`, `outmsg1`...) e a mesma sequência de chamadas.

Para ter material para as opções do pré-processador, o código tem:
- **macros de linha (`%define`)**: `SYS_WRITE`, `SYS_EXIT`, `STDOUT`... em `meu_io.inc` e `CODIGO_SUCESSO` em `first.asm`;
- **macros multilinha (`%macro`)**: `escrever endereço, tamanho` (chama o `write`) e `sair código` (chama o `exit`);
- **dois blocos condicionais**: `%ifdef DEBUG` (mensagem de depuração) e `%ifdef AVISO` (gera um `%warning`, usado para testar `-w`, `-Werror`, `-X`, `-s` e `-Z`).

### Funcionamento

```
$ printf "5\n3\n" | ./first
Enter a number: Enter another number: You entered 5 and 3, the sum of these is 8

$ printf -- "-7\n3\n" | ./first
Enter a number: Enter another number: You entered -7 and 3, the sum of these is -4

$ printf -- "-10\n-25\n" | ./first
Enter a number: Enter another number: You entered -10 and -25, the sum of these is -35

$ printf -- "3000000000\n4000000000\n" | ./first
Enter a number: Enter another number: You entered 3000000000 and 4000000000, the sum of these is 7000000000

$ printf -- "-9223372036854775808\n0\n" | ./first
Enter a number: Enter another number: You entered -9223372036854775808 and 0, the sum of these is -9223372036854775808
```
O resultado 7000000000 não caberia em 32 bits, porque o máximo com sinal em 32 bits é 2147483647. Os prompts aparecem colados porque a entrada vem de um pipe e não é ecoada na tela. Rodando no terminal com o teclado, cada número aparece depois do seu prompt.

`read_int` lê **um caractere por vez** até o Enter. Se ele lesse um bloco de bytes, o primeiro `read` poderia consumir `"5\n3\n"` inteiro de uma vez, e o segundo número se perderia.

---

## 2. Opções testadas

Foram testadas **32 opções diferentes** em 35 itens (o `-f` aparece com quatro formatos). Em todos os itens, `-I include/` aparece só porque o `first.asm` precisa achar o `meu_io.inc` (ver item 19).

### 01. `-h`: ajuda
**O que faz:** mostra a lista de opções aceitas pelo NASM e termina sem montar nada. `--help` faz o mesmo.
**Comando:** `nasm -h`
```
Usage: nasm [-@ response_file] [options...] [--] filename
       nasm -v (or --v)
    -h            show this text and exit (also --help)
    -v (or --v)   print the NASM version number and exit
    -@ file       response file; one command line option per line
    -o outfile    write output to outfile
```
**Explicação:** foi daqui que as opções deste trabalho foram escolhidas. A lista também mostra os formatos de saída (`-f`), os avisos (`-w`) e os limites (`--limit-*`).

### 02. `-v`: versão
**O que faz:** imprime a versão do NASM e termina.
**Comando:** `nasm -v`
```
NASM version 2.16.01
```
**Explicação:** confirma a versão usada em todos os testes. Isso importa porque o conjunto de opções muda entre versões (ver item 34).

### 03. `-f elf64`: formato de saída ELF de 64 bits
**O que faz:** escolhe o formato do arquivo objeto. `elf64` é o formato de objeto do Linux x86-64 e coloca o NASM em modo 64 bits (`BITS 64`). Sem `-f`, o padrão é `bin`.
**Comando:** `nasm -f elf64 -I include/ first.asm -o tmp/elf64.o`, depois `ld` e execução
```
$ readelf -h tmp/elf64.o | grep -E 'Class|Type|Machine'
  Class:                             ELF64
  Type:                              REL (Relocatable file)
  Machine:                           Advanced Micro Devices X86-64
$ ld tmp/elf64.o -o tmp/elf64
$ printf '5\n3\n' | ./tmp/elf64
Enter a number: Enter another number: You entered 5 and 3, the sum of these is 8
```
**Explicação:** o `.o` é um ELF64 *relocável*: os endereços ainda não são finais. "X86-64" também é chamado de AMD64, porque a AMD criou essa extensão. O `ld` resolve os endereços e gera o executável, que funciona.

### 04. `-o`: nome do arquivo de saída
**O que faz:** define o nome do arquivo gerado. Sem `-o`, o NASM usa o nome do fonte trocando a extensão (`first.asm` → `first.o` no formato ELF).
**Comando:** `nasm -f elf64 -I include/ first.asm -o tmp/meu_nome_qualquer.o`
```
$ ls tmp/*.o
tmp/elf64.o
tmp/meu_nome_qualquer.o
$ nasm -f elf64 -I include/ first.asm; ls first.o && rm first.o
first.o
```
**Explicação:** com `-o` o objeto ganhou o nome pedido. Sem `-o`, apareceu o `first.o` padrão.

### 05. `-f bin`: binário puro
**O que faz:** gera só os bytes do código e dos dados, sem cabeçalho, sem tabela de símbolos e sem informação para o ligador. Serve para setor de boot e sistemas embarcados. Nesse formato o NASM começa em **16 bits** (`BITS 16`).
**Comando:** `nasm -f bin -I include/ first.asm -o tmp/first.bin`, depois o mesmo com `--before 'BITS 64'`
```
$ nasm -f bin -I include/ first.asm -o tmp/first.bin
include/meu_io.inc:69: error: impossible combination of address sizes
include/meu_io.inc:69: error: invalid 16-bit effective address
include/meu_io.inc:132: error: impossible combination of address sizes
include/meu_io.inc:132: error: invalid 16-bit effective address
[codigo de saida: 1]
$ nasm -f bin --before 'BITS 64' -I include/ first.asm -o tmp/first.bin
[codigo de saida: 0]
$ ls -l tmp/first.bin
-rw-rw-rw- 1 root root 612 Nov 30 01:24 tmp/first.bin
$ od -A x -t x1z tmp/elf64.o | head -n 1          (para comparar)
000000 7f 45 4c 46 02 01 01 00 ...  >.ELF............<
$ od -A x -t x1z tmp/first.bin | head -n 2
000000 50 51 52 56 57 41 53 48 89 c6 ba 00 00 00 00 80  >PQRVWASH........<
$ ./tmp/first.bin
./tmp/first.bin: cannot execute binary file: Exec format error
```
**Explicação:** em 16 bits, endereços como `[rsi+rdx]` (linha 69, `cmp byte [rsi+rdx], 0`) e `[rdi]` (linha 132) não existem, por isso o NASM recusa. Com `--before 'BITS 64'` (item 21) a montagem funciona e gera 612 bytes. O `.o` ELF começa com a "assinatura" `7f 45 4c 46` (`.ELF`), e o `02` seguinte indica 64 bits. O `.bin` já começa direto com código: `50 51 52 56 57` são os `push rax, rcx, rdx, rsi, rdi` da primeira rotina, e `41 53` é o `push r11`. O Linux não reconhece o arquivo como executável (*Exec format error*).

### 06. `-f elf32`: formato errado para este código
**O que faz:** gera objeto ELF de 32 bits (i386) e coloca o NASM em modo 32 bits (`BITS 32`).
**Comando:** `nasm -f elf32 -I include/ first.asm -o tmp/elf32.o`
```
include/meu_io.inc:69: error: impossible combination of address sizes
include/meu_io.inc:69: error: invalid 32-bit effective address
include/meu_io.inc:132: error: impossible combination of address sizes
include/meu_io.inc:132: error: invalid 32-bit effective address
[codigo de saida: 1]
$ cat tmp/so_64bits.asm
mov rax, 1
push rbx
$ nasm -f elf32 tmp/so_64bits.asm -o tmp/so_64bits.o
tmp/so_64bits.asm:1: error: instruction not supported in 32-bit mode
tmp/so_64bits.asm:2: error: instruction not supported in 32-bit mode
$ nasm -f elf64 tmp/so_64bits.asm -o tmp/so_64bits.o && echo 'em elf64 monta sem erro'
em elf64 monta sem erro
```
**Explicação:** os registradores `rax`, `rsi`, `r8`... não existem no modo 32 bits. No `first.asm` só aparecem os erros de endereço (`[rsi+rdx]`, `[rdi]`), porque o NASM os detecta na **primeira passada** e para ali. Os erros de instrução só seriam verificados na passada final, que não chega a acontecer. O arquivo `so_64bits.asm`, de duas linhas, não tem endereços na memória, então chega à passada final e mostra o erro de registrador: `instruction not supported in 32-bit mode`. As mesmas linhas montam sem erro em `elf64`. Conclusão: o formato de saída também determina o modo do processador.

### 07. `-f dbg`: rastreamento interno
**O que faz:** em vez de um objeto, gera um texto que registra tudo o que o montador mandou para a etapa de saída: seções, rótulos e passadas. É um formato para depurar o próprio NASM e, como o `bin`, começa em 16 bits.
**Comando:** `nasm -f dbg --before 'BITS 64' -I include/ first.asm -o tmp/first.dbg`
```
$ nasm -f dbg -I include/ first.asm -o tmp/first.dbg
include/meu_io.inc:69: error: invalid 16-bit effective address
...
$ nasm -f dbg --before 'BITS 64' -I include/ first.asm -o tmp/first.dbg
[codigo de saida: 0]
NASM Output format debug dump
input file  = first.asm
*** pass reset: pass = 1 (first)
section_names .data () pass 1 (first) : returning 4
*** pass reset: pass = 2 (optimize)
herelabel sinal_menos type 0 (seg 00000004) -> 00000004
$ grep -c '' tmp/first.dbg
1049
```
**Explicação:** sem `BITS 64` dá o mesmo erro de 16 bits do item 05. Com `BITS 64`, dá para ver o NASM criando as seções `.data`, `.bss` e `.text` e fazendo várias passadas (`first`, `optimize`...) até fixar os endereços. São 1049 linhas para um programa pequeno.

### 08. `-l`: arquivo de listagem
**O que faz:** gera um arquivo texto com cada linha do fonte ao lado do endereço (deslocamento) e dos bytes de máquina gerados.
**Comando:** `nasm -f elf64 -I include/ first.asm -o tmp/l.o -l tmp/first.lst`
```
    57                                  _start:
    58 00000154 E80A000000                  call asm_main
    59                                      sair rax
    28 00000159 4889C7              <1>  mov rdi, %1
    29 0000015C B83C000000          <1>  mov rax, SYS_EXIT
    30 00000161 0F05                <1>  syscall
    62                                  asm_main:
    63 00000163 C8000000                    enter 0,0
    64 00000167 53                          push rbx
```
**Explicação:** as colunas são o número da linha, o deslocamento dentro da seção e os bytes gerados. `0F05` é a instrução `syscall`, no lugar do `CD80` (`int 0x80`) da versão de 32 bits. `<1>` marca linhas vindas da expansão de uma macro. O byte `48` no começo de `4889C7` é o prefixo **REX.W**, que indica operação de 64 bits. Em `mov rax, SYS_EXIT`, o NASM gerou `B83C000000`, que é `mov eax, 60` em 5 bytes. Escrever em `EAX` zera a parte de cima do `RAX`, então o resultado é o mesmo com menos bytes (ver item 25).

### 09. `-L`: opções extras da listagem (`-Lm`)
**O que faz:** acrescenta informações ao arquivo do `-l`. `-Lm` mostra cada chamada de macro multilinha com os parâmetros já substituídos. Também existem `-Le` (saída pré-processada), `-Ls` (macros de linha), `-Lb` e `-L+` (todas).
**Comando:** `nasm -f elf64 -I include/ first.asm -o tmp/L.o -l tmp/com_Lm.lst -Lm`
```
tmp/sem_L.lst:347
tmp/com_Lm.lst:352
   59                                      sair rax
   59                                   ;;; [macro] sair {rax}
   28 00000159 4889C7              <1>  mov rdi, %1
```
**Explicação:** a listagem ganhou 5 linhas, uma por chamada de macro (`sair` uma vez, `escrever` quatro vezes). A linha `;;; [macro] sair {rax}` mostra que `%1` recebeu `rax`.

### 10. `-E`: só pré-processar
**O que faz:** roda apenas o pré-processador e imprime o resultado. Os `%include` ficam colados no texto, as macros são expandidas, os `%ifdef` são resolvidos e os comentários somem. Nada é montado. `-e` faz o mesmo.
**Comando:** `nasm -E -I include/ first.asm -o tmp/first.i`
```
200:_start:
201- call asm_main
202-%line 28+1 first.asm
203- mov rdi, rax
204- mov rax, 60
205- syscall
$ grep -c 'DEBUG' tmp/first.i
0
$ nasm -E -dDEBUG -I include/ first.asm | grep -n 'dbgmsg'
190:dbgmsg db "DEBUG: soma = ", 0
232: mov rax, dbgmsg
```
**Explicação:** `sair rax` virou três instruções e `SYS_EXIT` virou o número `60`. Sem `-dDEBUG`, o bloco de depuração some por completo do texto (0 ocorrências). Com `-dDEBUG`, a variável `dbgmsg` e o código que a usa aparecem. As linhas `%line` guardam a linha original para as mensagens de erro.

### 11. `-a`: não pré-processar
**O que faz:** o contrário do `-E`. O NASM monta o fonte como está, sem passar pelo pré-processador. Só serve para arquivos que não usam nenhuma diretiva `%`.
**Comando:** `nasm -a -f elf64 -I include/ first.asm -o tmp/a.o`
```
first.asm:28: error: `%1': not in a macro call
first.asm:38: error: parser: instruction expected
first.asm:48: error: label `segment' inconsistently redefined
```
**Explicação:** `%include`, `%define`, `%macro` e `%ifdef` não são executados. O montador encontra `%1` solto dentro da macro `sair` (linha 28) e outras construções que não sabe interpretar, e falha. Isso mostra que o programa depende do pré-processador.

### 12. `-M`: gerar dependências (estilo Makefile)
**O que faz:** imprime na tela uma regra de Makefile dizendo de quais arquivos o objeto depende. Não monta nada.
**Comando:** `nasm -M -I include/ first.asm`
```
first : first.asm include/meu_io.inc
nenhum first.o foi gerado
```
**Explicação:** o NASM seguiu o `%include` e descobriu que o programa depende de `include/meu_io.inc`. Um `make` usaria essa regra para remontar o programa sempre que o `.inc` mudar.

### 13. `-MF`: arquivo de dependências
**O que faz:** junto com `-M`, grava as dependências num arquivo em vez de imprimir na tela.
**Comando:** `nasm -M -MF tmp/first.dep -I include/ first.asm`
```
$ cat tmp/first.dep
first : first.asm include/meu_io.inc
```
**Explicação:** o conteúdo é o mesmo do `-M`, mas fica salvo para um Makefile incluir.

### 14. `-MD`: montar e gerar dependências ao mesmo tempo
**O que faz:** monta normalmente (gera o `.o`) e, na mesma execução, grava o arquivo de dependências.
**Comando:** `nasm -f elf64 -I include/ first.asm -o tmp/md.o -MD tmp/md.dep`
```
$ cat tmp/md.dep
tmp/md.o : first.asm
$ ls -l tmp/md.o
-rw-rw-rw- 1 root root 2736 Nov 30 01:24 tmp/md.o
$ printf '5\n3\n' | ./tmp/md
... You entered 5 and 3, the sum of these is 8
```
**Explicação:** diferente do `-M`, aqui o objeto foi gerado e o alvo da regra é o próprio `.o` (`tmp/md.o`). **Observação:** nesta versão (2.16.01) o arquivo gerado com `-MD` não listou o `include/meu_io.inc`, enquanto o `-M` puro listou. O resultado foi registrado como veio. Para ter a lista completa, use `-M -MF`.

### 15. `-MT`: nome do alvo da regra
**O que faz:** troca o nome que aparece antes do `:` na regra de dependências.
**Comando:** `nasm -M -MT programa_final -I include/ first.asm`
```
programa_final : first.asm include/meu_io.inc
```
**Explicação:** o alvo deixou de ser `first` e virou `programa_final`. Isso ajuda quando o Makefile usa nomes ou pastas diferentes do padrão. (`-MQ` faz o mesmo, protegendo caracteres especiais.)

### 16. `-MP`: alvos "falsos" para cada dependência
**O que faz:** além da regra principal, cria uma regra vazia para cada arquivo de que o programa depende.
**Comando:** `nasm -M -MP -I include/ first.asm`
```
first : first.asm include/meu_io.inc

first.asm :

include/meu_io.inc :
```
**Explicação:** se um dia o `meu_io.inc` for apagado ou renomeado, o `make` não para com o erro "não sei como gerar include/meu_io.inc", porque existe uma regra vazia para ele.

### 17. `-D` / `-d`: definir macro pela linha de comando
**O que faz:** equivale a escrever `%define NOME` no topo do fonte. Aceita valor: `-DNOME=valor`. `-d` minúsculo é sinônimo.
**Comando:** `nasm -f elf64 -I include/ -dDEBUG first.asm -o tmp/debug.o`
```
$ printf '5\n3\n' | ./tmp/debug
Enter a number: Enter another number: DEBUG: soma = 8
You entered 5 and 3, the sum of these is 8
$ ... -DDEBUG ... && cmp tmp/debug.o tmp/debug2.o && echo ...
iguais: -d e -D fazem o mesmo
```
**Explicação:** com `DEBUG` definido, o bloco `%ifdef DEBUG` entrou no programa e apareceu a linha `DEBUG: soma = 8`, que faz o papel do `dump_regs` do Carter. O mesmo fonte gera uma versão de depuração e uma normal sem mudar nenhuma linha. Os objetos gerados com `-d` e `-D` são idênticos byte a byte.

### 18. `-U` / `-u`: remover definição de macro
**O que faz:** equivale a `%undef NOME`. As opções são processadas na ordem em que aparecem, então `-u` desfaz um `-d` anterior. `-u` minúsculo é sinônimo.
**Comando:** `nasm -f elf64 -I include/ -dDEBUG -uDEBUG first.asm -o tmp/semdebug.o`
```
$ printf '5\n3\n' | ./tmp/semdebug
Enter a number: Enter another number: You entered 5 and 3, the sum of these is 8
```
**Explicação:** `DEBUG` foi definido e logo depois removido, então a linha de depuração não aparece. Isso é útil quando um script sempre passa `-dDEBUG` e se quer anular essa definição numa montagem específica.

### 19. `-I` / `-i`: pasta de includes
**O que faz:** acrescenta uma pasta à lista onde o NASM procura os arquivos de `%include`. A barra final é necessária, porque o NASM só cola o texto na frente do nome. `-i` é sinônimo antigo.
**Comando:** sem e com `-I include/`
```
$ nasm -f elf64 first.asm -o tmp/semI.o
first.asm:20: error: unable to open include file `meu_io.inc': No such file or directory
$ nasm -f elf64 -I include/ first.asm -o tmp/comI.o
[codigo de saida: 0]
$ nasm -f elf64 -i include/ first.asm -o tmp/comi.o && echo ...
ok com -i (minusculo) tambem
```
**Explicação:** o fonte usa só `%include "meu_io.inc"`, sem caminho. Sem `-I`, o NASM procura apenas na pasta atual e não acha. Com `-I include/`, encontra e monta.

### 20. `-P`: pré-incluir um arquivo
**O que faz:** inclui um arquivo antes do fonte, como se houvesse um `%include` na primeira linha. `--include` é sinônimo.
**Comando:** `nasm -f elf64 -I include/ -P include/liga_debug.inc first.asm -o tmp/P.o`
```
    %define DEBUG                 ; (conteúdo de include/liga_debug.inc)
$ printf '5\n3\n' | ./tmp/P
Enter a number: Enter another number: DEBUG: soma = 8
You entered 5 and 3, the sum of these is 8
```
**Explicação:** o arquivo pré-incluído só contém `%define DEBUG`, e o efeito é o mesmo do `-dDEBUG`. É útil para aplicar um arquivo de configuração a vários fontes sem editá-los.

### 21. `--before`: inserir uma linha antes do fonte
**O que faz:** coloca uma linha de texto (normalmente uma diretiva) antes da primeira linha do fonte.
**Comando:** `nasm -f elf64 -I include/ --before '%define DEBUG' first.asm -o tmp/before.o`
```
$ printf '5\n3\n' | ./tmp/before
Enter a number: Enter another number: DEBUG: soma = 8
You entered 5 and 3, the sum of these is 8
```
**Explicação:** o resultado é o mesmo do `-d` e do `-P`. O `--before` aceita qualquer linha, sem precisar criar um arquivo. Nos itens 05 e 07 ele foi usado com `BITS 64` para trocar o modo do processador nos formatos `bin` e `dbg`.

### 22. `-g`: informação de depuração
**O que faz:** acrescenta ao objeto informações que ligam cada instrução à linha do fonte, para depuradores como o `gdb`. O código de máquina não muda.
**Comando:** `nasm -f elf64 -I include/ -g first.asm -o tmp/comg.o`
```
4288 tmp/comg.o
2736 tmp/semg.o
$ readelf -S -W tmp/comg.o | grep -o '\.debug_[a-z]*'
.debug_aranges  .debug_pubnames  .debug_info  .debug_abbrev  .debug_line  .debug_frame  .debug_loc
$ objdump -d -l tmp/comg | grep -m 3 'first.asm:'
/trabalho//first.asm:58
/trabalho//first.asm:28
/trabalho//first.asm:29
```
**Explicação:** o objeto cresceu de 2736 para 4288 bytes por causa das seções `.debug_*` (formato DWARF). Com elas, o `objdump -l` consegue dizer que a primeira instrução veio da linha 58 do `first.asm` (`call asm_main`) e as seguintes das linhas 28 e 29 (dentro da macro `sair`). O programa continua funcionando igual.

### 23. `-F`: formato da informação de depuração
**O que faz:** escolhe em qual formato o `-g` grava a depuração. Para `elf64` há `dwarf` (padrão, mais novo) e `stabs` (mais antigo).
**Comando:** `nasm -f elf64 -I include/ -g -F stabs first.asm -o tmp/stabs.o`
```
$ readelf -S -W tmp/stabs.o | grep -o '\.stab[a-z]*'
.stab
.stabstr
$ nasm -f elf64 -I include/ -g -F cv8 first.asm -o tmp/cv8.o
nasm: fatal: unrecognized debug format `cv8' for output format `elf64'
```
**Explicação:** com `stabs` as seções viram `.stab`/`.stabstr` em vez de `.debug_*`. O formato `cv8` (CodeView, do Windows) é recusado porque só vale para `win32`/`win64`. Ou seja, cada formato de saída aceita apenas alguns formatos de depuração.

### 24. `-y`: listar formatos de depuração
**O que faz:** mostra quais formatos de depuração (`-F`) cada formato de saída (`-f`) aceita. Não aparece no `nasm -h` desta versão, mas continua funcionando.
**Comando:** `nasm -f elf64 -y`
```
       elf64:     dwarf     ELF64 (x86-64) dwarf (newer) [default]
                  stabs     ELF64 (x86-64) stabs (older)
       win64:     cv8       Codeview 8+ [default]
```
**Explicação:** confirma o resultado do item 23: `elf64` aceita `dwarf` e `stabs`, e `cv8` só existe para Windows. A lista impressa é a mesma para qualquer `-f`.

### 25. `-O`: otimização (`-O0`, `-Ox`, `-Ov`)
**O que faz:** controla se o NASM procura a codificação mais curta para cada instrução. `-O0` não otimiza: números e saltos usam o tamanho grande. `-Ox` é o padrão e faz várias passadas para encurtar tudo o que puder. `-Ov` mostra quantas passadas foram feitas.
**Comando:** `nasm -f elf64 -I include/ -O0 first.asm -o tmp/O0.o` (e `-Ox`, `-Ov`)
```
   text	   data	    bss	    dec	    hex	filename
    651	     84	     37	    772	    304	tmp/O0.o
    527	     84	     37	    648	    288	tmp/Ox.o
-O0:  18f:  48 69 db 0a 00 00 00           imul   rbx,rbx,0xa
      1ce:  48 b8 3c 00 00 00 00 00 00 00  movabs rax,0x3c
-Ox:  12d:  48 6b db 0a                    imul   rbx,rbx,0xa
      15c:  b8 3c 00 00 00                 mov    eax,0x3c
$ nasm -f elf64 -I include/ -Ov first.asm -o tmp/Ov.o
first.asm: info: assembly required 1+1+2 passes
```
**Explicação:** com `-O0` o código ficou **124 bytes** maior (651 × 527). Há dois exemplos:
- `imul rbx, rbx, 10`: o `-O0` guarda o 10 em 4 bytes (7 bytes no total). O `-Ox` usa a forma de 1 byte (4 bytes no total).
- `mov rax, 60` (macro `sair`): o `-O0` gera `movabs` com o número em **8 bytes** (10 bytes no total). O `-Ox` troca por `mov eax, 60` (5 bytes), que dá o mesmo resultado porque escrever em `EAX` zera a parte de cima do `RAX`.

Em 64 bits essa diferença aparece em todos os `mov reg, número` das rotinas. Os dois executáveis funcionam igual.

### 26. `-w`: ligar e desligar avisos
**O que faz:** `-w+nome` liga e `-w-nome` desliga um tipo de aviso (`-Wnome`/`-Wno-nome` são equivalentes). O aviso `user` corresponde à diretiva `%warning` do fonte, ativada aqui com `-dAVISO`.
**Comando:** `nasm ... -dAVISO first.asm`, depois com `-w-user`, depois com `-w+all`
```
$ nasm -f elf64 -I include/ -dAVISO first.asm -o tmp/w.o
first.asm:35: warning: first.asm montado com AVISO definido [-w+user]
$ nasm -f elf64 -I include/ -dAVISO -w-user first.asm -o tmp/w.o
[codigo de saida: 0]
$ nasm -f elf64 -I include/ -w+all first.asm -o tmp/w.o
[codigo de saida: 0]
```
**Explicação:** o próprio aviso indica qual chave o controla (`[-w+user]`). Com `-w-user` ele some e a montagem continua normal. Mesmo com `-w+all`, que liga todos os avisos, o programa base não gerou nenhum, o que indica que o código está limpo.

### 27. `-Werror`: avisos viram erros
**O que faz:** transforma avisos em erros. A montagem falha e o objeto não é gerado. `-w+error=nome` faz isso só para um tipo de aviso.
**Comando:** `nasm -f elf64 -I include/ -dAVISO -Werror first.asm -o tmp/werror.o`
```
first.asm:35: error: first.asm montado com AVISO definido [-w+error=user]
[codigo de saida: 1]
$ ls tmp/werror.o
ls: cannot access 'tmp/werror.o': No such file or directory
$ nasm -f elf64 -I include/ -Werror first.asm -o tmp/werror.o && echo ...
sem avisos: montou normalmente
```
**Explicação:** a mesma mensagem passou de `warning` para `error`, o NASM saiu com código 1 e apagou o objeto. Sem `-dAVISO` não há aviso, então `-Werror` não muda nada. É comum em projetos que não aceitam nenhum aviso.

### 28. `--keep-all`: não apagar a saída em caso de erro
**O que faz:** normalmente, quando há erro, o NASM apaga o arquivo de saída incompleto. Com `--keep-all`, ele deixa o arquivo no disco.
**Comando:** `nasm -f elf64 -I include/ -dAVISO -Werror --keep-all first.asm -o tmp/keep.o`
```
(sem --keep-all)  ls: cannot access 'tmp/keep.o': No such file or directory
(com --keep-all)  -rw-rw-rw- 1 root root 0 Nov 30 01:24 tmp/keep.o
```
**Explicação:** com o mesmo erro, o arquivo continua existindo (aqui com 0 bytes, porque o erro aconteceu antes de qualquer escrita). A opção serve para examinar o que foi gerado até o ponto do erro.

### 29. `-X`: formato das mensagens de erro
**O que faz:** escolhe como o NASM escreve a posição do erro. `gnu` (padrão) usa `arquivo:linha:` e `vc` usa `arquivo(linha) :`, como o Visual C++.
**Comando:** `nasm ... -dAVISO -Xgnu first.asm` e `-Xvc`
```
first.asm:35: warning: first.asm montado com AVISO definido [-w+user]
first.asm(35) : warning: first.asm montado com AVISO definido [-w+user]
```
**Explicação:** a mensagem é a mesma, mas a posição está escrita de outro jeito. Assim, editores e IDEs (VS Code, Visual Studio) conseguem reconhecer a mensagem e pular direto para a linha.

### 30. `-s`: mensagens para a saída padrão
**O que faz:** envia os erros e avisos para a saída padrão (stdout) em vez da saída de erros (stderr).
**Comando:** `nasm ... -dAVISO first.asm 2>/dev/null` e depois o mesmo com `-s`
```
(sem -s)  (nada apareceu: a mensagem foi para stderr, que foi descartado)
(com -s)  first.asm:35: warning: first.asm montado com AVISO definido [-w+user]
```
**Explicação:** `2>/dev/null` descarta tudo o que vai para stderr. Sem `-s`, o aviso foi descartado. Com `-s`, ele foi para stdout e apareceu. Isso facilita usar `| less` ou `| grep` nas mensagens.

### 31. `-Z`: mensagens para um arquivo
**O que faz:** grava os erros e avisos num arquivo em vez de mostrar na tela.
**Comando:** `nasm -f elf64 -I include/ -dAVISO -Z tmp/erros.txt first.asm -o tmp/Z.o`
```
[codigo de saida: 0]          (nada na tela)
$ cat tmp/erros.txt
first.asm:35: warning: first.asm montado com AVISO definido [-w+user]
```
**Explicação:** a tela ficou limpa e o aviso foi parar em `tmp/erros.txt`. É útil para guardar um registro da compilação.

### 32. `-@`: arquivo de resposta
**O que faz:** lê as opções de um arquivo texto, uma por linha. Serve quando a linha de comando fica longa demais ou quando se quer guardar uma "receita" de montagem.
**Comando:** `nasm -@ tmp/opcoes.rsp first.asm`
```
$ cat tmp/opcoes.rsp
-f elf64
-I include/
-dDEBUG
-o tmp/rsp.o
$ printf '5\n3\n' | ./tmp/rsp
Enter a number: Enter another number: DEBUG: soma = 8
You entered 5 and 3, the sum of these is 8
```
**Explicação:** as quatro opções vieram do arquivo. O objeto foi para `tmp/rsp.o` com `DEBUG` ligado, como se tudo tivesse sido digitado na linha de comando.

### 33. `--prefix`: prefixo nos símbolos globais
**O que faz:** acrescenta um texto no começo do nome de todo símbolo `global`, `extern` ou `common`. É usado para compatibilidade com convenções de nomes, por exemplo o `_` que o macOS coloca na frente de funções C (`--prefix _`).
**Comando:** `nasm -f elf64 -I include/ --prefix meu first.asm -o tmp/prefix.o`
```
(normal)    0000000000000154 T _start
(--prefix)  0000000000000154 T meu_start
$ ld tmp/prefix.o -o tmp/prefix
ld: warning: cannot find entry symbol _start; defaulting to 0000000000401000
$ ld -e meu_start tmp/prefix.o -o tmp/prefix && printf '5\n3\n' | ./tmp/prefix
... You entered 5 and 3, the sum of these is 8
```
**Explicação:** o único símbolo global, `_start`, virou `meu_start`. O `ld` procura `_start` por padrão e avisou que não achou. Com `-e meu_start`, que diz ao ligador qual é o ponto de entrada, o programa funciona. Os endereços agora aparecem com 16 dígitos hexadecimais (64 bits).

### 34. `--postfix`: sufixo nos símbolos globais
**O que faz:** igual ao `--prefix`, mas acrescenta o texto no fim do nome.
**Comando:** `nasm -f elf64 -I include/ --postfix _v2 first.asm -o tmp/postfix.o`
```
0000000000000154 T _start_v2
$ nasm -f elf64 -I include/ --suffix _v2 first.asm -o tmp/suffix.o
nasm: error: unrecognized option `--suffix'
$ ld -e _start_v2 tmp/postfix.o ... | ./tmp/postfix
... You entered 5 and 3, the sum of these is 8
```
**Explicação:** `_start` virou `_start_v2`. **Curiosidade:** o `nasm -h` desta versão anuncia `--suffix`, mas a opção é recusada. O nome que funciona é `--postfix`, uma diferença entre a ajuda e o programa na versão 2.16.01.

### 35. `--lprefix`: prefixo nos símbolos locais
**O que faz:** igual ao `--prefix`, mas para os símbolos **não globais**, ou seja, os rótulos internos que aparecem na tabela de símbolos. (`--lpostfix` coloca no fim.)
**Comando:** `nasm -f elf64 -I include/ --lprefix L_ first.asm -o tmp/lprefix.o`
```
(normal)     0000000000000163 t asm_main       (--lprefix)  0000000000000163 t L_asm_main
             000000000000005e t print_int                   000000000000005e t L_print_int
             0000000000000000 t print_string                0000000000000000 t L_print_string
$ printf '5\n3\n' | ./tmp/lprefix
... You entered 5 and 3, the sum of these is 8
```
**Explicação:** no `nm`, `T` maiúsculo indica símbolo global e `t` minúsculo indica símbolo local. Todos os rótulos locais ganharam `L_`, e `_start` (global) ficou igual. Como o ligador não usa os símbolos locais, o programa continua funcionando sem mudar o `ld`.

---

## 3. Resumo das opções

| # | Opção | Categoria | Efeito visível |
|---|---|---|---|
| 01–02 | `-h`, `-v` | informação | ajuda / versão |
| 03, 05–07 | `-f elf64 / bin / elf32 / dbg` | formato de saída | ELF64 ok; bin e dbg exigem `BITS 64`; elf32 recusa código de 64 bits |
| 04 | `-o` | saída | nome do objeto |
| 08–09 | `-l`, `-Lm` | listagem | endereço + bytes de cada linha; macros detalhadas |
| 10–11 | `-E`, `-a` | pré-processador | só pré-processa / pula o pré-processador |
| 12–16 | `-M`, `-MF`, `-MD`, `-MT`, `-MP` | dependências | regras de Makefile |
| 17–21 | `-D`, `-U`, `-I`, `-P`, `--before` | pré-processador | liga/desliga o `DEBUG`, acha o include, força `BITS 64` |
| 22–24 | `-g`, `-F`, `-y` | depuração | seções `.debug_*` / `.stab` |
| 25 | `-O0/-Ox/-Ov` | otimização | 651 × 527 bytes de código |
| 26–31 | `-w`, `-Werror`, `--keep-all`, `-X`, `-s`, `-Z` | mensagens | controla avisos, formato e destino |
| 32 | `-@` | entrada | opções lidas de arquivo |
| 33–35 | `--prefix`, `--postfix`, `--lprefix` | símbolos | renomeia símbolos no `nm` |

---

## 4. Como rodar

Tudo roda dentro do container `nasm` (Ubuntu x86-64). A pasta do trabalho aparece nele como `/trabalho`.

```bash
# se o container estiver parado
docker start nasm

# montar, ligar e rodar com entrada automática (5 e 3)
docker exec -w /trabalho nasm bash build.sh run

# versão com DEBUG (mostra "DEBUG: soma = X")
docker exec -w /trabalho nasm bash build.sh debug

# rodar digitando os números (precisa de -it para usar o teclado)
docker exec -it -w /trabalho nasm ./first

# rodar todos os testes de opções -> resultados/NN-opcao.txt
docker exec -w /trabalho nasm bash testar.sh

# apagar arquivos gerados
docker exec -w /trabalho nasm bash build.sh clean
```

À mão, dentro do container:
```bash
nasm -f elf64 -I include/ first.asm -o first.o    # montar
ld first.o -o first                               # ligar
./first                                           # rodar
```

Arquivos:
- `first.asm`: programa base (exemplo da aula adaptado para 64 bits)
- `include/meu_io.inc`: `print_string`, `print_int`, `read_int`, `print_nl` e as macros
- `include/liga_debug.inc`: usado só no teste do `-P`
- `build.sh`: monta, liga e roda (o container não tem `make`)
- `testar.sh`: roda as 35 execuções de opções
- `resultados/`: saída real de cada teste
- `tmp/`: objetos e executáveis criados pelos testes
