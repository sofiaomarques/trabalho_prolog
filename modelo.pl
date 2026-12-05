:- encoding(utf8).
% =====================================================================
%  modelo.pl — o raciocínio do cronograma
%
%  Nível 1 (CLP(FD)): decide QUANTOS blocos de cada matéria entram em
%     cada dia (conteúdo novo e revisão), respeitando capacidade,
%     revisão espaçada, cobertura e o limite de exatas seguidas.
%     Branch and bound minimiza o desvio da distribuição ideal.
%  Nível 2 (backtracking puro): decide a ORDEM dos blocos dentro de
%     cada dia, sem estourar "no máximo 2 exatas seguidas".
%
%  Separar os níveis elimina a simetria de permutação dentro do dia,
%  que tornava a busca inviável.
% =====================================================================

:- use_module(library(clpfd)).
:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(pairs)).

:- dynamic simulado/1, indisponivel/1.

% --------------------------- regras ajustáveis -----------------------
% intervalo_revisao(Dias, Tipo)
%   rapida -> revisão de 15 min no início do dia (não ocupa bloco)
%   bloco  -> ocupa um bloco inteiro do cronograma
intervalo_revisao(1,  rapida).
intervalo_revisao(7,  bloco).
intervalo_revisao(30, bloco).

max_revisoes_rapidas_dia(3).      % no máx. 3 matérias na revisão rápida do dia
max_seguidos(exatas, 2).          % no máximo 2 blocos de exatas em sequência
max_blocos_materia_dia(2).        % mesma matéria (novo + revisão) no máx. 2x/dia

% ============================ CALENDÁRIO =============================

data_do_dia(I, date(Y, M, D)) :-
    inicio(date(Y0, M0, D0)),
    date_time_stamp(date(Y0, M0, D0, 12, 0, 0, 0, -, -), S0),
    S is S0 + (I - 1) * 86400,
    stamp_date_time(S, date(Y, M, D, _, _, _, _, _, _), 0).

tipo_dia(Data, simulado)     :- simulado(Data), !.
tipo_dia(Data, indisponivel) :- indisponivel(Data), !.
tipo_dia(Data, descanso)     :- day_of_the_week(Data, W), disponibilidade(W, 0), !.
tipo_dia(_, estudo).

blocos_do_dia(Data, N) :-
    tipo_dia(Data, Tipo),
    (   Tipo == estudo
    ->  day_of_the_week(Data, W), disponibilidade(W, N)
    ;   N = 0
    ).

dia_util(I) :-
    data_do_dia(I, Data),
    blocos_do_dia(Data, N),
    N > 0.

% Revisão +R do conteúdo visto no dia D cai no primeiro dia útil >= D+R
alvo_revisao(D, R, T) :-
    intervalo_revisao(R, _),
    T0 is D + R,
    horizonte(H),
    once(( between(T0, H, T1), dia_util(T1) )),
    T = T1.

% Revisão que não cabe no horizonte vira pendência do próximo ciclo,
% já marcada no primeiro dia útil (até 14 dias de folga)
revisao_pendente(D, R, Data) :-
    intervalo_revisao(R, _),
    \+ alvo_revisao(D, R, _),
    T0 is D + R, T1 is T0 + 14,
    once(( between(T0, T1, T), dia_util(T) )),
    data_do_dia(T, Data).

% O primeiro dia útil depois de cada simulado abre com a correção
dias_correcao(L) :-
    horizonte(H),
    findall(C, ( between(1, H, J),
                 data_do_dia(J, DS), simulado(DS),
                 J1 is J + 1,
                 once(( between(J1, H, C), dia_util(C) )) ), L).

dia_correcao(I) :- dias_correcao(L), memberchk(I, L).

% Dias cujo conteúdo deve ser revisado (do Tipo dado) no dia T
origens(T, Tipo, Ds) :-
    horizonte(H),
    findall(D, ( between(1, H, D), dia_util(D),
                 intervalo_revisao(R, Tipo), alvo_revisao(D, R, T) ), Ds0),
    sort(Ds0, Ds).

% ============================ MATÉRIAS ===============================

materias(L) :- findall(Id, materia(Id, _, _, _, _), L).

% Mais peso no curso e mais fraco o aluno => mais prioridade
prioridade(Id, P) :-
    materia(Id, _, _, Peso, Nivel),
    P is Peso * (6 - Nivel).

% ======================= NÍVEL 1: QUANTIDADES ========================
%  Cada dia: d(I, N, Corr, Novos, Revs, Tem)
%    N      blocos disponíveis      Corr  1 se abre com correção
%    Novos  blocos novos por matéria (0..2)
%    Revs   revisão em bloco por matéria (0/1)
%    Tem    1 se a matéria teve conteúdo novo no dia

