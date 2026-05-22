#!/bin/bash

echo "--- 1. Running Bison ---"
bison -d -v -r all myanalyzer.y

echo "--- 2. Running Flex ---"
flex mylexer.l

echo "--- 3. Compiling with GCC ---"
gcc -o mycompiler lex.yy.c myanalyzer.tab.c -lfl

echo "--- 4. Transpiling myprog.ka to C99 ---"
./mycompiler < myprog.ka > correct1.c

echo "--- 5. Final Output (correct1.c) ---"
cat correct1.c