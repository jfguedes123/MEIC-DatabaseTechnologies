-- PROJ2 – Q1: Object-Relational Schema (Municipal Budgets)

CREATE TYPE GeoEntity_t;
/
CREATE TYPE Heading_t; 
/

-- CREATE TYPE: Definição da classe; Declarar a estrutura do objeto (definir atributos etc)
-- CREATE TYPE BODY: Implementação dos métodos declarados no TYPE

-- FINAL VS NOT FINAL
-- FINAL: O tipo não pode ter subclasses 
-- NOT FINAL: permite herança

-----------------------------------------------------------------------------------------------------

-- Period
-- If quarter is NULL -> annual period
CREATE OR REPLACE TYPE Period_t AS OBJECT (
    -- Identificador do período
    periodId  NUMBER(10),
    year      NUMBER(4),
    -- Trimeste (1-4)
    quarter   NUMBER(1),
    MAP MEMBER FUNCTION map_func RETURN NUMBER
);
/

-----------------------------------------------------------------------------------------------------

-- Party
CREATE OR REPLACE TYPE Party_t AS OBJECT (
    acronym   VARCHAR2(50),
    partyName VARCHAR2(100),
    spectrum  VARCHAR2(50),
    MAP MEMBER FUNCTION map_func RETURN VARCHAR2
);
/

-----------------------------------------------------------------------------------------------------

-- Heading: representa uma rúbrica/orçamento/categoria financeira
-- NOT FINAL: 
CREATE OR REPLACE TYPE Heading_t AS OBJECT (
    headingId   NUMBER(10),
    description VARCHAR2(200),
    type        CHAR(1), -- D/R
    hlevel      NUMBER(3), -- Nível hierárquico
    -- Referência para outro objeto
    -- Isto porque uma rúrica pode ter outra rúbrica como pai 
    parent      REF Heading_t,
    MAP MEMBER FUNCTION map_func  RETURN NUMBER,
    MEMBER FUNCTION    is_expense RETURN NUMBER,
    MEMBER FUNCTION    is_revenue RETURN NUMBER  
) NOT FINAL;
/

-----------------------------------------------------------------------------------------------------

-- Leadership (nested inside Municipality_t, replaces Leaderships junction table)
-- Qual partido governava num determinado período 
-- Permite passar pelos os objetos
CREATE OR REPLACE TYPE Leadership_t AS OBJECT (
    period REF Period_t,
    party  REF Party_t
);
/

-- Criação de Nested Table: lista de objetos no caso Leadership_t
-- Isto acontece porque um munícipio pode ter vários governos ao longo do tempo
CREATE OR REPLACE TYPE Leadership_nt AS TABLE OF Leadership_t; 
/

-----------------------------------------------------------------------------------------------------

-- País (0); NUT I (1); NUT II (2); NUT III (3); Munícipio (4)
CREATE OR REPLACE TYPE GeoEntity_t AS OBJECT (
    code        VARCHAR2(20),
    designation VARCHAR2(200),
    acronym     VARCHAR2(50),
    area        NUMBER(12, 2),
    population  NUMBER(12),
    geolevel    NUMBER(2), 
    -- Há hierarquia geográfica
    parent      REF GeoEntity_t,
    -- Cada entidade geográfica contém uma lista de governos ao longo do tempo
    leaderships Leadership_nt,
    MAP MEMBER FUNCTION map_func   RETURN NUMBER,
    MEMBER FUNCTION    pop_density RETURN NUMBER,
    MEMBER FUNCTION count_wins_party(p_party REF Party_t) RETURN NUMBER
) NOT FINAL;
/

-----------------------------------------------------------------------------------------------------

-- Municipality (subtype of GeoEntity_t)
-- Cada munícipio torna-se um objeto GeoEntity que conté atributos normais, um REF para o pai 
-- e uma lista de governos
-- Herda GeoEntity_t, reutiliza os atributos e métodos do pai, mas altera (OVERRIDE) o método pop_density()
-- isto denomina-se por Polimorfismo (o mesmo método tem comportamentos diferentes)
CREATE OR REPLACE TYPE Municipality_t UNDER GeoEntity_t (
    OVERRIDING MEMBER FUNCTION pop_density RETURN NUMBER,
    MEMBER FUNCTION total_expenses(p_period REF Period_t) RETURN NUMBER,
    MEMBER FUNCTION total_revenues(p_period REF Period_t) RETURN NUMBER,
    MEMBER FUNCTION balance(p_period REF Period_t) RETURN NUMBER
);
/

