:- encoding(utf8).
% =====================================================================
%  verificar.pl — confere, de forma independente do solver, se o
%  cronograma gerado respeita todas as regras.
%    ?- gerar(20), verificar.
% =====================================================================

verificar :-
    nb_getval(cronograma, Sol),
    materias(Ms), length(Ms, K),
    Checks = [ capacidade-   checar_capacidade(Sol),
               por_materia-  checar_max_materia(Sol),
               revisao_obrig-checar_revisoes_obrigatorias(Sol, K),
               revisao_just- checar_revisoes_justificadas(Sol, K),
               rapidas-      checar_rapidas(Sol),
               exatas_seq-   checar_sequencias(Sol),
               cobertura-    checar_cobertura(Sol, K) ],
    format("~nVerificação independente:~n"),
    forall(member(Nome-G, Checks),
           ( call(G) -> format("  [ok]    ~w~n", [Nome])
           ;            format("  [FALHA] ~w~n", [Nome]) )).

checar_capacidade(Sol) :-
    forall(member(dia(_, N, C, Ns, Rs), Sol),
           ( sum_list(Ns, A), sum_list(Rs, B), N =:= A + B + C )).

checar_max_materia(Sol) :-
    max_blocos_materia_dia(Max),
    forall(member(dia(_, _, _, Ns, Rs), Sol),
           forall(nth1(S, Ns, X), ( nth1(S, Rs, Y), X + Y =< Max ))).

checar_revisoes_obrigatorias(Sol, K) :-
    forall(( member(dia(D, _, _, Ns, _), Sol), between(1, K, S),
             nth1(S, Ns, X), X > 0,
             intervalo_revisao(R, bloco), alvo_revisao(D, R, T) ),
           ( member(dia(T, _, _, _, RsT), Sol), nth1(S, RsT, 1) )).

checar_revisoes_justificadas(Sol, K) :-
    forall(( member(dia(T, _, _, _, Rs), Sol), between(1, K, S), nth1(S, Rs, 1) ),
           ( intervalo_revisao(R, bloco), member(dia(D, _, _, Ns, _), Sol),
             alvo_revisao(D, R, T), nth1(S, Ns, X), X > 0 -> true )).

checar_rapidas(Sol) :-
    max_revisoes_rapidas_dia(Max),
    forall(member(dia(T, N, _, _, _), Sol),
           ( N =:= 0 -> true ; rapidas_do_dia(Sol, T, L), length(L, Q), Q =< Max )).

checar_sequencias(Sol) :-
    forall(( member(Dia, Sol), Dia = dia(_, N, _, _, _), N > 0 ),
           ( ordenar_dia(Dia, Fila), fila_ok(Fila) )).

checar_cobertura(Sol, K) :-
    horizonte(H), NQ is H // 14,
    forall(between(1, NQ, Q),
           ( Ini is (Q - 1) * 14 + 1, Fim is Q * 14,
             forall(between(1, K, S),
                    ( member(dia(D, _, _, Ns, _), Sol), D >= Ini, D =< Fim,
                      nth1(S, Ns, X), X > 0 -> true )) )).
