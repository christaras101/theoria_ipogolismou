#include <stdio.h>
#include "myanalyzer.tab.h"

extern int yylex();
extern char* yytext;

/* We must define the actual storage for yylval here since we aren't compiling the Bison C file! */
YYSTYPE yylval;

int main() {
    int token;
    while ((token = yylex()) != 0) {
        switch(token) {
            case IDENTIFIER: printf("token IDENTIFIER: %s\n", yylval.strval); break;
            case CONST_INT: printf("token CONST_INT: %s\n", yylval.strval); break;
            case CONST_REAL: printf("token CONST_REAL: %s\n", yylval.strval); break;
            case CONST_STRING: printf("token CONST_STRING: %s\n", yylval.strval); break;
            case CONST_BOOL: printf("token CONST_BOOL: %s\n", yytext); break;
            case KEYWORD_FUN: printf("token KEYWORD_FUN: %s\n", yytext); break;
            case KEYWORD_MAIN: printf("token KEYWORD_MAIN: %s\n", yytext); break;
            case KEYWORD_NUF: printf("token KEYWORD_NUF: %s\n", yytext); break;
            case KEYWORD_INT: printf("token KEYWORD_INT: %s\n", yytext); break;
            case KEYWORD_IF: printf("token KEYWORD_IF: %s\n", yytext); break;
            case KEYWORD_FI: printf("token KEYWORD_FI: %s\n", yytext); break;
            case ASSIGN_OP: printf("token ASSIGN_OP: %s\n", yytext); break;
            case PLUS_OP: printf("token PLUS_OP: %s\n", yytext); break;
            case SEMICOLON: printf("token SEMICOLON: %s\n", yytext); break;
            case LEFT_PARENTHESIS: printf("token LEFT_PARENTHESIS: %s\n", yytext); break;
            case RIGHT_PARENTHESIS: printf("token RIGHT_PARENTHESIS: %s\n", yytext); break;
            case COLON: printf("token COLON: %s\n", yytext); break;
            case KEYWORD_BOOL: printf("token KEYWORD_BOOL: %s\n", yytext); break;
            case KEYWORD_FOR: printf("token KEYWORD_FOR: %s\n", yytext); break;
            case KEYWORD_IN: printf("token KEYWORD_IN: %s\n", yytext); break;
            case KEYWORD_ROF: printf("token KEYWORD_ROF: %s\n", yytext); break;
            case LEFT_BRACKET: printf("token LEFT_BRACKET: %s\n", yytext); break;
            case RIGHT_BRACKET: printf("token RIGHT_BRACKET: %s\n", yytext); break;
            case EQ_OP: printf("token EQ_OP: %s\n", yytext); break;
            /* Note: We print a subset here for demonstration as required by Phase 1 */
            default: printf("token [ID %d]: %s\n", token, yytext); break;
        }
    }
    return 0;
}