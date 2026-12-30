-- ============================================================================
-- 002_grant_table_privileges.sql
-- Permisos de tabla (GRANT) bajo principio de mínimo privilegio.
-- Las políticas RLS de 001_initial_schema.sql siguen filtrando cada fila.
-- ============================================================================

-- Rol anon: lectura solo de tablas geográficas (RLS filtra a active = true)
-- pets, reports, shelters, profiles y rate_limits siguen 100% bloqueadas para anon
GRANT SELECT ON public.provinces TO anon;
GRANT SELECT ON public.localities TO anon;

-- Rol authenticated (admin y shelter): permisos de tabla filtrados por RLS
-- rate_limits queda sin permisos aquí (uso exclusivo del backend con service_role)
GRANT SELECT, INSERT, UPDATE, DELETE ON public.provinces TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.localities TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.profiles TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.shelters TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.pets TO authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.reports TO authenticated;