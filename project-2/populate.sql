-- Cópias das tabelas de GTD12
CREATE TABLE T_Periods AS SELECT * FROM GTD12.Periods;
CREATE TABLE T_Parties AS SELECT * FROM GTD12.Parties;
CREATE TABLE T_Headings AS SELECT * FROM GTD12.Headings;
CREATE TABLE T_Municipalities AS SELECT * FROM GTD12.Municipalities;
CREATE TABLE T_Leaderships AS SELECT * FROM GTD12.Leaderships;
CREATE TABLE T_AExpenses AS SELECT * FROM GTD12.AExpenses; 
CREATE TABLE T_ARevenues AS SELECT * FROM GTD12.ARevenues;

-- Indexes - exceto os índices relacionados à Primary Key
CREATE INDEX idx_T_Expenses_code ON T_AExpenses(code);
CREATE INDEX idx_T_Expenses_headingId ON T_AExpenses(headingid);
CREATE INDEX idx_T_Revenues_headingId ON T_ARevenues(headingid);
CREATE INDEX idx_T_Headings_description ON T_Headings(description);
CREATE INDEX idx_T_Leaderships_acronym_periodId_code ON T_Leaderships(acronym, periodid, code);
CREATE INDEX idx_T_Leaderships_code ON T_Leaderships(code);
CREATE INDEX idx_T_Municipalities_code_designation ON T_Municipalities(code, designation);
CREATE INDEX idx_T_Parties_partyName ON T_Parties(partyname);

-- Periods 
INSERT INTO PERIODS
SELECT Period_t(periodid, year, quarter)
FROM T_Periods;


-- Parties
INSERT INTO Parties
SELECT Party_t(acronym, partyName, spectrum)
FROM T_Parties;

-- Headings
INSERT INTO Headings
SELECT Heading_t(headingId, description, type, hlevel, NULL)
FROM T_Headings;

UPDATE Headings h
SET h.parent =(
    SELECT REF(p)
    FROM Headings p, T_Headings r
    WHERE r.headingId = h.headingId
    AND p.headingId = r.parent)
WHERE EXISTS (
    SELECT 1
    FROM T_Headings r
    WHERE r.headingId = h.headingId
    AND r.parent IS NOT NULL);


-- GeoEntities
-- Transforma cada linha relacional num objeto Oracle
-- Regiões (NUT III, NUT II, NUT I, País) inseridas como GeoEntity_t
INSERT INTO GeoEntities
SELECT GeoEntity_t(
    code,
    designation,
    acronym,
    area,
    population,
    geolevel,
    NULL,
    CAST(MULTISET(SELECT NULL FROM dual WHERE 1=0) AS Leadership_nt)
)
FROM T_Municipalities
WHERE geolevel != 4;

-- Municípios inseridos como Municipality_t para ativar polimorfismo
-- (pop_density override, total_expenses, total_revenues, balance)
INSERT INTO GeoEntities
SELECT Municipality_t(
    code,
    designation,
    acronym,
    area,
    population,
    geolevel,
    NULL,
    CAST(MULTISET(SELECT NULL FROM dual WHERE 1=0) AS Leadership_nt)
)
FROM T_Municipalities
WHERE geolevel = 4;

UPDATE GeoEntities g
SET g.parent = (
    SELECT REF(p)
    FROM GeoEntities p
    JOIN T_Municipalities r ON r.parent = p.code
    WHERE r.code = g.code)
WHERE EXISTS (
    SELECT 1
    FROM T_Municipalities r
    WHERE r.code = g.code
    AND r.parent IS NOT NULL);

-- UPDATE para Leadersehips
UPDATE GeoEntities g
-- Preenche a lista leaderships de cada munÃ­cipio 
-- Cada leaderships Ã© constituÃ­do por perÃ­do e partido 
SET g.leaderships =
    CAST(
        MULTISET(
            SELECT Leadership_t(
                (SELECT REF(p)
                 FROM Periods p
                 WHERE p.periodId = l.periodId),
                (SELECT REF(pa)
                 FROM Parties pa
                 WHERE pa.acronym = l.acronym)
            )
            FROM T_Leaderships l
            WHERE l.code = g.code
        )
    AS Leadership_nt);

-- Expenses 
-- Para cada linha T_AExpenses o ORACLE cria um objeto AExpense_t
INSERT INTO AExpenses
SELECT AExpense_t(
    (SELECT REF(h)
     FROM Headings h
     WHERE h.headingId = e.headingId),
    (SELECT REF(p)
     FROM Periods p
     WHERE p.periodId = e.periodId),
    (SELECT REF(g)
     FROM GeoEntities g
     WHERE g.code = e.code),
    e.amount,
    e.aexpensesId
)
FROM T_AExpenses e;


-- Revenues
INSERT INTO ARevenues
SELECT ARevenue_t(
    (SELECT REF(h)
     FROM Headings h
     WHERE h.headingId = r.headingId),
    (SELECT REF(p)
     FROM Periods p
     WHERE p.periodId = r.periodId),
    (SELECT REF(g)
     FROM GeoEntities g
     WHERE g.code = r.code),
    r.amount,
    r.arevenuesid
)
FROM T_ARevenues r;

COMMIT;


