-- Create Environment X : Without indexes or integrity constraints

-- Tables Creation
CREATE TABLE xdistritos AS SELECT * FROM GTD7.distritos;
CREATE TABLE xconcelhos AS SELECT * FROM GTD7.concelhos;
CREATE TABLE xfreguesias AS SELECT * FROM GTD7.freguesias;
CREATE TABLE xpartidos AS SELECT * FROM GTD7.partidos;
CREATE TABLE xparticipacoes AS SELECT * FROM GTD7.participacoes;
CREATE TABLE xlistas AS SELECT * FROM GTD7.listas;
CREATE TABLE xvotacoes AS SELECT * FROM GTD7.votacoes;

-- Question 1 Queries: Selection and Join

-- X
-- 1.a 
SELECT codigo, nome 
FROM xfreguesias 
WHERE concelho = 1103
	OR concelho = (
		SELECT codigo
		FROM xconcelhos
		WHERE nome = 'Azambuja'
	);

/* SELECT codigo, nome 
FROM xfreguesias 
WHERE concelho = 1103 */

-- 1.b
SELECT p.sigla, p.designacao, l.mandatos 
FROM xpartidos p
JOIN xlistas l ON p.sigla = l.partido
JOIN xdistritos d ON l.distrito = d.codigo
WHERE d.nome = 'Lisboa';

-- 1.c
SELECT f.codigo, f.nome AS nome_freguesia, v.votos 
FROM xvotacoes v
JOIN xfreguesias f ON v.freguesia = f.codigo
JOIN xconcelhos c ON f.concelho = c.codigo
JOIN xdistritos d ON c.distrito = d.codigo
WHERE v.partido = 'BE' AND d.nome = 'Lisboa';

-- Question 2 Queries

-- 2.a
SELECT SUM(votos) AS total_votos 
FROM xvotacoes 
WHERE partido = 'PS';

-- 2.b
SELECT d.nome AS nome_distrito, v.partido, SUM(v.votos) AS total_votos
FROM xvotacoes v
JOIN xfreguesias f ON v.freguesia = f.codigo
JOIN xconcelhos c ON f.concelho = c.codigo
JOIN xdistritos d ON c.distrito = d.codigo
GROUP BY d.nome, v.partido
ORDER BY d.nome, total_votos DESC;

-- 2.c
SELECT v.partido, f.nome AS nome_freguesia, v.votos
FROM xvotacoes v
JOIN xfreguesias f ON v.freguesia = f.codigo
WHERE v.votos = (SELECT MAX(votos) FROM xvotacoes);

-- 2.d
SELECT distrito, partido, total_votos
FROM (
	SELECT d.nome AS distrito,
		   v.partido,
		   SUM(v.votos) AS total_votos,
		   RANK() OVER (PARTITION BY d.nome ORDER BY SUM(v.votos) DESC) AS rank
	FROM xvotacoes v
	JOIN xfreguesias f ON v.freguesia = f.codigo
	JOIN xconcelhos c ON f.concelho = c.codigo
	JOIN xdistritos d ON c.distrito = d.codigo
	GROUP BY d.nome, v.partido
) r
WHERE rank = 1
ORDER BY distrito;

-- Question 3 Queries

SELECT sigla, designacao
FROM xpartidos
WHERE sigla NOT IN (
    SELECT l.partido
    FROM xlistas l
    JOIN xdistritos d ON l.distrito = d.codigo
    WHERE d.nome = 'Lisboa'
);

-- Drop Environment X

DROP TABLE xdistritos;
DROP TABLE xconcelhos;
DROP TABLE xfreguesias;
DROP TABLE xpartidos;
DROP TABLE xparticipacoes;
DROP TABLE xlistas;
DROP TABLE xvotacoes;