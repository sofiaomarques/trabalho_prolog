# Cronograma de estudos em Prolog

Gerador de cronograma de estudos para vestibular escrito em SWI-Prolog. O modelo distribui blocos de conteúdo novo e de revisão ao longo de um período, levando em conta a disponibilidade diária, simulados, dias indisponíveis, revisão espaçada e a prioridade de cada matéria.

## Como funciona

O raciocínio está em `modelo.pl` e é dividido em dois níveis:

1. **Quantidades (CLP(FD))**: decide quantos blocos de cada matéria entram em cada dia, separando conteúdo novo e revisão. Um branch and bound minimiza o desvio em relação à distribuição ideal, que é proporcional à prioridade das matérias.
2. **Ordem (backtracking)**: com as quantidades fixadas, decide a ordem dos blocos dentro de cada dia, sem ultrapassar o limite de blocos seguidos da mesma área.

Separar os dois níveis elimina a simetria de permutação dentro de cada dia, que deixava a busca inviável quando tudo era resolvido de uma vez.

### Regras do modelo

- **Revisão espaçada**: o conteúdo visto num dia é revisado depois de 1, 7 e 30 dias. A revisão de 1 dia é rápida (15 min no início do dia, não ocupa bloco); as de 7 e 30 dias ocupam um bloco inteiro. Cada revisão cai no primeiro dia útil a partir da data-alvo.
- **Revisões rápidas**: no máximo 3 matérias por dia.
- **Exatas**: no máximo 2 blocos de exatas seguidos.
- **Mesma matéria**: no máximo 2 blocos por dia (novo + revisão).
- **Capacidade**: todo bloco disponível no dia é usado.
- **Cobertura**: toda matéria recebe conteúdo novo pelo menos uma vez por quinzena.
- **Simulados**: o primeiro dia útil depois de um simulado começa com um bloco de correção.
- **Pendências**: revisões que passariam do fim do período são marcadas como pendências do próximo ciclo.
- **Prioridade**: `peso no curso × (6 − nível do aluno)`. Quanto maior o peso e mais fraco o aluno, mais blocos a matéria recebe.

Os limites ficam no topo de `modelo.pl` (`intervalo_revisao/2`, `max_revisoes_rapidas_dia/1`, `max_seguidos/2`, `max_blocos_materia_dia/1`) e podem ser ajustados.

## Dados de entrada

O modelo espera que os seguintes fatos sejam definidos num arquivo de dados carregado junto com `modelo.pl`:

| Fato | Significado |
|---|---|
| `aluno(Nome, Curso)` | Opcional: nome e curso que aparecem no cabeçalho do relatório |
| `inicio(date(A, M, D))` | Data do primeiro dia do cronograma |
| `horizonte(H)` | Quantidade de dias do cronograma |
| `disponibilidade(DiaSemana, Blocos)` | Blocos de estudo por dia da semana (1 = segunda … 7 = domingo); `0` indica descanso |
| `materia(Id, Nome, Area, Peso, Nivel)` | Matéria, área (por exemplo `exatas`), peso no curso e nível do aluno de 1 a 5 |
| `simulado(date(A, M, D))` | Dia de simulado (sem blocos de estudo) |
| `indisponivel(date(A, M, D))` | Dia sem estudo (feriado, viagem etc.) |

Exemplo de arquivo de dados:

```prolog
:- encoding(utf8).

aluno('Ana', 'Medicina').
inicio(date(2026, 3, 2)).
horizonte(28).

disponibilidade(1, 4).
disponibilidade(2, 4).
disponibilidade(3, 4).
disponibilidade(4, 4).
disponibilidade(5, 4).
disponibilidade(6, 3).
disponibilidade(7, 0).

materia(mat, 'Matemática', exatas,    3, 2).
materia(fis, 'Física',     exatas,    2, 3).
materia(qui, 'Química',    exatas,    2, 3).
materia(bio, 'Biologia',   biologicas, 2, 4).
materia(por, 'Português',  linguagens, 2, 4).

simulado(date(2026, 3, 14)).
indisponivel(date(2026, 3, 20)).
```

## Uso

Requer [SWI-Prolog](https://www.swi-prolog.org/) com a biblioteca `clpfd` (já incluída na distribuição padrão).

```prolog
?- [modelo, dados].

% Otimiza por até 60 segundos
?- otimizar(60, Sol, Custo, Status).

% Ordena os blocos de um dia da solução
?- otimizar(60, Sol, _, _), member(Dia, Sol), ordenar_dia(Dia, Fila).
```

`otimizar/4` devolve:

- `Sol`: lista de `dia(I, N, Corr, Novos, Revs)`, com os blocos disponíveis, se o dia abre com correção e as quantidades de blocos novos e de revisão por matéria (na ordem em que as matérias foram declaradas).
- `Custo`: desvio em relação à distribuição ideal.
- `Status`:
  - `otimo`: a busca terminou e a solução é provadamente ótima;
  - `limite_de_tempo`: o tempo acabou, e a solução é a melhor encontrada até então;
  - `inviavel`: não existe cronograma que satisfaça as regras;
  - `sem_solucao_no_tempo`: nenhuma solução foi encontrada dentro do tempo.

`ordenar_dia/2` transforma um dia da solução numa fila de blocos (`correcao`, `revisao-Materia`, `novo-Materia`), com a correção primeiro e as revisões antes do conteúdo novo, reordenando só se necessário para respeitar o limite de blocos seguidos.

## Rodando o projeto completo

Além de `modelo.pl`, o repositório traz:

| Arquivo | Papel |
|---|---|
| `dados/exemplo_medicina.pl` | Caso de exemplo: aluna de Medicina, 35 dias, 2 simulados e feriados de fim de ano |
| `relatorio.pl` | Imprime o cronograma, explica decisões (`por_que/1`, `explicar_dia/1`) e exporta CSV |
| `verificar.pl` | Confere cada regra na solução gerada, sem usar o solver (`verificar/0`) |
| `main.pl` | Ponto de entrada pela linha de comando |
| `rodar.command` | Atalho para macOS: instala o SWI-Prolog com Homebrew, se faltar, e roda o exemplo |

Pela linha de comando:

```bash
swipl main.pl                       # exemplo, 30 s de otimização
swipl main.pl exemplo_medicina 60   # arquivo em dados/ (sem .pl) e tempo em segundos
```

O relatório sai no terminal e em `saida/cronograma.csv`. No macOS também dá para dar dois cliques em `rodar.command`.

Modo interativo:

```bash
swipl dados/exemplo_medicina.pl modelo.pl relatorio.pl verificar.pl
```
```prolog
?- set_stream(user_output, encoding(utf8)).
?- gerar(20).
?- verificar.
?- por_que(redacao).
?- explicar_dia(date(2026,12,28)).
```
