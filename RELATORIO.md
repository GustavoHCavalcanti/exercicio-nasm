# Teste de opções da linha de comando do NASM

**Disciplina:** Software Básico (UnB)
**Ambiente:** NASM 2.16.01 e GNU ld 2.42 num container Ubuntu 24.04 x86-64 (Docker/OrbStack). O programa é de 32 bits: `nasm -f elf32`, `ld -m elf_i386`, chamadas de sistema por `int 0x80`.

Todas as saídas mostradas abaixo foram copiadas dos arquivos em `resultados/`, que o script `testar.sh` gera.

---

## 1. Programa base

### O original
O `first.asm` do Paul Carter lê dois inteiros e imprime a soma. Ele depende de três coisas externas:

1. **`asm_io.inc` / `asm_io.asm`**: rotinas `print_string`, `print_int`, `read_int`, `print_nl` e as macros `dump_regs`/`dump_mem`. Por dentro, elas chamam `printf`/`scanf` da biblioteca C.
2. **`driver.c`**: um `main()` em C que chama `_asm_main`.
3. **gcc**: para ligar tudo com a biblioteca C.

### O que foi trocado e por quê

| Original (Carter) | Versão adaptada | Motivo |
|---|---|---|
| `%include "asm_io.inc"` | `%include "meu_io.inc"` (em `include/`) | Rotinas próprias, que usam só chamadas de sistema do Linux. |
| `print_string`, `print_int`, `read_int`, `print_nl` com `printf`/`scanf` | Mesmos nomes e mesma convenção (argumento/retorno em `EAX`), feitos com `int 0x80` (`write` = 4, `read` = 3) | Sem dependência da biblioteca C. |
| `driver.c` chama `_asm_main` | `_start` (ponto de entrada do Linux) faz `call asm_main` e depois `exit` | Programa standalone, sem C. |
| `dump_regs 1` / `dump_mem 2, outmsg1, 1` | Bloco `%ifdef DEBUG` que imprime `DEBUG: soma = X` | Essas macros dependem do código C do Carter. O bloco condicional permite demonstrar `-d`/`-u`. |
| ligação com `gcc` | `ld -m elf_i386 first.o -o first` | Não existe mais código C para ligar. |

O corpo de `asm_main` continua igual ao da aula: `enter`/`pusha`, mesmas mensagens, mesmas variáveis (`prompt1`, `input1`, `outmsg1`...) e a mesma sequência de chamadas.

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

$ printf -- "-2147483648\n0\n" | ./first
Enter a number: Enter another number: You entered -2147483648 and 0, the sum of these is -2147483648
```
(Os prompts aparecem colados porque a entrada vem de um pipe e não é ecoada na tela. Rodando no terminal com o teclado, cada número aparece depois do seu prompt.)

`read_int` lê **um caractere por vez** até o Enter. Se ele lesse um bloco de bytes, o primeiro `read` poderia consumir `"5\n3\n"` inteiro de uma vez, e o segundo número se perderia.

---

## 2. Opções testadas

Foram testadas **32 opções diferentes** em 35 itens (o `-f` aparece com três formatos). Em todos os itens, `-I include/` aparece só porque o `first.asm` precisa achar o `meu_io.inc` (ver item 19).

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

### 03. `-f elf32`: formato de saída ELF de 32 bits
**O que faz:** escolhe o formato do arquivo objeto. `elf32` é o formato de objeto do Linux para i386 e é o que o `ld -m elf_i386` espera. Sem `-f`, o padrão é `bin`.
**Comando:** `nasm -f elf32 -I include/ first.asm -o tmp/elf32.o`, depois `ld` e execução
```
$ readelf -h tmp/elf32.o | grep -E 'Class|Type|Machine'
  Class:                             ELF32
  Type:                              REL (Relocatable file)
  Machine:                           Intel 80386
