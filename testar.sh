#!/bin/bash
# testar.sh - roda varias opcoes de linha de comando do NASM sobre o first.asm
# e salva a saida de cada uma em resultados/NN-nome-da-opcao.txt
#
# Rodar DENTRO do container:  bash testar.sh
# Do Mac:  docker exec -w /trabalho nasm bash testar.sh

cd "$(dirname "$0")"
rm -rf resultados tmp
mkdir -p resultados tmp            # tmp/ guarda os .o e executaveis de teste

ENTRADA='5\n3\n'                   # entrada automatica: 5 e depois 3

# cmd "comando": mostra o comando, executa, mostra a saida e o codigo de saida
cmd() {
  echo "\$ $1"
  eval "$1" 2>&1
  echo "[codigo de saida: $?]"
  echo
}

# liga e roda um .o (para provar que o programa continua funcionando)
liga_e_roda() {
  cmd "ld $1 -o ${1%.o}"
  cmd "printf '$ENTRADA' | ./${1%.o}"
}

# novo NN nome: comeca um novo arquivo de resultado
novo() {
  ARQ="resultados/$1-$2.txt"
  echo ">> $ARQ"
}

# ------------------------------------------------------------------
novo 01 h
{ cmd "nasm -h | head -n 25"; } > $ARQ

novo 02 v
{ cmd "nasm -v"; } > $ARQ

novo 03 f-elf64
{ cmd "nasm -f elf64 -I include/ first.asm -o tmp/elf64.o"
  cmd "readelf -h tmp/elf64.o | grep -E 'Class|Type|Machine'"
  liga_e_roda tmp/elf64.o; } > $ARQ

novo 04 o
{ cmd "nasm -f elf64 -I include/ first.asm -o tmp/meu_nome_qualquer.o"
  cmd "ls tmp/*.o"
  cmd "nasm -f elf64 -I include/ first.asm; ls first.o && rm first.o"; } > $ARQ

novo 05 f-bin
{ cmd "nasm -f bin -I include/ first.asm -o tmp/first.bin"
  cmd "nasm -f bin --before 'BITS 64' -I include/ first.asm -o tmp/first.bin"
  cmd "ls -l tmp/first.bin"
  cmd "od -A x -t x1z tmp/elf64.o | head -n 1"
  cmd "od -A x -t x1z tmp/first.bin | head -n 2"
  cmd "chmod +x tmp/first.bin; ./tmp/first.bin"; } > $ARQ

novo 06 f-elf32
{ cmd "nasm -f elf32 -I include/ first.asm -o tmp/elf32.o"
  printf 'mov rax, 1\npush rbx\n' > tmp/so_64bits.asm
  cmd "cat tmp/so_64bits.asm"
  cmd "nasm -f elf32 tmp/so_64bits.asm -o tmp/so_64bits.o"
  cmd "nasm -f elf64 tmp/so_64bits.asm -o tmp/so_64bits.o && echo 'em elf64 monta sem erro'"; } > $ARQ

novo 07 f-dbg
{ cmd "nasm -f dbg -I include/ first.asm -o tmp/first.dbg"
  cmd "nasm -f dbg --before 'BITS 64' -I include/ first.asm -o tmp/first.dbg"
  cmd "head -n 15 tmp/first.dbg"
  cmd "grep -c '' tmp/first.dbg"; } > $ARQ

novo 08 l
{ cmd "nasm -f elf64 -I include/ first.asm -o tmp/l.o -l tmp/first.lst"
  cmd "grep -n -A 12 '^ *[0-9]* *_start:' tmp/first.lst"; } > $ARQ

novo 09 L
{ cmd "nasm -f elf64 -I include/ first.asm -o tmp/L.o -l tmp/sem_L.lst"
  cmd "nasm -f elf64 -I include/ first.asm -o tmp/L.o -l tmp/com_Lm.lst -Lm"
  cmd "grep -c '' tmp/sem_L.lst tmp/com_Lm.lst"
  cmd "grep -n -A 4 'sair rax' tmp/com_Lm.lst"; } > $ARQ

novo 10 E
{ cmd "nasm -E -I include/ first.asm -o tmp/first.i"
  cmd "grep -n -A 6 '^_start:' tmp/first.i"
  cmd "grep -c 'DEBUG' tmp/first.i"
  cmd "nasm -E -dDEBUG -I include/ first.asm | grep -n 'dbgmsg'"; } > $ARQ

