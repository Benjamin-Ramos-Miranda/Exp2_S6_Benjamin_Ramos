/* ============================================================
   CASO 1 - Reportería de Asesorías Banca y Retail
   Esquema PRY2205_S6
   ============================================================ */

PROMPT =========================================;
PROMPT CASO 1 - Reporte Banca y Retail;
PROMPT =========================================;

SELECT
    p.ID_PROFESIONAL                                        AS ID_PROFESIONAL,
    p.APPATERNO || ' ' || p.APMATERNO || ' ' || p.NOMBRE    AS NOMBRE_COMPLETO,
    
    -- Cantidad de asesorías en Banca (sector 3)
    SUM(
        CASE 
            WHEN s.COD_SECTOR = 3 THEN 1 
            ELSE 0 
        END
    )                                                       AS CANT_BANCA,

    -- Monto total de honorarios en Banca (redondeado)
    ROUND(
        SUM(
            CASE 
                WHEN s.COD_SECTOR = 3 THEN NVL(a.HONORARIO, 0)
                ELSE 0
            END
        )
    )                                                       AS MONTO_BANCA,

    -- Cantidad de asesorías en Retail (sector 4)
    SUM(
        CASE 
            WHEN s.COD_SECTOR = 4 THEN 1 
            ELSE 0 
        END
    )                                                       AS CANT_RETAIL,

    -- Monto total de honorarios en Retail (redondeado)
    ROUND(
        SUM(
            CASE 
                WHEN s.COD_SECTOR = 4 THEN NVL(a.HONORARIO, 0)
                ELSE 0
            END
        )
    )                                                       AS MONTO_RETAIL,

    -- Totales (Banca + Retail)
    SUM(
        CASE 
            WHEN s.COD_SECTOR IN (3, 4) THEN 1 
            ELSE 0 
        END
    )                                                       AS TOTAL_ASESORIAS,

    ROUND(SUM(NVL(a.HONORARIO, 0)))                         AS TOTAL_HONORARIOS

FROM
    PROFESIONAL p
    JOIN ASESORIA a ON a.ID_PROFESIONAL = p.ID_PROFESIONAL
    JOIN EMPRESA  e ON e.COD_EMPRESA    = a.COD_EMPRESA
    JOIN SECTOR   s ON s.COD_SECTOR     = e.COD_SECTOR

WHERE
    -- Solo asesorías en sectores Banca (3) o Retail (4)
    s.COD_SECTOR IN (3, 4)
    AND p.ID_PROFESIONAL IN (

        /* SUBCONSULTA con OPERADOR SET (INTERSECT)
           Profesionales que tienen al menos 1 asesoría en Banca Y otra en Retail
        */

        SELECT DISTINCT a1.ID_PROFESIONAL
        FROM   ASESORIA a1
               JOIN EMPRESA e1 ON e1.COD_EMPRESA = a1.COD_EMPRESA
        WHERE  e1.COD_SECTOR = 3      -- Banca

        INTERSECT

        SELECT DISTINCT a2.ID_PROFESIONAL
        FROM   ASESORIA a2
               JOIN EMPRESA e2 ON e2.COD_EMPRESA = a2.COD_EMPRESA
        WHERE  e2.COD_SECTOR = 4      -- Retail
    )

GROUP BY
    p.ID_PROFESIONAL,
    p.APPATERNO,
    p.APMATERNO,
    p.NOMBRE

ORDER BY
    ID_PROFESIONAL;
/* ============================================================
   CASO 2 - Resumen de Honorarios (Abril año pasado)
   Creación de tabla REPORTE_MES
   ============================================================ */

PROMPT =========================================;
PROMPT CASO 2 - Resumen de Honorarios Abril año pasado;
PROMPT =========================================;

-- (Opcional) Borrar tabla si ya existía, para poder recrearla
BEGIN
   EXECUTE IMMEDIATE 'DROP TABLE REPORTE_MES PURGE';
EXCEPTION
   WHEN OTHERS THEN
      NULL; -- si no existe la tabla, ignorar error
END;
/

-- Crear la tabla REPORTE_MES con los datos del período
CREATE TABLE REPORTE_MES AS
SELECT
    p.ID_PROFESIONAL                                        AS ID_PROFESIONAL,
    p.APPATERNO || ' ' || p.APMATERNO || ' ' || p.NOMBRE    AS NOMBRE_COMPLETO,
    pr.NOMBRE_PROFESION                                     AS NOMBRE_PROFESION,
    c.NOM_COMUNA                                            AS COMUNA_RESIDENCIA,

    COUNT(*)                                                AS CANT_ASESORIAS,
    ROUND(SUM(NVL(a.HONORARIO, 0)))                         AS MONTO_TOTAL_HONORARIOS,
    ROUND(AVG(NVL(a.HONORARIO, 0)))                         AS HONORARIO_PROMEDIO,
    ROUND(MIN(NVL(a.HONORARIO, 0)))                         AS HONORARIO_MINIMO,
    ROUND(MAX(NVL(a.HONORARIO, 0)))                         AS HONORARIO_MAXIMO

