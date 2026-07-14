-- PROJ2 – Cleanup: Drop OR tables and types
DROP INDEX idx_T_Expenses_code;
DROP INDEX idx_T_Expenses_headingId;
DROP INDEX idx_T_Revenues_headingId;
DROP INDEX idx_T_Headings_description;
DROP INDEX idx_T_Leaderships_acronym_periodId_code;
DROP INDEX idx_T_Leaderships_code;
DROP INDEX idx_T_Municipalities_code_designation;
DROP INDEX idx_T_Parties_partyName; 

DROP TABLE T_ARevenues CASCADE CONSTRAINTS;
DROP TABLE T_AExpenses CASCADE CONSTRAINTS;
DROP TABLE T_Leaderships CASCADE CONSTRAINTS;
DROP TABLE T_Municipalities CASCADE CONSTRAINTS;
DROP TABLE T_Headings CASCADE CONSTRAINTS;
DROP TABLE T_Parties CASCADE CONSTRAINTS;
DROP TABLE T_Periods CASCADE CONSTRAINTS;

-- Tables first (reverse dependency order)
-- Apaga completamente uma tabela da base de dados 
-- CASCADE CONTRAINTS: quando uma tabela tem chaves estrangeiras, constraints e depedências o Oracle não deixa
-- apagar a tabela e com este excerto de código, ele remove automaticamente as contraints dependentes
DROP TABLE ARevenues CASCADE CONSTRAINTS;
DROP TABLE AExpenses CASCADE CONSTRAINTS;
DROP TABLE GeoEntities CASCADE CONSTRAINTS;
DROP TABLE Headings CASCADE CONSTRAINTS;
DROP TABLE Periods CASCADE CONSTRAINTS;
DROP TABLE Parties CASCADE CONSTRAINTS;

-- Types (reverse dependency order)
-- Removemos o tipo da base de dados
-- FORCE: se existirem dependências, o Oracle normalmente bloqueia a remoção e com FORCE remove-se dependências
DROP TYPE ARevenue_t FORCE;
DROP TYPE AExpense_t FORCE; 
DROP TYPE FinancialEntry_t FORCE;
DROP TYPE Municipality_t FORCE;
DROP TYPE GeoEntity_t FORCE;
DROP TYPE Leadership_nt FORCE;
DROP TYPE Leadership_t FORCE;
DROP TYPE Heading_t FORCE;
DROP TYPE Period_t FORCE;
DROP TYPE Party_t FORCE;

-- Restaura nomes das tabelas relacionais
-- Aqui o objetivo é voltar ao modelo relacional original
-- Removemos as tabelas OR e voltamos a dar os nomes originais às tabelas relacionais
-- ALTER TABLE T_Headings RENAME TO Headings;
-- ALTER TABLE T_AExpenses RENAME TO AExpenses;
-- ALTER TABLE T_ARevenues RENAME TO ARevenues;
-- ALTER TABLE T_Municipalities RENAME TO Municipalities;
-- ALTER TABLE T_Periods RENAME TO Periods;
-- ALTER TABLE T_Leaderships RENAME TO Leaderships;
-- ALTER TABLE T_Parties RENAME TO Parties;

-- PLANO DE EXECUÇÃO
-- 1. Remove índices criados no populate.sql
-- 2. Apaga as tabelas temporárias
-- 3. Apaga as tabelas do Object-Relational
-- 4. Remove todos os tipos TYPE
-- 5. Restaura os nomes das tabelas relacionais  
