%{
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern int yylex();
extern int yylineno;
extern char* yytext;
void yyerror(const char* s);

typedef struct Symbol {
    char* name;
    struct Symbol* next;
} Symbol;

Symbol* symbol_table = NULL;
char* temp_ids[100];
int temp_id_count = 0;

/* Global Buffers for Record C99 Struct Generation */
char current_record_name[256] = "";
char record_func_pointers[8192] = "";
char record_ctor_inits[8192] = "";
char record_methods[32768] = "";

char* get_base_id(const char* str) {
    char* base = strdup(str);
    for(int i = 0; base[i] != '\0'; i++) {
        if(base[i] == '[' || base[i] == '.') {
            base[i] = '\0';
            break;
        }
    }
    return base;
}

void add_symbol(const char* name) {
    char* base = get_base_id(name);
    Symbol* curr = symbol_table;
    while(curr) {
        if(strcmp(curr->name, base) == 0) { free(base); return; }
        curr = curr->next;
    }
    Symbol* new_sym = malloc(sizeof(Symbol));
    new_sym->name = base; 
    new_sym->next = symbol_table;
    symbol_table = new_sym;
}

void check_symbol(const char* name) {
    char* base = get_base_id(name);
    
    /* Bypass built-ins, comprehensions, and auto-generated struct self pointers */
    if(strcmp(base, "writeInt") == 0 || strcmp(base, "writeText") == 0 || strcmp(base, "writeReal") == 0 || strcmp(base, "elm") == 0 || strncmp(base, "self->", 6) == 0) { 
        free(base); return; 
    }
    
    Symbol* curr = symbol_table;
    while(curr) {
        if(strcmp(curr->name, base) == 0) { free(base); return; }
        curr = curr->next;
    }
    fprintf(stderr, "Semantic Warning: '%s' used before declaration at line %d\n", base, yylineno);
}
%}

%union {
    char* strval;
}

%token <strval> IDENTIFIER CONST_INT CONST_REAL CONST_STRING CONST_BOOL RECORD_MEMBER
%token KEYWORD_FUN KEYWORD_MAIN KEYWORD_NUF KEYWORD_RETURN
%token KEYWORD_INT KEYWORD_REAL KEYWORD_TEXT KEYWORD_BOOL
%token KEYWORD_IF KEYWORD_ELSE KEYWORD_FI KEYWORD_WHILE KEYWORD_OD
%token KEYWORD_RECORD KEYWORD_DROCER KEYWORD_OF KEYWORD_FOR KEYWORD_IN KEYWORD_ROF
%token KEYWORD_BREAK KEYWORD_CONTINUE KEYWORD_CONST
%token KEYWORD_AND KEYWORD_OR KEYWORD_NOT

%token ASSIGN_OP PLUS_ASSIGN MINUS_ASSIGN MULT_ASSIGN DIV_ASSIGN MOD_ASSIGN LARROW ARROW
%token PLUS_OP MINUS_OP MULT_OP DIV_OP MOD_OP POWER_OP
%token EQ_OP NE_OP LT_OP GT_OP LE_OP GE_OP
%token SEMICOLON COMMA LEFT_PARENTHESIS RIGHT_PARENTHESIS LEFT_BRACKET RIGHT_BRACKET COLON DOT

%type <strval> program elements element main_func func_def param_list params
%type <strval> block_items block_item declaration statement assignment expr lvalue
%type <strval> function_call arg_list id_list type if_statement while_statement for_statement condition
%type <strval> record_def const_def array_comprehension 
%type <strval> record_start record_vars record_var_decl record_id_list record_funcs method_def

%right ASSIGN_OP PLUS_ASSIGN MINUS_ASSIGN MULT_ASSIGN DIV_ASSIGN MOD_ASSIGN LARROW
%left KEYWORD_OR
%left KEYWORD_AND
%right KEYWORD_NOT
%left EQ_OP NE_OP LT_OP GT_OP LE_OP GE_OP
%left PLUS_OP MINUS_OP
%left MULT_OP DIV_OP MOD_OP
%right POWER_OP
%right UMINUS UPLUS
%left DOT LEFT_BRACKET RIGHT_BRACKET LEFT_PARENTHESIS RIGHT_PARENTHESIS

