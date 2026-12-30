# Reglas del Proyecto para Agentes IA (Adopciones Catamarca)

## Alcance y Fuente de Verdad

- Lee `docs/PRD.md` antes de proponer cambios de arquitectura, datos o negocio.
- Implementa estrictamente UNA Historia de Usuario (HU) por rama y sesión. No modifiques archivos ni módulos fuera del alcance de la HU activa.
- No implementes ni modifiques módulos de protectoras (`HU-10`, `HU-11`, `HU-13`, `HU-14`) sin confirmación explícita del desarrollador tras el relevamiento `[DISCOVERY]` en Santa María.

## Stack, Escalabilidad y Código Limpio

- **Stack:** Next.js (App Router), TypeScript estricto, Tailwind CSS, Supabase (PostgreSQL, Storage, Auth) y Vercel. Costo estricto: `$0/mes` para piloto y despliegue provincial.
- **Arquitectura modular por capas:** Separa responsabilidades de forma clara usando carpetas en la raíz junto a `app/` (`components/` para UI, `services/` o `lib/` para lógica de negocio y clientes de datos, `schemas/` para validaciones y `types/` para tipos TypeScript). No crees una carpeta `src/` paralela ni mezcles consultas directas de base de datos dentro de componentes visuales.
- **Legibilidad y mantenimiento:** Tipado estricto (prohibido usar `any`), funciones y componentes pequeños con responsabilidad única, nombres claros y descriptivos, diseño *Mobile-First* (375px), estados explícitos de carga/vacío/error y cero lógica duplicada.
- **Cero valores fijos que bloqueen escalar:** No hardcodees nombres de provincias, localidades ni listas de protectoras; lee siempre desde `provinces`, `localities` y `shelters`.
- **Comentarios con criterio:** Escribe código autoexplicativo; añade comentarios breves únicamente para explicar el *por qué* de una decisión técnica o regla de negocio no obvia.
- **Idioma de UI:** Español rioplatense claro, usando "publicación" de forma consistente.

## Acciones Prohibidas Sin Confirmación Humana Explícita

- Ejecutar comandos destructivos (`rm -rf`, `git reset --hard`, `DROP TABLE`, `TRUNCATE`, borrados masivos).
- Crear, leer, modificar o subir archivos `.env` o secretos/credenciales (`SUPABASE_SERVICE_ROLE_KEY`, `RESEND_API_KEY`, `TURNSTILE_SECRET_KEY`).
- Alterar configuraciones de despliegue, Vercel, CI/CD, DNS o infraestructura en producción.
- Relajar políticas de permisos o RLS para esquivar un error (corrige en su lugar la consulta, vista o ruta de servidor).
- Instalar librerías o paquetes nuevos sin listarlos primero, justificar su necesidad y confirmar que existen y se mantienen activos.
- Aplicar migraciones SQL destructivas sin plan de respaldo o rollback documentado.

## Frenos de Seguridad, Datos y Privacidad

- **Lectura pública:** Consulta siempre la vista `public.public_pets` para el catálogo público; nunca expongas `whatsapp_number` ni `magic_token_hash` en el HTML inicial ni en respuestas públicas.
- **Escritura pública:** Toda creación de mascota (`HU-05`), edición/renovación por Magic Link (`HU-06`) y reporte (`HU-08`) debe pasar por Route Handlers o Server Actions en Next.js validando Turnstile, Rate Limiting, Zod y estado permitido.
- **Emails no bloqueantes:** Cualquier envío vía Resend debe ejecutarse dentro de un `try/catch` que registre errores en logs del servidor sin impedir el guardado en Supabase.
- **Storage limpio:** Al rechazar en `/admin` o reemplazar una foto en `HU-06`, elimina automáticamente la imagen anterior en el bucket `pet-images` (y haz rollback de la imagen nueva si falla el `UPDATE` en BD).

## Verificación y Entrega

1. Antes de escribir código en tareas estructurales, presenta brevemente el plan de archivos a crear/modificar y espera confirmación.
2. Ejecuta `npm run lint` y `npm run build` sin errores ni advertencias de tipado.
3. Incluye la verificación acorde a escala MVP: prueba automatizada o verificación técnica reproducible en lógica crítica/seguridad (RLS, vistas seguras, Magic Link, validaciones) y checklist de escenarios Gherkin en UI/setup.
4. Resume claramente: lista de archivos creados/editados, qué escenarios Gherkin de la HU activa quedaron cubiertos, cómo probarlo paso a paso y cualquier riesgo o supuesto detectado.
