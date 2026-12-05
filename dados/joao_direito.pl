:- encoding(utf8).
% =====================================================================
%  Caso de exemplo: aluno de 3º ano mirando Direito (ENEM/SISU)
%  Só FATOS aqui. Todo o raciocínio está em modelo.pl.
% =====================================================================

aluno('João Pedro', 'Direito - UFPB').

inicio(date(2027, 1, 11)).    % uma segunda-feira
horizonte(28).                % 4 semanas

% blocos de 50 min por dia (1 = segunda ... 7 = domingo)
disponibilidade(1, 3).
disponibilidade(2, 3).
disponibilidade(3, 3).
disponibilidade(4, 3).
disponibilidade(5, 2).
disponibilidade(6, 5).
disponibilidade(7, 0).

simulado(date(2027, 1, 24)).   % domingo, como no ENEM
indisponivel(date(2027, 2, 1)).

% materia(Id, Nome, Area, Peso 1..5, Nivel 1..5)
materia(redacao,    'Redação',    linguagens, 5, 2).
materia(portugues,  'Português',  linguagens, 4, 3).
materia(historia,   'História',   humanas,    4, 3).
materia(geografia,  'Geografia',  humanas,    3, 4).
materia(filosofia,  'Filosofia',  humanas,    3, 2).
materia(matematica, 'Matemática', exatas,     2, 2).
materia(biologia,   'Biologia',   natureza,   1, 3).