%%

program:
    elements main_func {
        printf("#include \"kappalib.h\"\n#include <math.h>\n#include <stdlib.h>\n\n%s\n%s\n", $1, $2);
        free($1); free($2);
    }
    ;

elements:
    /* empty */ { $$ = strdup(""); }
  | elements element { char* c = malloc(strlen($1)+strlen($2)+50); sprintf(c, "%s\n%s", $1, $2); $$=c; free($1); free($2); }
  ;

element:
    record_def | const_def | declaration | func_def
    ;

/* --- RECORD MAPPING (C99 Structs with Function Pointers) --- */
record_start:
    KEYWORD_RECORD IDENTIFIER {
        strcpy(current_record_name, $2);
        record_func_pointers[0] = '\0';
        record_ctor_inits[0] = '\0';
        record_methods[0] = '\0';
        $$ = strdup($2);
    }
    ;

record_def:
    record_start COLON record_vars record_funcs KEYWORD_DROCER SEMICOLON {
        char* code = malloc(strlen($1)*5 + strlen($3) + strlen(record_func_pointers) + strlen(record_methods) + strlen(record_ctor_inits) + 1024);
        sprintf(code, "struct %s;\ntypedef struct %s {\n%s%s} %s;\n\n%s\n%s ctor_%s = { %s };\n\n",
                $1, $1, $3, record_func_pointers, $1, record_methods, $1, $1, record_ctor_inits);
        $$ = code;
        free($1); free($3); free($4);
        current_record_name[0] = '\0';
    }
    ;

record_vars:
    /* empty */ { $$ = strdup(""); }
  | record_vars record_var_decl { char* c = malloc(strlen($1)+strlen($2)+50); sprintf(c, "%s%s", $1, $2); $$=c; free($1); free($2); }
  ;

record_var_decl:
    record_id_list COLON type SEMICOLON {
        char* code = malloc(strlen($1) + strlen($3) + 50);
        sprintf(code, "    %s %s;\n", $3, $1);
        $$ = code; free($1); free($3);
    }
    ;

record_id_list:
    RECORD_MEMBER { $$ = strdup($1 + 1); free($1); }
  | RECORD_MEMBER COMMA record_id_list {
        char* code = malloc(strlen($1) + strlen($3) + 20);
        sprintf(code, "%s, %s", $1 + 1, $3);
        $$ = code; free($1); free($3);
    }
    ;

record_funcs:
    /* empty */ { $$ = strdup(""); }
  | record_funcs method_def { $$ = strdup(""); }
  ;

method_def:
    KEYWORD_FUN IDENTIFIER LEFT_PARENTHESIS param_list RIGHT_PARENTHESIS ARROW type COLON block_items KEYWORD_NUF SEMICOLON {
        char ptr_buf[1024], init_buf[512];
        char* meth_buf = malloc(strlen($7) + strlen($2) + strlen(current_record_name)*2 + strlen($4) + strlen($9) + 512);
        
        if (strlen($4) > 0) sprintf(ptr_buf, "    %s (*%s)(struct %s *self, %s);\n", $7, $2, current_record_name, $4);
        else sprintf(ptr_buf, "    %s (*%s)(struct %s *self);\n", $7, $2, current_record_name);
        strcat(record_func_pointers, ptr_buf);

        if(strlen(record_ctor_inits) > 0) strcat(record_ctor_inits, ", ");
        sprintf(init_buf, ".%s = %s", $2, $2); strcat(record_ctor_inits, init_buf);

        if (strlen($4) > 0) sprintf(meth_buf, "%s %s(struct %s *self, %s) {\n%s}\n", $7, $2, current_record_name, $4, $9);
        else sprintf(meth_buf, "%s %s(struct %s *self) {\n%s}\n", $7, $2, current_record_name, $9);
        strcat(record_methods, meth_buf);
        
        $$ = strdup(""); free($2); free($4); free($7); free($9); free(meth_buf);
    }
  | KEYWORD_FUN IDENTIFIER LEFT_PARENTHESIS param_list RIGHT_PARENTHESIS COLON block_items KEYWORD_NUF SEMICOLON {
        char ptr_buf[1024], init_buf[512];
        char* meth_buf = malloc(strlen($2) + strlen(current_record_name)*2 + strlen($4) + strlen($7) + 512);

        if (strlen($4) > 0) sprintf(ptr_buf, "    void (*%s)(struct %s *self, %s);\n", $2, current_record_name, $4);
        else sprintf(ptr_buf, "    void (*%s)(struct %s *self);\n", $2, current_record_name);
        strcat(record_func_pointers, ptr_buf);

        if(strlen(record_ctor_inits) > 0) strcat(record_ctor_inits, ", ");
        sprintf(init_buf, ".%s = %s", $2, $2); strcat(record_ctor_inits, init_buf);

        if (strlen($4) > 0) sprintf(meth_buf, "void %s(struct %s *self, %s) {\n%s}\n", $2, current_record_name, $4, $7);
        else sprintf(meth_buf, "void %s(struct %s *self) {\n%s}\n", $2, current_record_name, $7);
        strcat(record_methods, meth_buf);
        
        $$ = strdup(""); free($2); free($4); free($7); free(meth_buf);
    }
    ;

