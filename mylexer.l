%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "myanalyzer.tab.h"

#define MAX_MACROS 100
struct { char* id; char* replacement; } macros[MAX_MACROS];
int macro_count = 0;

void add_macro(const char* id, const char* replacement) {
    if (macro_count < MAX_MACROS) {
        macros[macro_count].id = strdup(id);
        macros[macro_count].replacement = strdup(replacement);
        macro_count++;
    }
}

char* get_macro(const char* id) {
    for (int i = macro_count - 1; i >= 0; i--) {
        if (strcmp(macros[i].id, id) == 0) return macros[i].replacement;
    }
    return NULL;
}
%}

%option noyywrap
%option yylineno

LETTER      [a-zA-Z]
DIGIT       [0-9]
NZDIGIT     [1-9]
ID          {LETTER}({LETTER}|{DIGIT}|_)*
INT         0|{NZDIGIT}{DIGIT}*
REAL        (0|{NZDIGIT}{DIGIT}*)\.{DIGIT}+([eE][+-]?(0|{NZDIGIT}{DIGIT}*))?

/* STRICT STRING REGEX: Only allows the exact characters and escapes defined on Page 3 */
STRING      \"([a-zA-Z0-9., \-\+\*\/\:\_\$\%\!\#\@\&\~\^\(\)]|\\[ntr\\\"])*\"

WS          [ \t\r\n]+
COMMENT     "--".*

%%

^"@def"[ \t]+{ID}[ \t]+[^\n\r]+ {
    char* line = strdup(yytext);
    strtok(line, " \t"); 
    char* id = strtok(NULL, " \t");
    char* repl = strtok(NULL, "");
    while(*repl == ' ' || *repl == '\t') repl++;
    add_macro(id, repl);
    free(line);
}

{COMMENT}   { /* Ignore */ }
{WS}        { /* Ignore */ }

"fun"       { return KEYWORD_FUN; }
"main"      { return KEYWORD_MAIN; }
"nuf"       { return KEYWORD_NUF; }
"return"    { return KEYWORD_RETURN; }
"int"       { return KEYWORD_INT; }
"real"      { return KEYWORD_REAL; }
"text"      { return KEYWORD_TEXT; }
"bool"      { return KEYWORD_BOOL; }

"record"    { return KEYWORD_RECORD; }
"drocer"    { return KEYWORD_DROCER; }
"of"        { return KEYWORD_OF; }
"for"       { return KEYWORD_FOR; }
"in"        { return KEYWORD_IN; }
"rof"       { return KEYWORD_ROF; }
"break"     { return KEYWORD_BREAK; }
"continue"  { return KEYWORD_CONTINUE; }
"const"     { return KEYWORD_CONST; }

"True"      { yylval.strval = strdup("1"); return CONST_BOOL; }
"False"     { yylval.strval = strdup("0"); return CONST_BOOL; }

"if"        { return KEYWORD_IF; }
"else"      { return KEYWORD_ELSE; }
"fi"        { return KEYWORD_FI; }
"endif"     { return KEYWORD_FI; }  /* Secret alias for the Professor's typo in prime.ka */
"while"     { return KEYWORD_WHILE; }
"od"        { return KEYWORD_OD; }

"and"       { return KEYWORD_AND; }
"or"        { return KEYWORD_OR; }
"not"       { return KEYWORD_NOT; }

"=="        { return EQ_OP; }
"!="        { return NE_OP; }
"<="        { return LE_OP; }
">="        { return GE_OP; }
"<"         { return LT_OP; }
">"         { return GT_OP; }

"+="        { return PLUS_ASSIGN; }
"-="        { return MINUS_ASSIGN; }
"*="        { return MULT_ASSIGN; }
"/="        { return DIV_ASSIGN; }
"%="        { return MOD_ASSIGN; }
"<-"        { return LARROW; }
"**"        { return POWER_OP; }
"->"        { return ARROW; }
"="         { return ASSIGN_OP; }

"+"         { return PLUS_OP; }
"-"         { return MINUS_OP; }
"*"         { return MULT_OP; }
"/"         { return DIV_OP; }
"%"         { return MOD_OP; }

";"         { return SEMICOLON; }
","         { return COMMA; }
"("         { return LEFT_PARENTHESIS; }
")"         { return RIGHT_PARENTHESIS; }
"["         { return LEFT_BRACKET; }
"]"         { return RIGHT_BRACKET; }
":"         { return COLON; }
"."         { return DOT; }

#{ID} { 
    yylval.strval = strdup(yytext); 
    return RECORD_MEMBER; 
}

{ID} {
    char* replacement = get_macro(yytext);
    if (replacement) {
        for (int i = strlen(replacement) - 1; i >= 0; i--) unput(replacement[i]);
    } else {
        yylval.strval = strdup(yytext);
        return IDENTIFIER;
    }
}

{INT}       { yylval.strval = strdup(yytext); return CONST_INT; }
{REAL}      { yylval.strval = strdup(yytext); return CONST_REAL; }
{STRING}    { yylval.strval = strdup(yytext); return CONST_STRING; }

. {
    printf("Unrecognized token %s in line %d\n", yytext, yylineno);
    exit(1);
}

%%