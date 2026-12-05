:- encoding(utf8).
% =====================================================================
%  relatorio.pl — gera, imprime, explica e exporta o cronograma
%    ?- gerar(30).            % otimiza por até 30 s e imprime
%    ?- por_que(redacao).     % explica a decisão para uma matéria
%    ?- explicar_dia(date(2026,12,14)).
% =====================================================================

:- use_module(library(lists)).
:- use_module(library(apply)).

:- dynamic aluno/2.

gerar(Segundos) :-
    ( aluno(Nome, Curso) -> true ; Nome = 'Aluno', Curso = 'curso não informado' ),
    format("~nGerando cronograma para ~w (~w)...~n", [Nome, Curso]),
    otimizar(Segundos, Sol, Custo, Status),
    (   Status == inviavel
    ->  format("~nProvado: nenhum cronograma satisfaz todas as restrições.~n"),
        format("Tente: mais blocos por dia, menos simulados ou menos matérias.~n")
    ;   Status == sem_solucao_no_tempo
    ->  format("~nNenhum cronograma encontrado em ~w s. Tente mais tempo.~n", [Segundos])
    ;   nb_setval(cronograma, Sol),
        imprimir_cabecalho(Custo, Status),
        imprimir_prioridades(Sol),
        imprimir_calendario(Sol),
        imprimir_pendencias(Sol),
        exportar_csv(Sol, 'saida/cronograma.csv'),
        format("~nCSV salvo em saida/cronograma.csv~n")
    ).

% ------------------------------ cabeçalho ----------------------------
imprimir_cabecalho(Custo, Status) :-
    horizonte(H), data_do_dia(1, D1), data_do_dia(H, DH),
    fmt_data_ano(D1, S1), fmt_data_ano(DH, SH),
    status_texto(Status, ST),
    format("~n==================================================================~n"),
    format(" CRONOGRAMA ~w a ~w  |  custo ~w  |  ~w~n", [S1, SH, Custo, ST]),
    format("==================================================================~n").

status_texto(otimo, 'ótimo (provado)').
status_texto(limite_de_tempo, 'melhor encontrado no tempo limite').

% ----------------------------- prioridades ---------------------------
imprimir_prioridades(Sol) :-
    materias(Ms), maplist(prioridade, Ms, Ps), sum_list(Ps, SP),
    total_novos(Sol, TN),
    format("~nPrioridade = peso no curso x (6 - nível do aluno)~n~n"),
    format("~w~t~14|~w~t~20|~w~t~26|~w~t~33|~w~t~41|~w~t~50|~w~n",
           ['Matéria', 'Peso', 'Nível', 'Prior.', 'Ideal', 'Obtido', 'Revisões']),
    format("~`-t~60|~n"),
    forall(nth1(S, Ms, M),
           ( materia(M, Nome, _, Peso, Nivel), nth1(S, Ps, P),
             Ideal is P * TN / SP,
             novos_materia(Sol, S, Obt), revisoes_materia(Sol, S, NR),
             format("~w~t~14|~w~t~20|~w~t~26|~w~t~33|~1f~t~41|~w~t~50|~w~n",
                    [Nome, Peso, Nivel, P, Ideal, Obt, NR]) )),
    format("~nTotal de blocos de conteúdo novo: ~w~n", [TN]).

total_novos(Sol, TN) :-
    aggregate_all(sum(X), ( member(dia(_, _, _, Ns, _), Sol), member(X, Ns) ), TN).
novos_materia(Sol, S, T) :-
    aggregate_all(sum(X), ( member(dia(_, _, _, Ns, _), Sol), nth1(S, Ns, X) ), T).
revisoes_materia(Sol, S, T) :-
    aggregate_all(sum(X), ( member(dia(_, _, _, _, Rs), Sol), nth1(S, Rs, X) ), T).

% ----------------------------- calendário ----------------------------
imprimir_calendario(Sol) :-
    forall(member(Dia, Sol), imprimir_dia(Sol, Dia)).