-----------------------------------------------------------------------------------------------------

-- FinancialEntry (NOT INSTANTIABLE NOT FINAL: abstract base for expenses/revenues)
-- Ou seja, não posso criar objetos diretamente deste tipo
CREATE OR REPLACE TYPE FinancialEntry_t AS OBJECT (
    heading      REF Heading_t,
    period       REF Period_t,
    municipality REF GeoEntity_t,
    amount       NUMBER(15, 2),
    MEMBER FUNCTION per_thousand_inh RETURN NUMBER,
    MEMBER FUNCTION per_sqkm         RETURN NUMBER
) NOT INSTANTIABLE NOT FINAL;
/


-- AExpense / ARevenue (concrete subtypes of FinancialEntry_t)
-- Quando um tipo herda (UNDER) o oracle coloca os atributos herdados e só depois
-- os atributos novos
CREATE OR REPLACE TYPE AExpense_t UNDER FinancialEntry_t (
    aexpensesId NUMBER(10)
);
/

CREATE OR REPLACE TYPE ARevenue_t UNDER FinancialEntry_t (
    arevenueId NUMBER(10)
);
/

-----------------------------------------------------------------------------------------------------

-- MAP MEMBER FUNCTION
-- Os objetos não podem ser comparados diretamente
-- MAP FUNCTION converte o objeto num valor escalar simples

CREATE OR REPLACE TYPE BODY Period_t AS
    MAP MEMBER FUNCTION map_func RETURN NUMBER IS
    BEGIN
        -- Se quarter for NULL usa-se 0
        RETURN year * 10 + NVL(quarter, 0);
    END map_func;
END;
/ 

-- Esta MAP FUNCTION trasnforma Party_t numa string

CREATE OR REPLACE TYPE BODY Party_t AS
    MAP MEMBER FUNCTION map_func RETURN VARCHAR2 IS
    BEGIN
        RETURN partyName;
    END map_func;
END;
/

-- O método SELF representa o próprio objeto atual, como o "this" no C++ 

CREATE OR REPLACE TYPE BODY Heading_t AS
    MAP MEMBER FUNCTION map_func RETURN NUMBER IS
    BEGIN
        RETURN headingId;
    END map_func;

    MEMBER FUNCTION is_expense RETURN NUMBER IS
    BEGIN
        RETURN CASE WHEN SELF.type = 'D' THEN 1 ELSE 0 END;
    END is_expense;

    MEMBER FUNCTION is_revenue RETURN NUMBER IS
    BEGIN
        RETURN CASE WHEN SELF.type = 'R' THEN 1 ELSE 0 END;
    END is_revenue;
END;
/

CREATE OR REPLACE TYPE BODY GeoEntity_t AS
    MAP MEMBER FUNCTION map_func RETURN NUMBER IS
    BEGIN
        RETURN NVL(population, 0);
    END map_func;

    MEMBER FUNCTION pop_density RETURN NUMBER IS
    BEGIN
        IF area IS NULL OR area = 0 THEN RETURN 0;
        ELSE RETURN ROUND(population / area, 2);
        END IF;
    END pop_density;

    MEMBER FUNCTION count_wins_party(p_party REF Party_t) RETURN NUMBER IS 
        total NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO total 
        -- Na tabela deste munícipio
        FROM TABLE(SELF.leaderships) l 
        WHERE l.party = p_party;
        RETURN total;
    END count_wins_party;
END;
/

-- Object tables: cada linha é um objeto "Period_t"
CREATE TABLE Periods OF Period_t (
    PRIMARY KEY (periodId)
);

CREATE TABLE Parties OF Party_t (
    PRIMARY KEY (acronym)
);

CREATE TABLE Headings OF Heading_t (
    PRIMARY KEY (headingId),
    -- Restringe valores possíves de type
    CHECK (type IN ('D', 'R')),
    -- O atributo parent só pode apontar para tabelas Headings
    SCOPE FOR (parent) IS Headings
);