$ printf '5\n3\n' | ./tmp/elf32
Enter a number: Enter another number: You entered 5 and 3, the sum of these is 8
```
**Explicação:** o `.o` é um ELF32 *relocável*: os endereços ainda não são finais. O `ld` resolve os endereços e gera o executável, que funciona.

### 04. `-o`: nome do arquivo de saída
**O que faz:** define o nome do arquivo gerado. Sem `-o`, o NASM usa o nome do fonte trocando a extensão (`first.asm` → `first.o` no formato ELF).
**Comando:** `nasm -f elf32 -I include/ first.asm -o tmp/meu_nome_qualquer.o`
```
$ ls tmp/*.o
tmp/elf32.o
tmp/meu_nome_qualquer.o
$ nasm -f elf32 -I include/ first.asm; ls first.o && rm first.o
first.o
```
**Explicação:** com `-o` o objeto ganhou o nome pedido. Sem `-o`, apareceu o `first.o` padrão.

### 05. `-f bin`: binário puro
**O que faz:** gera só os bytes do código e dos dados, sem cabeçalho, sem tabela de símbolos e sem informação para o ligador. Serve para setor de boot, `.COM` do DOS e sistemas embarcados. Nesse formato o NASM começa em **16 bits** (`BITS 16`).
**Comando:** `nasm -f bin -I include/ first.asm -o tmp/first.bin`
```
$ od -A x -t x1z tmp/elf32.o | head -n 1          (para comparar)
000000 7f 45 4c 46 01 01 01 00 ...  >.ELF............<
$ od -A x -t x1z tmp/first.bin | head -n 4
000000 60 66 89 c6 66 ba 00 00 00 00 67 80 3c 16 00 74  >`f..f.....g.<..t<
$ ./tmp/first.bin
./tmp/first.bin: cannot execute binary file: Exec format error
```
**Explicação:** o `.o` ELF começa com a "assinatura" `7f 45 4c 46` (`.ELF`). O `.bin` já começa direto com código: `60` é o `pusha` da primeira rotina. Os vários bytes `66`/`67` são prefixos de tamanho que aparecem porque o código de 32 bits foi montado em modo 16 bits. O Linux não reconhece o arquivo como executável (*Exec format error*).

### 06. `-f elf64`: ELF de 64 bits
**O que faz:** gera objeto para x86-64. O NASM passa a montar em modo 64 bits (`BITS 64`).
**Comando:** `nasm -f elf64 -I include/ first.asm -o tmp/elf64.o`
```
include/meu_io.inc:47: error: instruction not supported in 64-bit mode
include/meu_io.inc:106: error: instruction not supported in 64-bit mode
...
first.asm:60: error: instruction not supported in 64-bit mode
[codigo de saida: 1]
```
**Explicação:** as linhas acusadas são `pusha`/`popa` (que não existem em 64 bits) e `push`/`pop` de registradores de 32 bits (em 64 bits a pilha só aceita registradores de 64). Isso mostra que o formato de saída também determina o modo do processador. Código de 32 bits não vira 64 bits só trocando o `-f`.

### 07. `-f dbg`: rastreamento interno
**O que faz:** em vez de um objeto, gera um texto que registra tudo o que o montador mandou para a etapa de saída: seções, rótulos e passadas. É um formato para depurar o próprio NASM.
**Comando:** `nasm -f dbg -I include/ first.asm -o tmp/first.dbg`
```
NASM Output format debug dump
input file  = first.asm
*** pass reset: pass = 1 (first)
section_names .data () pass 1 (first) : returning 4
*** pass reset: pass = 2 (optimize)
herelabel sinal_menos type 0 (seg 00000004) -> 00000004
$ grep -c '' tmp/first.dbg
992
```
**Explicação:** dá para ver o NASM criando as seções `.data`, `.bss` e `.text` e fazendo várias passadas (`first`, `optimize`...) até fixar os endereços. São 992 linhas para um programa pequeno.

### 08. `-l`: arquivo de listagem
**O que faz:** gera um arquivo texto com cada linha do fonte ao lado do endereço (deslocamento) e dos bytes de máquina gerados.
**Comando:** `nasm -f elf32 -I include/ first.asm -o tmp/l.o -l tmp/first.lst`
```
    53                                  _start:
    54 000000F2 E809000000                  call asm_main
    55                                      sair eax
    24 000000F7 89C3                <1>  mov ebx, %1
    25 000000F9 B801000000          <1>  mov eax, SYS_EXIT
    26 000000FE CD80                <1>  int 0x80
    62 00000105 B8[02000000]                mov  eax, prompt1
```
**Explicação:** as colunas são o número da linha, o deslocamento dentro da seção e os bytes gerados. `CD80` é o `int 0x80`. `<1>` marca linhas vindas da expansão de uma macro. `[02000000]` entre colchetes é um endereço que o ligador ainda vai corrigir (relocação).

### 09. `-L`: opções extras da listagem (`-Lm`)
**O que faz:** acrescenta informações ao arquivo do `-l`. `-Lm` mostra cada chamada de macro multilinha com os parâmetros já substituídos. Também existem `-Le` (saída pré-processada), `-Ls` (macros de linha), `-Lb` e `-L+` (todas).
**Comando:** `nasm -f elf32 -I include/ first.asm -o tmp/L.o -l tmp/com_Lm.lst -Lm`
```
tmp/sem_L.lst:280
tmp/com_Lm.lst:285
   55                                      sair eax
   55                                   ;;; [macro] sair {eax}
   24 000000F7 89C3                <1>  mov ebx, %1
```
**Explicação:** a listagem ganhou 5 linhas, uma por chamada de macro (`sair` uma vez, `escrever` quatro vezes). A linha `;;; [macro] sair {eax}` mostra que `%1` recebeu `eax`.

### 10. `-E`: só pré-processar
**O que faz:** roda apenas o pré-processador e imprime o resultado. Os `%include` ficam colados no texto, as macros são expandidas, os `%ifdef` são resolvidos e os comentários somem. Nada é montado. `-e` faz o mesmo.
**Comando:** `nasm -E -I include/ first.asm -o tmp/first.i`
```
161:_start:
162- call asm_main
163-%line 24+1 first.asm
164- mov ebx, eax
165- mov eax, 1
166- int 0x80
$ grep -c 'DEBUG' tmp/first.i
0
$ nasm -E -dDEBUG -I include/ first.asm | grep -n 'dbgmsg'
151:dbgmsg db "DEBUG: soma = ", 0
192: mov eax, dbgmsg
```
**Explicação:** `sair eax` virou três instruções e `SYS_EXIT` virou o número `1`. Sem `-dDEBUG`, o bloco de depuração some por completo do texto (0 ocorrências). Com `-dDEBUG`, a variável `dbgmsg` e o código que a usa aparecem. As linhas `%line` guardam a linha original para as mensagens de erro.

### 11. `-a`: não pré-processar
**O que faz:** o contrário do `-E`. O NASM monta o fonte como está, sem passar pelo pré-processador. Só serve para arquivos que não usam nenhuma diretiva `%`.
**Comando:** `nasm -a -f elf32 -I include/ first.asm -o tmp/a.o`
```
first.asm:24: error: `%1': not in a macro call
first.asm:34: error: parser: instruction expected
first.asm:44: error: label `segment' inconsistently redefined
```
**Explicação:** `%include`, `%define`, `%macro` e `%ifdef` não são executados. O montador encontra `%1` solto e nomes como `SYS_EXIT` que nunca foram definidos, e falha. Isso mostra que o programa depende do pré-processador.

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
**Comando:** `nasm -f elf32 -I include/ first.asm -o tmp/md.o -MD tmp/md.dep`
```
$ cat tmp/md.dep
tmp/md.o : first.asm
$ ls -l tmp/md.o
-rw-rw-rw- 1 root root 1888 Nov 27 22:12 tmp/md.o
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
**Comando:** `nasm -f elf32 -I include/ -dDEBUG first.asm -o tmp/debug.o`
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
**Comando:** `nasm -f elf32 -I include/ -dDEBUG -uDEBUG first.asm -o tmp/semdebug.o`
```
$ printf '5\n3\n' | ./tmp/semdebug
Enter a number: Enter another number: You entered 5 and 3, the sum of these is 8
```
**Explicação:** `DEBUG` foi definido e logo depois removido, então a linha de depuração não aparece. Isso é útil quando um script sempre passa `-dDEBUG` e se quer anular essa definição numa montagem específica.

### 19. `-I` / `-i`: pasta de includes
**O que faz:** acrescenta uma pasta à lista onde o NASM procura os arquivos de `%include`. A barra final é necessária, porque o NASM só cola o texto na frente do nome. `-i` é sinônimo antigo.
**Comando:** sem e com `-I include/`
```
$ nasm -f elf32 first.asm -o tmp/semI.o
first.asm:16: error: unable to open include file `meu_io.inc': No such file or directory
$ nasm -f elf32 -I include/ first.asm -o tmp/comI.o
[codigo de saida: 0]
$ nasm -f elf32 -i include/ first.asm -o tmp/comi.o && echo ...
ok com -i (minusculo) tambem
```
**Explicação:** o fonte usa só `%include "meu_io.inc"`, sem caminho. Sem `-I`, o NASM procura apenas na pasta atual e não acha. Com `-I include/`, encontra e monta.

### 20. `-P`: pré-incluir um arquivo
**O que faz:** inclui um arquivo antes do fonte, como se houvesse um `%include` na primeira linha. `--include` é sinônimo.
**Comando:** `nasm -f elf32 -I include/ -P include/liga_debug.inc first.asm -o tmp/P.o`
```
    %define DEBUG                 ; (conteúdo de include/liga_debug.inc)
$ printf '5\n3\n' | ./tmp/P
Enter a number: Enter another number: DEBUG: soma = 8
You entered 5 and 3, the sum of these is 8
```
**Explicação:** o arquivo pré-incluído só contém `%define DEBUG`, e o efeito é o mesmo do `-dDEBUG`. É útil para aplicar um arquivo de configuração a vários fontes sem editá-los.

### 21. `--before`: inserir uma linha antes do fonte
**O que faz:** coloca uma linha de texto (normalmente uma diretiva do pré-processador) antes da primeira linha do fonte.
**Comando:** `nasm -f elf32 -I include/ --before '%define DEBUG' first.asm -o tmp/before.o`
```
$ printf '5\n3\n' | ./tmp/before
Enter a number: Enter another number: DEBUG: soma = 8
You entered 5 and 3, the sum of these is 8
```
**Explicação:** o resultado é o mesmo do `-d` e do `-P`. O `--before` aceita qualquer linha, por exemplo `%define X 10` ou `BITS 32`, sem precisar criar um arquivo.

### 22. `-g`: informação de depuração
**O que faz:** acrescenta ao objeto informações que ligam cada instrução à linha do fonte, para depuradores como o `gdb`. O código de máquina não muda.
**Comando:** `nasm -f elf32 -I include/ -g first.asm -o tmp/comg.o`
```
2976 tmp/comg.o
1888 tmp/semg.o
$ readelf -S -W tmp/comg.o | grep -o '\.debug_[a-z]*'
.debug_aranges  .debug_pubnames  .debug_info  .debug_abbrev  .debug_line  .debug_frame  .debug_loc
$ objdump -d -l tmp/comg | grep -m 3 'first.asm:'
/trabalho//first.asm:54
/trabalho//first.asm:24
```
**Explicação:** o objeto cresceu de 1888 para 2976 bytes por causa das seções `.debug_*` (formato DWARF). Com elas, o `objdump -l` consegue dizer que a primeira instrução veio da linha 54 do `first.asm` (`call asm_main`). O programa continua funcionando igual.

### 23. `-F`: formato da informação de depuração
**O que faz:** escolhe em qual formato o `-g` grava a depuração. Para `elf32` há `dwarf` (padrão, mais novo) e `stabs` (mais antigo).
**Comando:** `nasm -f elf32 -I include/ -g -F stabs first.asm -o tmp/stabs.o`
```
$ readelf -S -W tmp/stabs.o | grep -o '\.stab[a-z]*'
.stab
.stabstr
$ nasm -f elf32 -I include/ -g -F cv8 first.asm -o tmp/cv8.o
nasm: fatal: unrecognized debug format `cv8' for output format `elf32'
```
**Explicação:** com `stabs` as seções viram `.stab`/`.stabstr` em vez de `.debug_*`. O formato `cv8` (CodeView, do Windows) é recusado porque só vale para `win32`/`win64`. Ou seja, cada formato de saída aceita apenas alguns formatos de depuração.

### 24. `-y`: listar formatos de depuração
**O que faz:** mostra quais formatos de depuração (`-F`) cada formato de saída (`-f`) aceita. Não aparece no `nasm -h` desta versão, mas continua funcionando.
**Comando:** `nasm -f elf32 -y`
```
       elf32:     dwarf     ELF32 (i386) dwarf (newer) [default]
                  stabs     ELF32 (i386) stabs (older)
       win32:     cv8       Codeview 8+ [default]
```
**Explicação:** confirma o resultado do item 23: `elf32` aceita `dwarf` e `stabs`, e `cv8` só existe para Windows.

### 25. `-O`: otimização (`-O0`, `-Ox`, `-Ov`)
**O que faz:** controla se o NASM procura a codificação mais curta para cada instrução. `-O0` não otimiza: números e saltos usam o tamanho grande. `-Ox` é o padrão e faz várias passadas para encurtar tudo o que puder. `-Ov` mostra quantas passadas foram feitas.
**Comando:** `nasm -f elf32 -I include/ -O0 first.asm -o tmp/O0.o` (e `-Ox`, `-Ov`)
```
   text	   data	    bss	    dec	    hex	filename
    405	     84	     21	    510	    1fe	tmp/O0.o
    384	     84	     21	    489	    1e9	tmp/Ox.o
-O0:  de:	69 f6 0a 00 00 00    	imul   esi,esi,0xa
-Ox:  d5:	6b f6 0a             	imul   esi,esi,0xa
$ nasm -f elf32 -I include/ -Ov first.asm -o tmp/Ov.o
first.asm: info: assembly required 1+1+2 passes
```
**Explicação:** o código ficou 21 bytes maior com `-O0`. Exemplo: em `imul esi, esi, 10`, o `-O0` guarda o 10 em 4 bytes (`0a 00 00 00`, opcode `69`). O `-Ox` percebe que 10 cabe em 1 byte e usa a forma curta (opcode `6b`), economizando 3 bytes. O mesmo acontece com saltos e `cmp`. Os dois executáveis funcionam igual.

### 26. `-w`: ligar e desligar avisos
**O que faz:** `-w+nome` liga e `-w-nome` desliga um tipo de aviso (`-Wnome`/`-Wno-nome` são equivalentes). O aviso `user` corresponde à diretiva `%warning` do fonte, ativada aqui com `-dAVISO`.
**Comando:** `nasm ... -dAVISO first.asm`, depois com `-w-user`, depois com `-w+all`
```
$ nasm -f elf32 -I include/ -dAVISO first.asm -o tmp/w.o
first.asm:31: warning: first.asm montado com AVISO definido [-w+user]
$ nasm -f elf32 -I include/ -dAVISO -w-user first.asm -o tmp/w.o
[codigo de saida: 0]
$ nasm -f elf32 -I include/ -w+all first.asm -o tmp/w.o
[codigo de saida: 0]
```
**Explicação:** o próprio aviso indica qual chave o controla (`[-w+user]`). Com `-w-user` ele some e a montagem continua normal. Mesmo com `-w+all`, que liga todos os avisos, o programa base não gerou nenhum, o que indica que o código está limpo.

### 27. `-Werror`: avisos viram erros
**O que faz:** transforma avisos em erros. A montagem falha e o objeto não é gerado. `-w+error=nome` faz isso só para um tipo de aviso.
**Comando:** `nasm -f elf32 -I include/ -dAVISO -Werror first.asm -o tmp/werror.o`
```
first.asm:31: error: first.asm montado com AVISO definido [-w+error=user]
[codigo de saida: 1]
$ ls tmp/werror.o
ls: cannot access 'tmp/werror.o': No such file or directory
$ nasm -f elf32 -I include/ -Werror first.asm -o tmp/werror.o && echo ...
sem avisos: montou normalmente
```
**Explicação:** a mesma mensagem passou de `warning` para `error`, o NASM saiu com código 1 e apagou o objeto. Sem `-dAVISO` não há aviso, então `-Werror` não muda nada. É comum em projetos que não aceitam nenhum aviso.

### 28. `--keep-all`: não apagar a saída em caso de erro
**O que faz:** normalmente, quando há erro, o NASM apaga o arquivo de saída incompleto. Com `--keep-all`, ele deixa o arquivo no disco.
**Comando:** `nasm -f elf32 -I include/ -dAVISO -Werror --keep-all first.asm -o tmp/keep.o`
```
(sem --keep-all)  ls: cannot access 'tmp/keep.o': No such file or directory
(com --keep-all)  -rw-rw-rw- 1 root root 0 Nov 27 22:12 tmp/keep.o
```
**Explicação:** com o mesmo erro, o arquivo continua existindo (aqui com 0 bytes, porque o erro aconteceu antes de qualquer escrita). A opção serve para examinar o que foi gerado até o ponto do erro.

### 29. `-X`: formato das mensagens de erro
**O que faz:** escolhe como o NASM escreve a posição do erro. `gnu` (padrão) usa `arquivo:linha:` e `vc` usa `arquivo(linha) :`, como o Visual C++.
**Comando:** `nasm ... -dAVISO -Xgnu first.asm` e `-Xvc`
```
first.asm:31: warning: first.asm montado com AVISO definido [-w+user]
first.asm(31) : warning: first.asm montado com AVISO definido [-w+user]
```
**Explicação:** a mensagem é a mesma, mas a posição está escrita de outro jeito. Assim, editores e IDEs (VS Code, Visual Studio) conseguem reconhecer a mensagem e pular direto para a linha.

### 30. `-s`: mensagens para a saída padrão
**O que faz:** envia os erros e avisos para a saída padrão (stdout) em vez da saída de erros (stderr).
**Comando:** `nasm ... -dAVISO first.asm 2>/dev/null` e depois o mesmo com `-s`
```
(sem -s)  (nada apareceu: a mensagem foi para stderr, que foi descartado)
(com -s)  first.asm:31: warning: first.asm montado com AVISO definido [-w+user]
```
**Explicação:** `2>/dev/null` descarta tudo o que vai para stderr. Sem `-s`, o aviso foi descartado. Com `-s`, ele foi para stdout e apareceu. Isso facilita usar `| less` ou `| grep` nas mensagens.

### 31. `-Z`: mensagens para um arquivo
**O que faz:** grava os erros e avisos num arquivo em vez de mostrar na tela.
**Comando:** `nasm -f elf32 -I include/ -dAVISO -Z tmp/erros.txt first.asm -o tmp/Z.o`
```
[codigo de saida: 0]          (nada na tela)
$ cat tmp/erros.txt
first.asm:31: warning: first.asm montado com AVISO definido [-w+user]
```
**Explicação:** a tela ficou limpa e o aviso foi parar em `tmp/erros.txt`. É útil para guardar um registro da compilação.

### 32. `-@`: arquivo de resposta
**O que faz:** lê as opções de um arquivo texto, uma por linha. Serve quando a linha de comando fica longa demais ou quando se quer guardar uma "receita" de montagem.
**Comando:** `nasm -@ tmp/opcoes.rsp first.asm`
```
$ cat tmp/opcoes.rsp
-f elf32
-I include/
-dDEBUG
-o tmp/rsp.o
$ printf '5\n3\n' | ./tmp/rsp
Enter a number: Enter another number: DEBUG: soma = 8
You entered 5 and 3, the sum of these is 8
```
**Explicação:** as quatro opções vieram do arquivo. O objeto foi para `tmp/rsp.o` com `DEBUG` ligado, como se tudo tivesse sido digitado na linha de comando.

### 33. `--prefix`: prefixo nos símbolos globais
**O que faz:** acrescenta um texto no começo do nome de todo símbolo `global`, `extern` ou `common`. É usado para compatibilidade com convenções de nomes, por exemplo o `_` que Windows e macOS colocam na frente de funções C (`--prefix _`).
**Comando:** `nasm -f elf32 -I include/ --prefix meu first.asm -o tmp/prefix.o`
```
(normal)    000000f2 T _start
(--prefix)  000000f2 T meu_start
$ ld -m elf_i386 tmp/prefix.o -o tmp/prefix
ld: warning: cannot find entry symbol _start; defaulting to 08049000
$ ld -m elf_i386 -e meu_start tmp/prefix.o -o tmp/prefix && printf '5\n3\n' | ./tmp/prefix
... You entered 5 and 3, the sum of these is 8
```
**Explicação:** o único símbolo global, `_start`, virou `meu_start`. O `ld` procura `_start` por padrão e avisou que não achou. Com `-e meu_start`, que diz ao ligador qual é o ponto de entrada, o programa funciona.

### 34. `--postfix`: sufixo nos símbolos globais
**O que faz:** igual ao `--prefix`, mas acrescenta o texto no fim do nome.
**Comando:** `nasm -f elf32 -I include/ --postfix _v2 first.asm -o tmp/postfix.o`
```
000000f2 T _start_v2
$ nasm -f elf32 -I include/ --suffix _v2 first.asm -o tmp/suffix.o
nasm: error: unrecognized option `--suffix'
$ ld -m elf_i386 -e _start_v2 tmp/postfix.o ... | ./tmp/postfix
... You entered 5 and 3, the sum of these is 8
```
**Explicação:** `_start` virou `_start_v2`. **Curiosidade:** o `nasm -h` desta versão anuncia `--suffix`, mas a opção é recusada. O nome que funciona é `--postfix`, uma diferença entre a ajuda e o programa na versão 2.16.01.

### 35. `--lprefix`: prefixo nos símbolos locais
**O que faz:** igual ao `--prefix`, mas para os símbolos **não globais**, ou seja, os rótulos internos que aparecem na tabela de símbolos. (`--lpostfix` coloca no fim.)
**Comando:** `nasm -f elf32 -I include/ --lprefix L_ first.asm -o tmp/lprefix.o`
```
(normal)     00000100 t asm_main          (--lprefix)  00000100 t L_asm_main
             0000003c t print_int                      0000003c t L_print_int
             00000000 t print_string                   00000000 t L_print_string
$ printf '5\n3\n' | ./tmp/lprefix
... You entered 5 and 3, the sum of these is 8
```
**Explicação:** no `nm`, `T` maiúsculo indica símbolo global e `t` minúsculo indica símbolo local. Todos os rótulos locais ganharam `L_`, e `_start` (global) ficou igual. Como o ligador não usa os símbolos locais, o programa continua funcionando sem mudar o `ld`.

---

## 3. Resumo das opções

| # | Opção | Categoria | Efeito visível |
|---|---|---|---|
| 01–02 | `-h`, `-v` | informação | ajuda / versão |
| 03, 05–07 | `-f elf32 / bin / elf64 / dbg` | formato de saída | ELF ok; bin não executa; elf64 recusa código 32 bits; dbg = rastreamento |
| 04 | `-o` | saída | nome do objeto |
| 08–09 | `-l`, `-Lm` | listagem | endereço + bytes de cada linha; macros detalhadas |
| 10–11 | `-E`, `-a` | pré-processador | só pré-processa / pula o pré-processador |
| 12–16 | `-M`, `-MF`, `-MD`, `-MT`, `-MP` | dependências | regras de Makefile |
| 17–21 | `-D`, `-U`, `-I`, `-P`, `--before` | pré-processador | liga/desliga o `DEBUG`, acha o include |
| 22–24 | `-g`, `-F`, `-y` | depuração | seções `.debug_*` / `.stab` |
| 25 | `-O0/-Ox/-Ov` | otimização | 405 × 384 bytes de código |
| 26–31 | `-w`, `-Werror`, `--keep-all`, `-X`, `-s`, `-Z` | mensagens | controla avisos, formato e destino |
| 32 | `-@` | entrada | opções lidas de arquivo |
| 33–35 | `--prefix`, `--postfix`, `--lprefix` | símbolos | renomeia símbolos no `nm` |

---

## 4. Como rodar

Tudo roda dentro do container `nasm` (Ubuntu x86). A pasta do trabalho aparece nele como `/trabalho`.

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
nasm -f elf32 -I include/ first.asm -o first.o    # montar
ld -m elf_i386 first.o -o first                   # ligar
./first                                           # rodar
```

Arquivos:
- `first.asm`: programa base (exemplo da aula adaptado)
- `include/meu_io.inc`: `print_string`, `print_int`, `read_int`, `print_nl` e as macros
- `include/liga_debug.inc`: usado só no teste do `-P`
- `build.sh`: monta, liga e roda (o container não tem `make`)
- `testar.sh`: roda as 35 execuções de opções
- `resultados/`: saída real de cada teste
- `tmp/`: objetos e executáveis criados pelos testes
