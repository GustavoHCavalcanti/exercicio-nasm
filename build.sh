#!/bin/bash
# build.sh - monta, liga e roda o first.asm (rodar DENTRO do container).
#   bash build.sh          -> monta e liga a versao normal
#   bash build.sh debug    -> monta com -dDEBUG (mostra "DEBUG: soma = X")
#   bash build.sh run      -> monta, liga e roda com a entrada "5" e "3"
#   bash build.sh clean    -> apaga os arquivos gerados
# Do Mac:  docker exec -it -w /trabalho nasm bash build.sh run
set -e                                   # para no primeiro erro

case "$1" in
  clean)
    rm -f first first.o first.lst
    rm -rf resultados tmp
    echo "limpo."
    exit 0 ;;
  debug) EXTRA="-dDEBUG" ;;
  *)     EXTRA="" ;;
esac

nasm -f elf32 -I include/ $EXTRA first.asm -o first.o   # monta
ld -m elf_i386 first.o -o first                        # liga
echo "gerado: ./first"

if [ "$1" = "run" ]; then
  printf "5\n3\n" | ./first
  echo
fi