-- Stores all geographic levels; Municipality_t rows via substitutability
CREATE TABLE GeoEntities OF GeoEntity_t (
    PRIMARY KEY (code),
    SCOPE FOR (parent) IS GeoEntities
)
NESTED TABLE leaderships STORE AS LeadershipsNT;

CREATE TABLE AExpenses OF AExpense_t (
    PRIMARY KEY (aexpensesId),
    -- Diz que o atributo heading só pode ser do tipo Heading
    -- Garante integridade das referências e o Oracle sabe onde procurar o objeto
    SCOPE FOR (heading)      IS Headings,
    SCOPE FOR (period)       IS Periods,
    SCOPE FOR (municipality) IS GeoEntities
);

CREATE TABLE ARevenues OF ARevenue_t (
    PRIMARY KEY (arevenueId),
    SCOPE FOR (heading)      IS Headings,
    SCOPE FOR (period)       IS Periods,
    SCOPE FOR (municipality) IS GeoEntities
);


CREATE OR REPLACE TYPE BODY Municipality_t AS
    -- Densidade
    OVERRIDING MEMBER FUNCTION pop_density RETURN NUMBER IS
    BEGIN
        IF area IS NULL OR area = 0 THEN RETURN 0;
        ELSE RETURN ROUND(population / area, 4);
        END IF;
    END pop_density;

    -- Despesas do munícipio atual
    MEMBER FUNCTION total_expenses(p_period REF Period_t) RETURN NUMBER IS
        total    NUMBER;
        v_ref    REF GeoEntity_t;
    BEGIN
        SELECT REF(g) INTO v_ref FROM GeoEntities g WHERE g.code = SELF.code;
        SELECT NVL(SUM(a.amount), 0)
        INTO total
        FROM AExpenses a
        WHERE a.municipality = v_ref AND a.period = p_period;
        RETURN total;
    END total_expenses;

    -- Receita do munícipio atual
    MEMBER FUNCTION total_revenues(p_period REF Period_t) RETURN NUMBER IS
        total    NUMBER;
        v_ref    REF GeoEntity_t;
    BEGIN
        SELECT REF(g) INTO v_ref FROM GeoEntities g WHERE g.code = SELF.code;
        SELECT NVL(SUM(a.amount), 0)
        INTO total
        FROM ARevenues a
        WHERE a.municipality = v_ref AND a.period = p_period;
        RETURN total;
    END total_revenues;

    -- Balanço
    MEMBER FUNCTION balance(p_period REF Period_t) RETURN NUMBER IS
        revenues NUMBER;
        expenses NUMBER;
        v_ref    REF GeoEntity_t;
    BEGIN
        SELECT REF(g) INTO v_ref FROM GeoEntities g WHERE g.code = SELF.code;
        SELECT NVL(SUM(a.amount), 0)
        INTO expenses
        FROM AExpenses a
        WHERE a.municipality = v_ref AND a.period = p_period;

        SELECT NVL(SUM(a.amount), 0)
        INTO revenues
        FROM ARevenues a
        WHERE a.municipality = v_ref AND a.period = p_period;

        RETURN revenues - expenses;
    END balance;
END;
/

-- FinancialEntry body placed after GeoEntities table exists (SELECT INTO requires it)
CREATE OR REPLACE TYPE BODY FinancialEntry_t AS
    -- Valor por 1000 habitantes
    MEMBER FUNCTION per_thousand_inh RETURN NUMBER IS
        -- Variável local
        v_pop NUMBER;
    BEGIN
        -- Procura o munícipio correto na tabela GeoEntities
        SELECT g.population INTO v_pop FROM GeoEntities g WHERE REF(g) = SELF.municipality;
        IF v_pop IS NULL OR v_pop = 0 THEN RETURN 0;
        -- Cálculo por 1000 habitantes
        ELSE RETURN ROUND(amount / v_pop * 1000, 4);
        END IF;
    END per_thousand_inh;

    MEMBER FUNCTION per_sqkm RETURN NUMBER IS
        v_area NUMBER;
    BEGIN
        SELECT g.area INTO v_area FROM GeoEntities g WHERE REF(g) = SELF.municipality;
        IF v_area IS NULL OR v_area = 0 THEN RETURN 0;
        ELSE RETURN ROUND(amount / v_area, 4);
        END IF;
    END per_sqkm;
END;
/