imprimir_dia(Sol, dia(I, N, Corr, Novos, Revs)) :-
    (   (I - 1) mod 7 =:= 0
    ->  Sem is (I - 1) // 7 + 1, format("~n---------------------------- SEMANA ~w ----------------------------~n", [Sem])
    ;   true
    ),
    data_do_dia(I, Data), fmt_dia(Data, SD),
    (   N =:= 0
    ->  tipo_dia(Data, Tipo), rotulo_tipo(Tipo, R),
        format("~n~w  ~w~n", [SD, R])
    ;   format("~n~w  (~w blocos)~n", [SD, N]),
        rapidas_do_dia(Sol, I, Rap),
        (   Rap == [] -> true
        ;   nomes(Rap, NomesRap), atomic_list_concat(NomesRap, ', ', TR),
            format("   revisão rápida 15 min: ~w~n", [TR])
        ),
        ordenar_dia(dia(I, N, Corr, Novos, Revs), Fila),
        forall(nth1(P, Fila, B),
               ( descrever_bloco(I, B, Txt), format("   ~w. ~w~n", [P, Txt]) ))
    ).

rotulo_tipo(simulado,     'SIMULADO (dia inteiro)').
rotulo_tipo(indisponivel, 'sem estudo (indisponível)').
rotulo_tipo(descanso,     'descanso').

descrever_bloco(_, correcao, 'Correção do simulado + caderno de erros').
descrever_bloco(_, novo-M, Txt) :-
    materia(M, Nome, _, _, _),
    format(atom(Txt), "~w — conteúdo novo", [Nome]).
descrever_bloco(T, revisao-M, Txt) :-
    materia(M, Nome, _, _, _),
    origens_da_revisao(T, M, Os),
    atomic_list_concat(Os, ', ', SO),
    format(atom(Txt), "~w — revisão (~w)", [Nome, SO]).

% De quais dias vem a revisão em bloco da matéria M no dia T?
origens_da_revisao(T, M, Textos) :-
    nb_getval(cronograma, Sol),
    materias(Ms), nth1(S, Ms, M),
    findall(Txt,
            ( origens(T, bloco, Ds), member(D, Ds),
              member(dia(D, _, _, Ns, _), Sol), nth1(S, Ns, Q), Q > 0,
              intervalo_revisao(R, bloco), alvo_revisao(D, R, T),
              data_do_dia(D, DD), fmt_data(DD, SD),
              format(atom(Txt), "+~w de ~w", [R, SD]) ),
            Textos).

rapidas_do_dia(Sol, T, Ms) :-
    origens(T, rapida, Ds),
    materias(Todas),
    findall(M, ( nth1(S, Todas, M),
                 once(( member(D, Ds), member(dia(D, _, _, Ns, _), Sol),
                        nth1(S, Ns, Q), Q > 0 )) ),
            Ms).

nomes(Ms, Ns) :- maplist(nome_materia, Ms, Ns).
nome_materia(M, N) :- materia(M, N, _, _, _).

% ----------------------------- pendências ----------------------------
imprimir_pendencias(Sol) :-
    materias(Ms),
    findall(Data-Nome,
            ( member(dia(D, _, _, Ns, _), Sol),
              nth1(S, Ns, Q), Q > 0, nth1(S, Ms, M),
              revisao_pendente(D, _, Data),
              materia(M, Nome, _, _, _) ),
            Pares0),
    sort(Pares0, Pares),
    (   Pares == []
    ->  true
    ;   format("~n------------------ REVISÕES PARA O PRÓXIMO CICLO ------------------~n"),
        findall(Data, member(Data-_, Pares), Ds0), sort(Ds0, Ds),
        forall(member(Data, Ds),
               ( findall(N, member(Data-N, Pares), Nomes),
                 atomic_list_concat(Nomes, ', ', TN),
                 fmt_dia(Data, SD),
                 format("   ~w: ~w~n", [SD, TN]) ))
    ).

% ------------------------------ explicações --------------------------
por_que(M) :-
    nb_getval(cronograma, Sol),
    materia(M, Nome, Area, Peso, Nivel),
    materias(Ms), nth1(S, Ms, M),
    maplist(prioridade, Ms, Ps), sum_list(Ps, SP), nth1(S, Ps, P),
    total_novos(Sol, TN), Ideal is P * TN / SP,
    novos_materia(Sol, S, Obt), revisoes_materia(Sol, S, NR),
    Pct is 100 * P / SP,
    format("~n~w (~w)~n", [Nome, Area]),
    Falta is 6 - Nivel,
    format("  peso ~w no curso, nível ~w/5  =>  prioridade ~w x ~w = ~w~n",
           [Peso, Nivel, Peso, Falta, P]),
    format("  isso é ~1f% da prioridade total (~w)~n", [Pct, SP]),
    format("  de ~w blocos novos, o ideal seria ~1f; recebeu ~w~n", [TN, Ideal, Obt]),
    format("  cada dia com conteúdo novo gerou revisões em +1 (rápida), +7 e +30~n"),
    format("  => ~w blocos de revisão dentro do período~n", [NR]),
    (   materia(M, _, A, _, _), max_seguidos(A, Max)
    ->  format("  regra extra: no máximo ~w blocos de ~w seguidos~n", [Max, A])
    ;   true
    ).

