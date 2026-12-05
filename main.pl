:- encoding(utf8).
% Uso:
%   swipl main.pl                          (exemplo, 30 s)
%   swipl main.pl joao_direito 60      (arquivo em dados/ e tempo)
%
% Modo interativo (para explicar decisões na apresentação):
%   swipl dados/joao_direito.pl modelo.pl relatorio.pl
%   ?- gerar(30).
%   ?- por_que(redacao).
%   ?- explicar_dia(date(2027,2,2)).

:- initialization(main, main).

main :-
    set_stream(user_output, encoding(utf8)),
    current_prolog_flag(argv, Argv),
    (   Argv = [Caso|Resto] -> true
    ;   Caso = joao_direito, Resto = []
    ),
    format(atom(Arquivo), "dados/~w.pl", [Caso]),
    (   Resto = [S|_] -> atom_number(S, Segundos) ; Segundos = 30 ),
    consult(Arquivo),
    consult(modelo),
    consult(relatorio),
    consult(verificar),
    gerar(Segundos),
    ( catch(nb_getval(cronograma, _), _, fail) -> verificar ; true ).