novo 11 a
{ cmd "nasm -a -f elf64 -I include/ first.asm -o tmp/a.o"; } > $ARQ

novo 12 M
{ cmd "nasm -M -I include/ first.asm"
  cmd "ls first.o 2>/dev/null || echo 'nenhum first.o foi gerado'"; } > $ARQ

novo 13 MF
{ cmd "nasm -M -MF tmp/first.dep -I include/ first.asm"
  cmd "cat tmp/first.dep"; } > $ARQ

novo 14 MD
{ cmd "nasm -f elf64 -I include/ first.asm -o tmp/md.o -MD tmp/md.dep"
  cmd "cat tmp/md.dep"
  cmd "ls -l tmp/md.o"
  liga_e_roda tmp/md.o; } > $ARQ

novo 15 MT
{ cmd "nasm -M -MT programa_final -I include/ first.asm"; } > $ARQ

novo 16 MP
{ cmd "nasm -M -MP -I include/ first.asm"; } > $ARQ

novo 17 D-d
{ cmd "nasm -f elf64 -I include/ -dDEBUG first.asm -o tmp/debug.o"
  liga_e_roda tmp/debug.o
  cmd "nasm -f elf64 -I include/ -DDEBUG first.asm -o tmp/debug2.o && cmp tmp/debug.o tmp/debug2.o && echo 'iguais: -d e -D fazem o mesmo'"; } > $ARQ

novo 18 U-u
{ cmd "nasm -f elf64 -I include/ -dDEBUG -uDEBUG first.asm -o tmp/semdebug.o"
  liga_e_roda tmp/semdebug.o; } > $ARQ

novo 19 I-i
{ cmd "nasm -f elf64 first.asm -o tmp/semI.o"
  cmd "nasm -f elf64 -I include/ first.asm -o tmp/comI.o"
  cmd "nasm -f elf64 -i include/ first.asm -o tmp/comi.o && echo 'ok com -i (minusculo) tambem'"
  liga_e_roda tmp/comI.o; } > $ARQ

novo 20 P
{ cat include/liga_debug.inc | sed 's/^/    /'
  echo
  cmd "nasm -f elf64 -I include/ -P include/liga_debug.inc first.asm -o tmp/P.o"
  liga_e_roda tmp/P.o; } > $ARQ

novo 21 before
{ cmd "nasm -f elf64 -I include/ --before '%define DEBUG' first.asm -o tmp/before.o"
  liga_e_roda tmp/before.o; } > $ARQ

novo 22 g
{ cmd "nasm -f elf64 -I include/ first.asm -o tmp/semg.o"
  cmd "nasm -f elf64 -I include/ -g first.asm -o tmp/comg.o"
  cmd "ls -l tmp/semg.o tmp/comg.o | awk '{print \$5, \$9}'"
  cmd "readelf -S -W tmp/comg.o | grep -o '\.debug_[a-z]*'"
  cmd "ld tmp/comg.o -o tmp/comg && objdump -d -l tmp/comg | grep -m 3 'first.asm:'"
  liga_e_roda tmp/comg.o; } > $ARQ

novo 23 F
{ cmd "nasm -f elf64 -I include/ -g -F stabs first.asm -o tmp/stabs.o"
  cmd "readelf -S -W tmp/stabs.o | grep -o '\.stab[a-z]*'"
  cmd "nasm -f elf64 -I include/ -g -F dwarf first.asm -o tmp/dwarf.o"
  cmd "readelf -S -W tmp/dwarf.o | grep -o '\.debug_[a-z]*'"
  cmd "nasm -f elf64 -I include/ -g -F cv8 first.asm -o tmp/cv8.o"
  liga_e_roda tmp/stabs.o; } > $ARQ

novo 24 y
{ cmd "nasm -f elf64 -y"; } > $ARQ

novo 25 O
{ cmd "nasm -f elf64 -I include/ -O0 first.asm -o tmp/O0.o"
  cmd "nasm -f elf64 -I include/ -Ox first.asm -o tmp/Ox.o"
  cmd "size tmp/O0.o tmp/Ox.o"
  cmd "objdump -d -M intel --insn-width=10 tmp/O0.o | grep -E 'imul|ax,0x3c' | head -n 2"
  cmd "objdump -d -M intel --insn-width=10 tmp/Ox.o | grep -E 'imul|ax,0x3c' | head -n 2"
  cmd "nasm -f elf64 -I include/ -Ov first.asm -o tmp/Ov.o"
  liga_e_roda tmp/O0.o; } > $ARQ

