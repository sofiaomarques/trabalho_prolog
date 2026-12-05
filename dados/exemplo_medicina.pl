:- encoding(utf8).
% =====================================================================
%  Caso de exemplo: aluna de 3º ano mirando Medicina (ENEM/SISU)
%  Só FATOS aqui. Todo o raciocínio está em modelo.pl.
% =====================================================================

aluno('Aluna Exemplo', 'Medicina - UFPB').

% Primeiro dia do cronograma e quantos dias planejar
inicio(date(2026, 12, 7)).          % segunda-feira
horizonte(35).                      % 5 semanas

% Blocos de estudo (~50 min) disponíveis por dia da semana
% 1 = segunda ... 7 = domingo
disponibilidade(1, 4).
disponibilidade(2, 4).
disponibilidade(3, 3).
disponibilidade(4, 4).
disponibilidade(5, 3).
disponibilidade(6, 6).
disponibilidade(7, 0).              % domingo livre

% Dias de simulado (o dia inteiro fica reservado)
simulado(date(2026, 12, 12)).
simulado(date(2026, 12, 26)).

% Dias sem estudo (feriados, viagens...)
indisponivel(date(2026, 12, 24)).
indisponivel(date(2026, 12, 25)).
indisponivel(date(2026, 12, 31)).
indisponivel(date(2027, 1, 1)).

% materia(Id, Nome, Area, PesoNoCurso 1..5, NivelDoAluno 1..5)
%   Nivel 1 = muito fraca, 5 = dominando
materia(matematica, 'Matemática', exatas,    3, 2).
materia(fisica,     'Física',     exatas,    3, 2).
materia(quimica,    'Química',    exatas,    3, 3).
materia(biologia,   'Biologia',   natureza,  4, 4).
materia(portugues,  'Português',  linguagens, 2, 4).
materia(redacao,    'Redação',    linguagens, 5, 3).
materia(historia,   'História',   humanas,   1, 3).
materia(geografia,  'Geografia',  humanas,   1, 2).
