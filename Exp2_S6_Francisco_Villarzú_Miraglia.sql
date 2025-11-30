-- CASO 1. Reportería de asesorías:
SELECT b.id_profesional AS ID,
       b.nombre_completo AS PROFESIONAL,
       b.nro_asesoria_banca AS NRO_ASESORIA_BANCA,
       b.monto_total_banca AS MONTO_TOTAL_BANCA,
       r.nro_asesoria_retail AS NRO_ASESORIA_RETAIL,
       r.monto_total_retail AS MONTO_TOTAL_RETAIL,
       (b.nro_asesoria_banca + r.nro_asesoria_retail) AS TOTAL_ASESORIAS,
       TO_CHAR(
            ROUND(
                NVL(b.MONTO_TOTAL_BANCA_NUM, 0) + NVL(r.MONTO_TOTAL_RETAIL_NUM, 0)
            ),
            '$999G999G999'
        ) AS TOTAL_HONORARIOS
        
FROM
(
    (SELECT p.id_profesional
     FROM profesional p
          INNER JOIN asesoria a
                ON p.id_profesional   = a.id_profesional
          INNER JOIN empresa e
                ON e.cod_empresa      = a.cod_empresa
                          
     WHERE e.cod_sector = 3
     GROUP BY
           p.id_profesional)
    
    INTERSECT
    
    (SELECT p.id_profesional
     FROM profesional p
          INNER JOIN asesoria a
                ON p.id_profesional   = a.id_profesional
          INNER JOIN empresa e
                ON e.cod_empresa      = a.cod_empresa
     WHERE e.cod_sector = 4
     GROUP BY
           p.id_profesional)
) v

INNER JOIN
(
    SELECT p.id_profesional AS ID,
           INITCAP(LOWER(p.appaterno || ' ' || p.apmaterno || ' ' || p.nombre)) AS PROFESIONAL,
           COUNT(*) AS NRO_ASESORIA_BANCA,
           ROUND(SUM(NVL(a.honorario, 0))) AS MONTO_TOTAL_BANCA_NUM,
           TO_CHAR(ROUND(SUM(NVL(a.honorario, 0))), '$999G999G999') AS MONTO_TOTAL_BANCA
       
    FROM profesional p
         INNER JOIN asesoria a
               ON p.id_profesional   = a.id_profesional
         INNER JOIN empresa e
               ON e.cod_empresa      = a.cod_empresa
          
    WHERE e.cod_sector = 3
    GROUP BY 
        p.id_profesional, 
        p.appaterno, p.apmaterno, 
        p.nombre
) b
    ON b.id_profesional = v.id_profesional
    
INNER JOIN
(
    SELECT p.id_profesional AS ID,
           COUNT(*) AS NRO_ASESORIA_RETAIL,
           ROUND(SUM(NVL(a.honorario, 0))) AS MONTO_TOTAL_RETAIL_NUM,
           TO_CHAR(ROUND(SUM(NVL(a.honorario, 0))), '$999G999G999') AS MONTO_TOTAL_RETAIL
           
    FROM profesional p
        INNER JOIN asesoria a
              ON p.id_profesional   = a.id_profesional
        INNER JOIN empresa e
              ON e.cod_empresa      = a.cod_empresa
              
    WHERE e.cod_sector = 4
    GROUP BY 
        p.id_profesional
) r
    ON r.id_profesional = v.id_profesional

ORDER BY b.id_profesional ASC;



-- CASO 2. Resumen de honorarios:
DROP TABLE REPORTE_MES PURGE;

CREATE TABLE REPORTE_MES AS
SELECT p.id_profesional AS ID_PROF,
       INITCAP(LOWER(p.appaterno || ' ' || p.apmaterno || ' ' || p.nombre)) AS NOMBRE_COMPLETO,
       INITCAP(LOWER(pr.nombre_profesion)) AS NOMBRE_PROFESION,
       INITCAP(LOWER(c.nom_comuna)) AS NOM_COMUNA,
       COUNT(*) AS NRO_ASESORIAS,
       ROUND(SUM(NVL(a.honorario, 0))) AS MONTO_TOTAL_HONORARIOS,
       ROUND(AVG(NVL(a.honorario, 0))) AS PROMEDIO_HONORARIO,
       ROUND(MIN(NVL(a.honorario, 0))) AS HONORARIO_MINIMO,
       ROUND(MAX(NVL(a.honorario, 0))) AS HONORARIO_MAXIMO
       
FROM profesional p
     INNER JOIN asesoria a
           ON p.id_profesional    = a.id_profesional
     INNER JOIN profesion pr
           ON p.cod_profesion     = pr.cod_profesion
     INNER JOIN comuna c
           ON p.cod_comuna        = c.cod_comuna
WHERE a.fin_asesoria IS NOT NULL
  AND EXTRACT(MONTH FROM a.fin_asesoria) = 4
  AND EXTRACT(YEAR FROM a.fin_asesoria) = EXTRACT(YEAR FROM SYSDATE) - 1
GROUP BY p.id_profesional, p.appaterno, p.apmaterno, p.nombre,
         pr.nombre_profesion, c.nom_comuna
ORDER BY p.id_profesional ASC;

SELECT * FROM REPORTE_MES;



-- Caso 3. Modificación de honorarios:
SELECT SUM(NVL(a.honorario, 0)) AS HONORARIO,
       p.id_profesional AS ID_PROFESIONAL,
       p.numrun_prof AS NUMRUN_PROF,
       p.sueldo AS SUELDO
       
FROM profesional p
     INNER JOIN asesoria a
           ON a.id_profesional      = p.id_profesional
WHERE a.fin_asesoria IS NOT NULL
  AND EXTRACT(MONTH FROM a.fin_asesoria) = 3
  AND EXTRACT(YEAR FROM a.fin_asesoria) = EXTRACT(YEAR FROM SYSDATE) - 1
GROUP BY 
    p.id_profesional, 
    p.numrun_prof, 
    p.sueldo

ORDER BY p.id_profesional ASC;

UPDATE profesional p
SET p.sueldo =
    ROUND(
        NVL(p.sueldo, 0) *
        CASE
            WHEN NVL(
                      (SELECT SUM(NVL(a.honorario, 0))
                              FROM asesoria a
                              WHERE a.id_profesional    = p.id_profesional
                                AND a.fin_asesoria IS NOT NULL
                                AND EXTRACT(MONTH FROM a.fin_asesoria) = 3
                                AND EXTRACT(YEAR FROM a.fin_asesoria) = EXTRACT(YEAR FROM SYSDATE) - 1
                       ),
                       0
                    ) < 1000000
                THEN 1.10
                ELSE 1.15
            END
        )
WHERE EXISTS (
    SELECT 1
    FROM asesoria a
    WHERE a.id_profesional  = p.id_profesional
      AND a.fin_asesoria IS NOT NULL
      AND EXTRACT(MONTH FROM a.fin_asesoria) = 3
      AND EXTRACT(YEAR FROM a.fin_asesoria) = EXTRACT(YEAR FROM SYSDATE) - 1
);

COMMIT;