construir_modelo(Dias, Totais, TotalNovo, Custo) :-
    materias(Ms), length(Ms, K),
    horizonte(H), numlist(1, H, Is),
    maplist(modelo_dia(Ms, K), Is, Dias),
    findall(T, ( between(1, H, T), dia_util(T) ), Uteis),
    maplist(revisoes_em_bloco(Dias), Uteis),
    maplist(revisoes_rapidas(Dias, K), Uteis),
    restricao_cobertura(Dias),
    objetivo(Dias, Ms, Totais, TotalNovo, Custo).

modelo_dia(Ms, K, I, d(I, N, Corr, Novos, Revs, Tem)) :-
    data_do_dia(I, Data),
    blocos_do_dia(Data, N),
    ( N > 0, dia_correcao(I) -> Corr = 1 ; Corr = 0 ),
    length(Novos, K), length(Revs, K), length(Tem, K),
    max_blocos_materia_dia(MaxM),
    Novos ins 0..MaxM,
    Revs ins 0..1,
    maplist(limite_materia_dia(MaxM), Novos, Revs),
    maplist(tem_novo, Novos, Tem),
    % todo bloco disponível é usado
    sum(Novos, #=, SN), sum(Revs, #=, SR),
    SN + SR + Corr #= N,
    % "no máximo Max blocos da área seguidos": numa fila de N blocos,
    % cabem no máximo N - N//(Max+1) blocos da área
    findall(A-Max, max_seguidos(A, Max), Regras),
    maplist(limite_area(Ms, N, Novos, Revs), Regras).

limite_materia_dia(Max, Nv, R) :- Nv + R #=< Max.
tem_novo(Nv, T) :- T #<==> (Nv #> 0).

limite_area(Ms, N, Novos, Revs, Area-Max) :-
    Lim is N - N // (Max + 1),
    blocos_da_area(Ms, Area, Novos, Revs, Bs),
    sum(Bs, #=<, Lim).

blocos_da_area([], _, [], [], []).
blocos_da_area([M|Ms], Area, [Nv|Ns], [R|Rs], Bs) :-
    (   materia(M, _, Area, _, _)
    ->  Bs = [Nv, R|Bs1]
    ;   Bs = Bs1
    ),
    blocos_da_area(Ms, Area, Ns, Rs, Bs1).

% Revisão em bloco: matéria tem revisão em T  <=>  teve conteúdo novo
% em alguma origem de T  (obrigatória E justificada)
revisoes_em_bloco(Dias, T) :-
    nth1(T, Dias, d(_, _, _, _, RevT, _)),
    origens(T, bloco, Ds),
    maplist(tem_do_dia(Dias), Ds, TemLists),
    length(RevT, K),
    transpor_k(K, TemLists, PorMateria),
    maplist(ou_logico, PorMateria, RevT).

% Revisão rápida: não ocupa bloco, mas cabe no máximo N matérias por
% dia -> limita quantas matérias diferentes entram no dia de origem
revisoes_rapidas(Dias, K, T) :-
    origens(T, rapida, Ds),
    maplist(tem_do_dia(Dias), Ds, TemLists),
    transpor_k(K, TemLists, PorMateria),
    length(Rap, K),
    maplist(ou_logico, PorMateria, Rap),
    max_revisoes_rapidas_dia(Max),
    sum(Rap, #=<, Max).

tem_do_dia(Dias, D, Tem) :- nth1(D, Dias, d(_, _, _, _, _, Tem)).

transpor_k(K, [], PorMateria) :- !,
    length(PorMateria, K), maplist(=([]), PorMateria).
transpor_k(_, Ls, PorMateria) :- transpose(Ls, PorMateria).

ou_logico(Ls, B) :-
    B in 0..1,
    sum(Ls, #=, S),
    B #<==> (S #> 0).

% Cobertura: toda matéria recebe conteúdo novo em cada quinzena
% (semanal é impossível em semanas com feriado + simulado)
restricao_cobertura(Dias) :-
    horizonte(H),
    NQ is H // 14,
    findall(Q, between(1, NQ, Q), Qs),
    maplist(cobertura_quinzena(Dias), Qs).

cobertura_quinzena(Dias, Q) :-
    Pula is (Q - 1) * 14,
    length(Pre, Pula), append(Pre, Resto, Dias),
    length(Periodo, 14), append(Periodo, _, Resto),
    maplist(novos_de, Periodo, NovLists),
    transpose(NovLists, PorMateria),
    maplist(pelo_menos_um, PorMateria).

novos_de(d(_, _, _, Novos, _, _), Novos).
pelo_menos_um(L) :- sum(L, #>=, 1).

% Objetivo: blocos novos proporcionais à prioridade
%   custo = soma |Total_s * SomaPrior - Prior_s * TotalNovos|
objetivo(Dias, Ms, Totais, TotalNovo, Custo) :-
    maplist(novos_de, Dias, NovLists),
    transpose(NovLists, PorMateria),
    maplist(soma, PorMateria, Totais),
    maplist(prioridade, Ms, Ps),
    sum_list(Ps, SP),
    sum(Totais, #=, TotalNovo),
    maplist(desvio(SP, TotalNovo), Totais, Ps, Devs),
    sum(Devs, #=, Custo).

soma(L, S) :- sum(L, #=, S).
desvio(SP, TN, T, P, Dv) :- Dv #= abs(T * SP - P * TN).

% ============================== BUSCA ================================
%  Branch and bound "anytime": acha uma solução, exige custo menor e
%  repete. Se a busca esgotar, a última solução é ÓTIMA (provado).

uma_solucao(Limite, Sol, Custo) :-
    construir_modelo(Dias, _, _, Custo),
    (   Limite == inf -> true ; Custo #< Limite ),
    materias(Ms), maplist(prioridade, Ms, Ps),
    length(Ms, K), length(Zeros, K), maplist(=(0), Zeros),
    rotular_dias(Dias, Ps, Zeros),
    maplist(extrair, Dias, Sol).

%  Heurística de busca (continua completa, só muda a ordem):
%  dia a dia, tenta primeiro dar blocos à matéria mais "atrasada",
%  isto é, com menor (blocos já recebidos + 1) / prioridade.
rotular_dias([], _, _).
rotular_dias([d(_, _, _, Novos, _, _)|Ds], Ps, Acum) :-
    maplist(chave_atraso, Acum, Ps, Novos, Pares),
    keysort(Pares, Ordenados),
    pairs_values(Ordenados, Vars),
    labeling([leftmost, down], Vars),
    maplist(somar, Acum, Novos, Acum1),
    rotular_dias(Ds, Ps, Acum1).

chave_atraso(A, P, V, Chave-V) :- Chave is (A + 1) / P.
somar(A, N, S) :- S is A + N.

extrair(d(I, N, Corr, Novos, Revs, _), dia(I, N, Corr, Novos, Revs)).

otimizar(Segundos, Sol, Custo, Status) :-
    nb_setval(melhor, nenhuma),
    get_time(T0), Fim is T0 + Segundos,
    melhorar(inf, Fim, Status0),
    nb_getval(melhor, Melhor),
    (   Melhor = sol(Sol, Custo) -> Status = Status0
    ;   Status0 == otimo -> Status = inviavel        % busca esgotou: provado
    ;   Status = sem_solucao_no_tempo
    ).

melhorar(Limite, Fim, Status) :-
    get_time(Agora), Resta is Fim - Agora,
    (   Resta =< 0
    ->  Status = limite_de_tempo
    ;   catch(call_with_time_limit(Resta,
                  (   uma_solucao(Limite, Sol, C) -> R = ok(Sol, C) ; R = esgotou )),
              time_limit_exceeded, R = timeout),
        (   R = ok(Sol, C)
        ->  nb_setval(melhor, sol(Sol, C)),
            format("  ... cronograma com custo ~w~n", [C]),
            melhorar(C, Fim, Status)
        ;   R == esgotou
        ->  Status = otimo
        ;   Status = limite_de_tempo
        )
    ).

% ========================= NÍVEL 2: ORDEM ============================
%  Transforma as quantidades do dia em uma fila de blocos e acha, por
%  backtracking, uma ordem sem estourar o limite de blocos seguidos.
%  Preferências: correção primeiro, revisões antes de conteúdo novo.

ordenar_dia(dia(_, _, Corr, Novos, Revs), Fila) :-
    materias(Ms),
    itens(Ms, revisao, Revs, IR),
    itens(Ms, novo, Novos, IN),
    ( Corr =:= 1 -> IC = [correcao] ; IC = [] ),
    append([IC, IR, IN], Itens),
    % permutation/2 gera primeiro a ordem preferida; backtracking
    % só reordena se a regra de blocos seguidos for violada
    once(( permutation(Itens, Fila), fila_ok(Fila) )).

itens([], _, [], []).
itens([M|Ms], Tipo, [Q|Qs], Itens) :-
    length(L, Q), maplist(=(Tipo-M), L),
    itens(Ms, Tipo, Qs, Resto),
    append(L, Resto, Itens).

fila_ok(Fila) :-
    forall(max_seguidos(Area, Max), sem_sequencia(Fila, Area, Max, 0)).

sem_sequencia([], _, _, _).
sem_sequencia([B|Bs], Area, Max, Seg) :-
    (   bloco_da_area(B, Area) -> Seg1 is Seg + 1 ; Seg1 = 0 ),
    Seg1 =< Max,
    sem_sequencia(Bs, Area, Max, Seg1).

bloco_da_area(_-M, Area) :- materia(M, _, Area, _, _).
