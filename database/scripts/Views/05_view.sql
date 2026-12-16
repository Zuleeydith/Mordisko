-- VW05 - Reporte de caja 
-- mostrar un resumen de las operaciones de cada caja 
CREATE OR REPLACE VIEW public.vw_reporte_caja AS
SELECT
    c.id_caja,
    c.fecha_apertura,
    c.fecha_cierre,
    c.estado AS estado_caja,
    c.monto_inicial,
    c.monto_final,

    COALESCE(rd.cantidad_pedidos, 0)
        AS cantidad_pedidos,

    COALESCE(rd.total_efectivo, 0)
        AS total_efectivo,

    COALESCE(rd.total_yappy, 0)
        AS total_yappy,

    COALESCE(rd.total_ventas, 0)
        AS total_ventas,

    COALESCE(
        public.fn_pedidos_pendientes(c.id_caja),
        0
    ) AS pedidos_pendientes

FROM public.caja c

LEFT JOIN public.reporte_diario rd
    ON rd.id_caja = c.id_caja;