/* --- REGULAR DECLARATIONS --- */
const_def:
    KEYWORD_CONST IDENTIFIER ASSIGN_OP expr COLON type SEMICOLON {
        add_symbol($2);
        char* code = malloc(strlen($2) + strlen($4) + strlen($6) + 100);
        sprintf(code, "const %s %s = %s;\n", $6, $2, $4);
        $$ = code; free($2); free($4); free($6);
    }
    ;

func_def:
    KEYWORD_FUN IDENTIFIER LEFT_PARENTHESIS param_list RIGHT_PARENTHESIS ARROW type COLON block_items KEYWORD_NUF SEMICOLON {
        add_symbol($2); char* code = malloc(strlen($2)+strlen($4)+strlen($7)+strlen($9)+200);
        sprintf(code, "%s %s(%s) {\n%s}\n", $7, $2, $4, $9); $$ = code; free($2); free($4); free($7); free($9);
    }
  | KEYWORD_FUN IDENTIFIER LEFT_PARENTHESIS param_list RIGHT_PARENTHESIS COLON block_items KEYWORD_NUF SEMICOLON {
        add_symbol($2); char* code = malloc(strlen($2)+strlen($4)+strlen($7)+200);
        sprintf(code, "void %s(%s) {\n%s}\n", $2, $4, $7); $$ = code; free($2); free($4); free($7);
    }
    ;

main_func:
     KEYWORD_FUN KEYWORD_MAIN LEFT_PARENTHESIS RIGHT_PARENTHESIS COLON block_items KEYWORD_NUF SEMICOLON {
        char* code = malloc(strlen($6) + 200); sprintf(code, "int main() {\n%s    return 0;\n}\n", $6); $$ = code; free($6);
    }
    ;

param_list:
    /* empty */ { $$ = strdup(""); } | params { $$ = $1; }
    ;

params:
    lvalue COLON type { add_symbol($1); char* code = malloc(strlen($1)+strlen($3)+50); sprintf(code, "%s %s", $3, $1); $$ = code; free($1); free($3); }
  | IDENTIFIER LEFT_BRACKET RIGHT_BRACKET COLON type { add_symbol($1); char* code = malloc(strlen($1)+strlen($5)+50); sprintf(code, "%s* %s", $5, $1); $$ = code; free($1); free($5); }
  | lvalue COLON type COMMA params { add_symbol($1); char* code = malloc(strlen($1)+strlen($3)+strlen($5)+50); sprintf(code, "%s %s, %s", $3, $1, $5); $$ = code; free($1); free($3); free($5); }
  | IDENTIFIER LEFT_BRACKET RIGHT_BRACKET COLON type COMMA params { add_symbol($1); char* code = malloc(strlen($1)+strlen($5)+strlen($7)+50); sprintf(code, "%s* %s, %s", $5, $1, $7); $$ = code; free($1); free($5); free($7); }
  ;