FROM
    PROFESIONAL p
    JOIN ASESORIA  a ON a.ID_PROFESIONAL = p.ID_PROFESIONAL
    JOIN PROFESION pr ON pr.COD_PROFESION = p.COD_PROFESION
    JOIN COMUNA   c ON c.COD_COMUNA      = p.COD_COMUNA

WHERE
    a.FIN_ASESORIA >= ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -9)  -- 1 abril año pasado
    AND a.FIN_ASESORIA <  ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), -8)  -- 1 mayo año pasado

GROUP BY
    p.ID_PROFESIONAL,
    p.APPATERNO,
    p.APMATERNO,
    p.NOMBRE,
    pr.NOMBRE_PROFESION,
    c.NOM_COMUNA

ORDER BY
    ID_PROFESIONAL;

-- (Opcional) Ver el contenido del reporte recién creado
PROMPT ----- CONTENIDO DE REPORTE_MES -----;

SELECT
    ID_PROFESIONAL,
    NOMBRE_COMPLETO,
    NOMBRE_PROFESION,
    COMUNA_RESIDENCIA,
    CANT_ASESORIAS,
    MONTO_TOTAL_HONORARIOS,
    HONORARIO_PROMEDIO,
    HONORARIO_MINIMO,
    HONORARIO_MAXIMO
FROM
    REPORTE_MES
ORDER BY
    ID_PROFESIONAL;

/* ============================================================
   CASO 3 - Modificación de Sueldos según Honorarios Marzo año pasado
   ============================================================ */

PROMPT =========================================;
PROMPT CASO 3 - Modificación de Sueldos;
PROMPT =========================================;

PROMPT ----- REPORTE ANTES DEL UPDATE -----;

SELECT
    p.ID_PROFESIONAL                                          AS ID_PROFESIONAL,
    p.APPATERNO || ' ' || p.APMATERNO || ' ' || p.NOMBRE      AS NOMBRE_COMPLETO,
    t.TOTAL_HONORARIOS                                        AS TOTAL_HONORARIOS_MARZO,
    p.SUELDO                                                  AS SUELDO_ANTES
FROM
    PROFESIONAL p
    JOIN (
        SELECT
            a.ID_PROFESIONAL,
            SUM(NVL(a.HONORARIO, 0)) AS TOTAL_HONORARIOS
        FROM
            ASESORIA a
        WHERE
            a.FIN_ASESORIA >= ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -10)  -- 1 marzo año pasado
            AND a.FIN_ASESORIA <  ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -9)  -- 1 abril año pasado
        GROUP BY
            a.ID_PROFESIONAL
    ) t ON t.ID_PROFESIONAL = p.ID_PROFESIONAL
ORDER BY
    p.ID_PROFESIONAL;


PROMPT ----- APLICANDO UPDATE DE SUELDOS -----;

UPDATE (
    SELECT
        p.SUELDO                       AS SUELDO_ACTUAL,
        t.TOTAL_HONORARIOS             AS TOTAL_HONORARIOS
    FROM
        PROFESIONAL p
        JOIN (
            SELECT
                a.ID_PROFESIONAL,
                SUM(NVL(a.HONORARIO, 0)) AS TOTAL_HONORARIOS
            FROM
                ASESORIA a
            WHERE
                a.FIN_ASESORIA >= ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -10)  -- 1 marzo año pasado
                AND a.FIN_ASESORIA <  ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -9)  -- 1 abril año pasado
            GROUP BY
                a.ID_PROFESIONAL
        ) t ON t.ID_PROFESIONAL = p.ID_PROFESIONAL
) x
SET x.SUELDO_ACTUAL =
    ROUND(
        x.SUELDO_ACTUAL *
        CASE
            WHEN x.TOTAL_HONORARIOS < 1000000 THEN 1.10
            ELSE 1.15
        END
    );

COMMIT;


PROMPT ----- REPORTE DESPUÉS DEL UPDATE -----;

SELECT
    p.ID_PROFESIONAL                                          AS ID_PROFESIONAL,
    p.APPATERNO || ' ' || p.APMATERNO || ' ' || p.NOMBRE      AS NOMBRE_COMPLETO,
    t.TOTAL_HONORARIOS                                        AS TOTAL_HONORARIOS_MARZO,
    p.SUELDO                                                  AS SUELDO_DESPUES
FROM
    PROFESIONAL p
    JOIN (
        SELECT
            a.ID_PROFESIONAL,
            SUM(NVL(a.HONORARIO, 0)) AS TOTAL_HONORARIOS
        FROM
            ASESORIA a
        WHERE
            a.FIN_ASESORIA >= ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -10)  -- 1 marzo año pasado
            AND a.FIN_ASESORIA <  ADD_MONTHS(TRUNC(SYSDATE,'YYYY'), -9)  -- 1 abril año pasado
        GROUP BY
            a.ID_PROFESIONAL
    ) t ON t.ID_PROFESIONAL = p.ID_PROFESIONAL
ORDER BY
    p.ID_PROFESIONAL;
