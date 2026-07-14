-- 4) Execute some queries on the OR DB.

-- a) Calculate the expenses by period and heading of each region's municipalities. Order municipalities by decreasing population.
-- Fazer uma query que faz uma agregação das despesas dos munícipios organizado por: período, heading e região
-- Os munícipios aparecem ordenados por ordem decrescente
-- Para cada munícipio de uma região: agrupar por período/ano e heading
-- Mostrar valores
-- Ordenar os munícipios do mais populoso para o menos

SELECT geo.designation, g.designation, p.year, p.quarter, h.description, SUM(a.amount) AS TOTAL_EXPENSES
FROM AExpenses a, GeoEntities g, GeoEntities geo, Periods p, Headings h
WHERE a.municipality = REF(g) 
  AND g.parent      = REF(geo)
  AND a.period      = REF(p)
  AND a.heading     = REF(h)
  AND g.geolevel    = 4
GROUP BY geo.designation, g.designation, p.year, p.quarter, h.description, g.population
ORDER BY geo.designation, g.population DESC, p.year, p.quarter, h.description;


-- b) Check whether the values of the higher-level headings are consistent with the corresponding lower values.
-- Para cada heading pai, compara o valor registado diretamente nessa heading com a soma de todos os seus descendentes,
-- considerando tanto AExpenses como ARevenues.

WITH FinancialFacts AS (
  SELECT 'EXPENSE' AS f_type, DEREF(a.municipality).code AS MUNICIPALITY_CODE, DEREF(a.period).periodId AS PERIOD_ID, DEREF(a.heading).headingId AS HEADING_ID, a.amount
  FROM AExpenses a

  UNION ALL

  SELECT 'REVENUE' AS f_type, DEREF(r.municipality).code AS MUNICIPALITY_CODE, DEREF(r.period).periodId AS PERIOD_ID, DEREF(r.heading).headingId AS HEADING_ID, r.amount
  FROM ARevenues r
)

SELECT g.designation AS MUNICIPALITY, p.year, f.f_type, h.headingId, h.description, NVL(MAX(f.amount), 0) AS parent_value,
       NVL((
         SELECT SUM(child.amount)
         FROM FinancialFacts child
         JOIN Headings h_child ON h_child.headingId = child.heading_id
         WHERE child.municipality_code = f.municipality_code
         AND child.period_id = f.period_id
         AND DEREF(h_child.parent).headingId = h.headingId
       ), 0) AS v_child,

       CASE
         WHEN NVL(MAX(f.amount), 0) =
          NVL((
            SELECT SUM(child.amount)
            FROM FinancialFacts child
            JOIN Headings h_child ON h_child.headingId = child.heading_id
            WHERE child.municipality_code = f.municipality_code
              AND child.period_id = f.period_id
              AND DEREF(h_child.parent).headingId = h.headingId
          ), 0)
         THEN 'CONSISTENT'
         ELSE 'INCONSISTENT'
       END

  FROM FinancialFacts f
  JOIN GeoEntities g ON g.code = f.municipality_code
  JOIN Periods p ON p.periodId = f.period_id
  JOIN Headings h ON h.headingId = f.heading_id
  WHERE EXISTS (
    SELECT 1
    FROM Headings h_child
    WHERE DEREF(h_child.parent).headingId = h.headingId
  )
  GROUP BY g.designation, p.year, f.f_type, h.headingId, h.description, f.municipality_code, f.period_id, f.heading_id;

-- c) What is the average expense by a thousand inhabitants on each heading for each party?
-- Para cada partido e heading, calcula a despesa média por mil habitantes.
-- Utiliza o método per_thousand_inh() definido no tipo FinancialEntry_t, que divide
-- o valor da despesa pela população do município e multiplica por 1000.
-- A ligação entre despesa e partido é feita através da nested table leaderships:
-- l.period = REF(p) garante que o partido associado corresponde ao período da despesa,
-- evitando que governos de outros anos contaminem o cálculo.