block_items:
    /* empty */ { $$ = strdup(""); }
  | block_items block_item { char* code = malloc(strlen($1) + strlen($2) + 50); sprintf(code, "%s%s", $1, $2); $$ = code; free($1); free($2); }
  ;

block_item:
    declaration | statement | const_def
  | KEYWORD_RETURN expr SEMICOLON { char* code = malloc(strlen($2) + 50); sprintf(code, "    return %s;\n", $2); $$ = code; free($2); }
  | KEYWORD_RETURN SEMICOLON { $$ = strdup("    return;\n"); }
  ;

declaration:
    id_list COLON type SEMICOLON {
        for(int i=0; i < temp_id_count; i++) { add_symbol(temp_ids[i]); free(temp_ids[i]); }
        temp_id_count = 0;
        char* code = malloc(strlen($1) + strlen($3)*3 + 100); 
        if(strcmp($3, "int") == 0 || strcmp($3, "double") == 0 || strcmp($3, "char*") == 0) {
            sprintf(code, "    %s %s;\n", $3, $1);
        } else {
            sprintf(code, "    %s %s = ctor_%s;\n", $3, $1, $3);
        }
        $$ = code; free($1); free($3);
    }
    ;

id_list:
    lvalue { temp_ids[temp_id_count++] = strdup($1); $$ = $1; }
  | lvalue COMMA id_list { temp_ids[temp_id_count++] = strdup($1); char* code = malloc(strlen($1)+strlen($3)+50); sprintf(code, "%s, %s", $1, $3); $$ = code; free($1); free($3); }
    ;

type:
    KEYWORD_INT  { $$ = strdup("int"); }
  | KEYWORD_REAL { $$ = strdup("double"); }
  | KEYWORD_TEXT { $$ = strdup("char*"); }
  | KEYWORD_BOOL { $$ = strdup("int"); }
  | IDENTIFIER   { $$ = strdup($1); free($1); } 
    ;

statement:
    function_call SEMICOLON { char* c = malloc(strlen($1)+50); sprintf(c, "    %s;\n", $1); $$=c; free($1); }
  | assignment SEMICOLON    { char* c = malloc(strlen($1)+50); sprintf(c, "    %s;\n", $1); $$=c; free($1); }
  | if_statement            { $$ = $1; }
  | while_statement         { $$ = $1; }
  | for_statement           { $$ = $1; }
  | array_comprehension     { $$ = $1; }
  | KEYWORD_BREAK SEMICOLON { $$ = strdup("    break;\n"); }
  | KEYWORD_CONTINUE SEMICOLON { $$ = strdup("    continue;\n"); }
  | SEMICOLON               { $$ = strdup("    ;\n"); }
  ;

lvalue:
    IDENTIFIER { $$ = strdup($1); free($1); }
  | RECORD_MEMBER { 
        char* code = malloc(strlen($1) + 50);
        sprintf(code, "self->%s", $1 + 1);
        $$ = code; free($1); 
    }
  | lvalue LEFT_BRACKET expr RIGHT_BRACKET { char* code = malloc(strlen($1)+strlen($3)+50); sprintf(code, "%s[%s]", $1, $3); $$ = code; free($1); free($3); }
  | lvalue DOT IDENTIFIER { char* code = malloc(strlen($1)+strlen($3)+50); sprintf(code, "%s.%s", $1, $3); $$ = code; free($1); free($3); }
  ;