novo 26 w
{ cmd "nasm -f elf64 -I include/ -dAVISO first.asm -o tmp/w.o"
  cmd "nasm -f elf64 -I include/ -dAVISO -w-user first.asm -o tmp/w.o"
  cmd "nasm -f elf64 -I include/ -dAVISO -w+user first.asm -o tmp/w.o"
  cmd "nasm -f elf64 -I include/ -w+all first.asm -o tmp/w.o"; } > $ARQ

novo 27 Werror
{ rm -f tmp/werror.o
  cmd "nasm -f elf64 -I include/ -dAVISO -Werror first.asm -o tmp/werror.o"
  cmd "ls tmp/werror.o"
  cmd "nasm -f elf64 -I include/ -dAVISO -w+error=user first.asm -o tmp/werror.o"
  cmd "nasm -f elf64 -I include/ -Werror first.asm -o tmp/werror.o && echo 'sem avisos: montou normalmente'"; } > $ARQ

novo 28 keep-all
{ rm -f tmp/keep.o
  cmd "nasm -f elf64 -I include/ -dAVISO -Werror first.asm -o tmp/keep.o; ls tmp/keep.o"
  cmd "nasm -f elf64 -I include/ -dAVISO -Werror --keep-all first.asm -o tmp/keep.o; ls -l tmp/keep.o"; } > $ARQ

novo 29 X
{ cmd "nasm -f elf64 -I include/ -dAVISO -Xgnu first.asm -o tmp/X.o"
  cmd "nasm -f elf64 -I include/ -dAVISO -Xvc first.asm -o tmp/X.o"; } > $ARQ

novo 30 s
{ cmd "nasm -f elf64 -I include/ -dAVISO first.asm -o tmp/s.o 2>/dev/null; echo '(nada apareceu: a mensagem foi para stderr, que foi descartado)'"
  cmd "nasm -f elf64 -I include/ -dAVISO -s first.asm -o tmp/s.o 2>/dev/null"; } > $ARQ

novo 31 Z
{ cmd "nasm -f elf64 -I include/ -dAVISO -Z tmp/erros.txt first.asm -o tmp/Z.o"
  cmd "cat tmp/erros.txt"; } > $ARQ

novo 32 arroba-response-file
{ printf -- '-f elf64\n-I include/\n-dDEBUG\n-o tmp/rsp.o\n' > tmp/opcoes.rsp
  cmd "cat tmp/opcoes.rsp"
  cmd "nasm -@ tmp/opcoes.rsp first.asm"
  liga_e_roda tmp/rsp.o; } > $ARQ

novo 33 prefix
{ cmd "nasm -f elf64 -I include/ first.asm -o tmp/normal.o && nm tmp/normal.o | grep ' T '"
  cmd "nasm -f elf64 -I include/ --prefix meu first.asm -o tmp/prefix.o && nm tmp/prefix.o | grep ' T '"
  cmd "ld tmp/prefix.o -o tmp/prefix"
  cmd "ld -e meu_start tmp/prefix.o -o tmp/prefix && printf '$ENTRADA' | ./tmp/prefix"; } > $ARQ

novo 34 postfix
{ cmd "nasm -f elf64 -I include/ --postfix _v2 first.asm -o tmp/postfix.o && nm tmp/postfix.o | grep ' T '"
  cmd "nasm -f elf64 -I include/ --suffix _v2 first.asm -o tmp/suffix.o"
  cmd "ld -e _start_v2 tmp/postfix.o -o tmp/postfix && printf '$ENTRADA' | ./tmp/postfix"; } > $ARQ

novo 35 lprefix
{ cmd "nm tmp/normal.o | grep ' t ' | head -n 6"
  cmd "nasm -f elf64 -I include/ --lprefix L_ first.asm -o tmp/lprefix.o && nm tmp/lprefix.o | grep ' t ' | head -n 6"
  liga_e_roda tmp/lprefix.o; } > $ARQ

echo
echo "Pronto: $(ls resultados | wc -l) arquivos em resultados/"