SELECT pa.partyName, h.description, ROUND(AVG(a.per_thousand_inh()), 4) AS average
FROM AExpenses a, GeoEntities g, Periods p, Headings h, Parties pa, TABLE(g.leaderships) l
WHERE a.municipality = REF(g)
  AND a.period       = REF(p)
  AND a.heading      = REF(h)
  AND l.period       = REF(p)
  AND l.party        = REF(pa)
  AND g.geolevel     = 4
GROUP BY pa.partyName, h.description
ORDER BY pa.partyName, h.description;

-- d) Which party has more investment per square km each year?
-- Para cada ano, determina qual o partido com maior investimento por km².
-- Filtra a heading 'INVESTIMENTOS' e liga cada despesa ao partido que governava
-- o município nesse período (l.period = REF(p)).
-- O rácio é calculado como SUM(despesa) / SUM(área dos municípios governados).
-- RANK() particiona por ano e ordena de forma decrescente, retendo apenas o 1º lugar.

SELECT party, year, investment_per_sqkm
FROM (
    SELECT pa.partyName AS party, p.year,
           ROUND(SUM(a.amount) / SUM(g.area), 4) AS investment_per_sqkm,
           RANK() OVER (PARTITION BY p.year ORDER BY SUM(a.amount) / SUM(g.area) DESC) AS rnk
    FROM AExpenses a, GeoEntities g, Periods p, Headings h, Parties pa, TABLE(g.leaderships) l
    WHERE a.municipality = REF(g)
      AND a.period       = REF(p)
      AND a.heading      = REF(h)
      AND h.description  = 'INVESTIMENTOS'
      AND l.period       = REF(p)
      AND l.party        = REF(pa)
      AND g.geolevel     = 4
    GROUP BY pa.partyName, p.year
)
WHERE rnk = 1
ORDER BY year;

-- e) Which party has more salaries per thousand inhabitants each year?
-- Idêntico à alínea d), mas para a heading 'DESPESA_COM_PESSOAL' (salários/pessoal).
-- O rácio é calculado como SUM(despesa) / SUM(população dos municípios governados) * 1000.
-- RANK() particiona por ano e ordena de forma decrescente, retendo apenas o 1º lugar.
SELECT party, year, salaries_per_1000_inh
FROM (
    SELECT pa.partyName AS party, p.year,
           ROUND(SUM(a.amount) / SUM(g.population) * 1000, 4) AS salaries_per_1000_inh,
           RANK() OVER (PARTITION BY p.year ORDER BY SUM(a.amount) / SUM(g.population) * 1000 DESC) AS rnk
    FROM AExpenses a, GeoEntities g, Periods p, Headings h, Parties pa, TABLE(g.leaderships) l
    WHERE a.municipality = REF(g)
      AND a.period       = REF(p)
      AND a.heading      = REF(h)
      AND h.description  = 'DESPESA_COM_PESSOAL'
      AND l.period       = REF(p)
      AND l.party        = REF(pa)
      AND g.geolevel     = 4
    GROUP BY pa.partyName, p.year
)
WHERE rnk = 1
ORDER BY year;

-- f) Add a query that illustrates the use of OR extensions.
-- Para cada município, mostra a densidade populacional, a região pai e o número de partidos distintos que o governaram.
-- Extensões OR utilizadas:
--   VALUE(g)                          -> materializa o objeto da linha da object table
--   IS OF TYPE (Municipality_t)       -> filtra apenas linhas cujo tipo em runtime é Municipality_t
--   TREAT(VALUE(g) AS Municipality_t) -> downcast para invocar o método pop_density() override (polimorfismo)
--   DEREF(g.parent).designation       -> navega pelo REF do atributo parent sem necessidade de JOIN
--   TABLE(g.leaderships)              -> desdobra a nested table embutida no objeto
SELECT g.designation                                   AS municipality,
       DEREF(g.parent).designation                     AS region,
       TREAT(VALUE(g) AS Municipality_t).pop_density() AS pop_density,
       (SELECT COUNT(DISTINCT l.party)
        FROM TABLE(g.leaderships) l)                   AS distinct_parties
FROM GeoEntities g
WHERE VALUE(g) IS OF TYPE (Municipality_t)
ORDER BY pop_density DESC;