assignment:
    lvalue ASSIGN_OP expr { check_symbol($1); char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s = %s", $1, $3); $$ = c; free($1); free($3); }
  | lvalue PLUS_ASSIGN expr { check_symbol($1); char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s += %s", $1, $3); $$ = c; free($1); free($3); }
  | lvalue MINUS_ASSIGN expr { check_symbol($1); char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s -= %s", $1, $3); $$ = c; free($1); free($3); }
  | lvalue MULT_ASSIGN expr { check_symbol($1); char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s *= %s", $1, $3); $$ = c; free($1); free($3); }
  | lvalue DIV_ASSIGN expr { check_symbol($1); char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s /= %s", $1, $3); $$ = c; free($1); free($3); }
  | lvalue MOD_ASSIGN expr { check_symbol($1); char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s %%= %s", $1, $3); $$ = c; free($1); free($3); }
  ;

array_comprehension:
    IDENTIFIER LARROW LEFT_BRACKET expr KEYWORD_FOR IDENTIFIER COLON expr RIGHT_BRACKET COLON type SEMICOLON {
        add_symbol($1);
        char* code = malloc(strlen($1)*5 + strlen($4)*5 + strlen($6)*5 + strlen($8)*5 + strlen($11)*5 + 512);
        sprintf(code, "    %s* %s = (%s*)malloc(%s * sizeof(%s));\n    for(int %s = 0; %s < %s; %s++) {\n        %s[%s] = %s;\n    }\n", $11, $1, $11, $8, $11, $6, $6, $8, $6, $1, $6, $4);
        $$ = code; free($1); free($4); free($6); free($8); free($11);
    }
  | IDENTIFIER LARROW LEFT_BRACKET expr KEYWORD_FOR IDENTIFIER COLON type KEYWORD_IN IDENTIFIER KEYWORD_OF expr RIGHT_BRACKET COLON type SEMICOLON {
        add_symbol($1);
        char* code = malloc(strlen($1)*5 + strlen($4)*5 + strlen($6)*5 + strlen($8)*5 + strlen($10)*5 + strlen($12)*5 + strlen($15)*5 + 512);
        sprintf(code, "    %s* %s = (%s*)malloc(%s * sizeof(%s));\n    for(int %s_i = 0; %s_i < %s; %s_i++) {\n        %s %s = %s[%s_i];\n        %s[%s_i] = %s;\n    }\n", $15, $1, $15, $12, $15, $10, $10, $12, $10, $8, $6, $10, $10, $1, $10, $4);
        $$ = code; free($1); free($4); free($6); free($8); free($10); free($12); free($15);
    }
    ;

expr:
    CONST_INT   { $$ = strdup($1); free($1); }
  | CONST_REAL  { $$ = strdup($1); free($1); }
  | CONST_BOOL  { $$ = strdup($1); free($1); }
  | lvalue      { check_symbol($1); $$ = $1; }
  | function_call { $$ = $1; }
  | expr PLUS_OP expr  { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s + %s", $1, $3); $$=c; free($1); free($3); }
  | expr MINUS_OP expr { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s - %s", $1, $3); $$=c; free($1); free($3); }
  | expr MULT_OP expr  { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s * %s", $1, $3); $$=c; free($1); free($3); }
  | expr DIV_OP expr   { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s / %s", $1, $3); $$=c; free($1); free($3); }
  | expr MOD_OP expr   { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s %% %s", $1, $3); $$=c; free($1); free($3); }
  | expr POWER_OP expr { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "pow(%s, %s)", $1, $3); $$=c; free($1); free($3); }
  | PLUS_OP expr %prec UPLUS  { char* c = malloc(strlen($2)+50); sprintf(c, "+%s", $2); $$=c; free($2); }
  | MINUS_OP expr %prec UMINUS { char* c = malloc(strlen($2)+50); sprintf(c, "-%s", $2); $$=c; free($2); }
  | LEFT_PARENTHESIS expr RIGHT_PARENTHESIS { char* c = malloc(strlen($2)+50); sprintf(c, "(%s)", $2); $$=c; free($2); }
  ;

function_call:
    IDENTIFIER LEFT_PARENTHESIS arg_list RIGHT_PARENTHESIS { 
        char* code = malloc(strlen($1)+strlen($3)+50); sprintf(code, "%s(%s)", $1, $3); $$ = code; free($1); free($3); 
    }
  | lvalue DOT IDENTIFIER LEFT_PARENTHESIS arg_list RIGHT_PARENTHESIS { 
        char* code = malloc(strlen($1)*3 + strlen($3) + strlen($5) + 50);
        if(strlen($5) > 0) sprintf(code, "%s.%s(&%s, %s)", $1, $3, $1, $5);
        else sprintf(code, "%s.%s(&%s)", $1, $3, $1);
        $$ = code; free($1); free($3); free($5);
    }
    ;

arg_list:
    /* empty */ { $$ = strdup(""); }
    | expr { $$ = $1; }
    | CONST_STRING { $$ = strdup($1); free($1); }
    | expr COMMA arg_list { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s, %s", $1, $3); $$=c; free($1); free($3); }
    | CONST_STRING COMMA arg_list { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s, %s", $1, $3); $$=c; free($1); free($3); }
    ;

if_statement:
    KEYWORD_IF LEFT_PARENTHESIS condition RIGHT_PARENTHESIS COLON block_items KEYWORD_FI SEMICOLON { char* c = malloc(strlen($3)+strlen($6)+100); sprintf(c, "    if (%s) {\n%s    }\n", $3, $6); $$=c; free($3); free($6); }
  | KEYWORD_IF LEFT_PARENTHESIS condition RIGHT_PARENTHESIS COLON block_items KEYWORD_ELSE COLON block_items KEYWORD_FI SEMICOLON { char* c = malloc(strlen($3)+strlen($6)+strlen($9)+100); sprintf(c, "    if (%s) {\n%s    } else {\n%s    }\n", $3, $6, $9); $$=c; free($3); free($6); free($9); }
  ;

while_statement:
    KEYWORD_WHILE LEFT_PARENTHESIS condition RIGHT_PARENTHESIS COLON block_items KEYWORD_OD SEMICOLON { char* c = malloc(strlen($3)+strlen($6)+100); sprintf(c, "    while (%s) {\n%s    }\n", $3, $6); $$=c; free($3); free($6); }
  ;

for_statement:
    KEYWORD_FOR IDENTIFIER KEYWORD_IN LEFT_BRACKET expr COLON expr RIGHT_BRACKET COLON block_items KEYWORD_ROF SEMICOLON { check_symbol($2); char* code = malloc(strlen($2)*5+strlen($5)+strlen($7)+strlen($10)+200); sprintf(code, "    for(%s = %s; %s <= %s; %s++) {\n%s    }\n", $2, $5, $2, $7, $2, $10); $$ = code; free($2); free($5); free($7); free($10); }
  | KEYWORD_FOR IDENTIFIER KEYWORD_IN LEFT_BRACKET expr COLON expr COLON expr RIGHT_BRACKET COLON block_items KEYWORD_ROF SEMICOLON { check_symbol($2); char* code = malloc(strlen($2)*5+strlen($5)+strlen($7)+strlen($9)+strlen($12)+200); sprintf(code, "    for(%s = %s; %s <= %s; %s += %s) {\n%s    }\n", $2, $5, $2, $7, $2, $9, $12); $$ = code; free($2); free($5); free($7); free($9); free($12); }
  ;

condition:
    expr EQ_OP expr { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s == %s", $1, $3); $$=c; free($1); free($3); }
  | expr NE_OP expr { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s != %s", $1, $3); $$=c; free($1); free($3); }
  | expr LT_OP expr { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s < %s", $1, $3); $$=c; free($1); free($3); }
  | expr GT_OP expr { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s > %s", $1, $3); $$=c; free($1); free($3); }
  | expr LE_OP expr { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s <= %s", $1, $3); $$=c; free($1); free($3); }
  | expr GE_OP expr { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s >= %s", $1, $3); $$=c; free($1); free($3); }
  | condition KEYWORD_AND condition { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s && %s", $1, $3); $$=c; free($1); free($3); }
  | condition KEYWORD_OR condition  { char* c = malloc(strlen($1)+strlen($3)+50); sprintf(c, "%s || %s", $1, $3); $$=c; free($1); free($3); }
  | KEYWORD_NOT condition { char* c = malloc(strlen($2)+50); sprintf(c, "!(%s)", $2); $$=c; free($2); }
  | LEFT_PARENTHESIS condition RIGHT_PARENTHESIS { char* c = malloc(strlen($2)+50); sprintf(c, "(%s)", $2); $$=c; free($2); }
  ;

%%

void yyerror(const char* s) { fprintf(stderr, "Syntax error in line %d: %s\n", yylineno, s); }
int main(void) { yyparse(); return 0; }