explicar_dia(Data) :-
    nb_getval(cronograma, Sol),
    horizonte(H), between(1, H, I), data_do_dia(I, Data), !,
    member(dia(I, N, Corr, Ns, Rs), Sol),
    fmt_dia(Data, SD),
    format("~n~w: ~w blocos disponíveis~n", [SD, N]),
    (   Corr =:= 1 -> format("  1 bloco reservado: correção do simulado anterior~n") ; true ),
    sum_list(Rs, NR),
    format("  ~w bloco(s) de revisão obrigatória (+7/+30 de dias anteriores)~n", [NR]),
    sum_list(Ns, NN),
    format("  ~w bloco(s) livres -> conteúdo novo~n", [NN]),
    ordenar_dia(dia(I, N, Corr, Ns, Rs), Fila),
    forall(nth1(P, Fila, B), ( descrever_bloco(I, B, Txt), format("   ~w. ~w~n", [P, Txt]) )).

% -------------------------------- CSV --------------------------------
exportar_csv(Sol, Arquivo) :-
    file_directory_name(Arquivo, Pasta),
    make_directory_path(Pasta),
    setup_call_cleanup(
        open(Arquivo, write, S, [encoding(utf8)]),
        ( format(S, "data;dia_semana;ordem;materia;tipo;detalhe~n", []),
          forall(member(dia(I, N, Corr, Ns, Rs), Sol),
                 linhas_csv(S, Sol, dia(I, N, Corr, Ns, Rs))) ),
        close(S)).

linhas_csv(S, Sol, dia(I, N, Corr, Ns, Rs)) :-
    data_do_dia(I, Data), fmt_data_ano(Data, SD),
    day_of_the_week(Data, W), nome_dia(W, ND),
    (   N =:= 0
    ->  tipo_dia(Data, Tipo), format(S, "~w;~w;;;~w;~n", [SD, ND, Tipo])
    ;   rapidas_do_dia(Sol, I, Rap), nomes(Rap, NR),
        forall(member(Nm, NR), format(S, "~w;~w;0;~w;revisao_rapida;+1~n", [SD, ND, Nm])),
        ordenar_dia(dia(I, N, Corr, Ns, Rs), Fila),
        forall(nth1(P, Fila, B), linha_bloco(S, SD, ND, P, I, B))
    ).

linha_bloco(S, SD, ND, P, _, correcao) :-
    format(S, "~w;~w;~w;Simulado;correcao;~n", [SD, ND, P]).
linha_bloco(S, SD, ND, P, _, novo-M) :-
    nome_materia(M, Nm), format(S, "~w;~w;~w;~w;novo;~n", [SD, ND, P, Nm]).
linha_bloco(S, SD, ND, P, I, revisao-M) :-
    nome_materia(M, Nm), origens_da_revisao(I, M, Os), atomic_list_concat(Os, ' | ', O),
    format(S, "~w;~w;~w;~w;revisao;~w~n", [SD, ND, P, Nm, O]).

% ------------------------------ datas --------------------------------
nome_dia(1, 'Seg'). nome_dia(2, 'Ter'). nome_dia(3, 'Qua'). nome_dia(4, 'Qui').
nome_dia(5, 'Sex'). nome_dia(6, 'Sáb'). nome_dia(7, 'Dom').

fmt_data(date(_, M, D), A) :- format(atom(A), "~|~`0t~d~2+/~|~`0t~d~2+", [D, M]).
fmt_data_ano(date(Y, M, D), A) :- format(atom(A), "~|~`0t~d~2+/~|~`0t~d~2+/~w", [D, M, Y]).
fmt_dia(Data, A) :-
    day_of_the_week(Data, W), nome_dia(W, N), fmt_data(Data, F),
    format(atom(A), "~w ~w", [N, F]).
