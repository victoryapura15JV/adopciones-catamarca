# Plan Maestro y PRD (v2.3): Adopción y Rescate de Mascotas — Catamarca

- **Escala del proyecto:** MVP / Portafolio profesional (LinkedIn)
- **Estado actual:** Compuerta 2 Aprobada — Inicio de Compuerta 3 (`HU-01` en progreso + `AGENTS.md` + `docs/PRD.md`) y relevamiento `[DISCOVERY]` en Santa María en paralelo
- **Última actualización:** 2026-12-29

Documento consolidado de planificación, arquitectura, reglas de negocio, máquina de estados, seguridad (RBAC + RLS), escalabilidad, calidad, requisitos y backlog ágil para la plataforma web **multi-localidad (preparada para escalar de Santa María -> toda Catamarca -> toda Argentina sin reescribir tablas ni URLs)** de adopción y asistencia ante mascotas en situación de calle.

Diseñado con estándares profesionales de ingeniería de software, **costo operativo $0/mes** para el piloto y la provincia de Catamarca, y orientado a despliegue real en producción.

---

## 1. Visión, Evidencia y Principios del Proyecto

- **Objetivo:** Facilitar la adopción responsable de mascotas y agilizar el contacto inmediato con protectoras locales ante animales en situación de calle, iniciando con un piloto real en **Santa María**, escalando luego a **toda la provincia de Catamarca** (San Fernando del Valle de Catamarca, Belén, Andalgalá, Tinogasta, etc.) y dejando la base de datos lista para una eventual expansión nacional.
- **Cero inicio de sesión para el público general:** Cualquier vecino puede explorar mascotas, contactar por WhatsApp, publicar una mascota en adopción, reportar una publicación o pedir ayuda por un animal en la calle sin crear cuenta.
- **Roles claros (RBAC):** Solo existen cuentas con login para el **Administrador (`admin`)** y las **Protectoras verificadas (`shelter`)**, con registro público cerrado (`Sign-ups disabled`) y altas gestionadas únicamente por el administrador.
- **Control estricto de calidad:** Ninguna publicación de adopción se hace visible sin aprobación explícita del administrador desde `/admin`.
- **Infraestructura $0/mes:** Arquitectura *serverless* distribuida en capas gratuitas permanentes sin tarjeta de crédito para la etapa provincial.

### Evidencia Validada vs. Suposiciones por Confirmar (`[DISCOVERY]`)

- **Evidencia validada / Restricciones confirmadas:**
  - Piloto inicial en **Santa María, Catamarca** (más de una protectora local identificada con contacto disponible) y posterior expansión a Catamarca Capital y el resto de la provincia.
  - Presupuesto estricto **$0/mes** sin tarjeta de crédito para MVP y despliegue provincial.
  - Los usuarios públicos no deben registrarse; el *Magic Link* se resguarda mejor ofreciéndoles enviárselo a su propio WhatsApp.
- **Suposiciones por confirmar durante `[DISCOVERY]` (antes de programar `HU-10`, `HU-11`, `HU-13` y `HU-14`):**
  - Si las protectoras de Santa María usan un único WhatsApp o dos distintos (adopciones vs. urgencias de calle).
  - Qué datos médicos/de convivencia ahorran más preguntas repetidas (castración, vacunas, convivencia con niños/otros animales).
  - Si necesitan el campo "¿Podés retener al animal?" y contactos de veterinarias de guardia en emergencias nocturnas.
  - Si desean publicar directo o prefieren revisión en `/admin` cuando se active `HU-13`.

---

## 2. Stack Tecnológico y Arquitectura ($0/mes)

| Capa / Función | Tecnología / Servicio | Costo | Notas clave |
| :--- | :--- | :---: | :--- |
| **Frontend + Backend** | **Next.js (App Router) + TypeScript + Tailwind CSS** | **$0** | Tipado estricto, arquitectura modular por capas (UI, servicios/negocio, datos), diseño *Mobile-First* liviano, paginación, SEO y Open Graph dinámico. |
| **Hosting y CI/CD** | **Vercel (Hobby)** | **$0** | Despliegue automático desde GitHub con HTTPS incluido (obligatorio para GPS) y logs de servidor. |
| **Base de Datos y Fotos** | **Supabase (PostgreSQL + Storage)** | **$0** | 500 MB DB + 1 GB Storage. Fotos comprimidas a WebP (~150 KB) sin metadatos EXIF. Esquema normalizado `provinces` -> `localities`. |
| **Auth y Roles (RBAC)** | **Supabase Auth** | **$0** | Registro público deshabilitado (`Sign-ups disabled`). Cuentas exclusivamente para `admin` y `shelter` (creadas/invitadas desde `/admin`). |
| **Notificaciones Admin** | **Resend (Email)** | **$0** | Hasta 3.000 correos/mes. Envío **no bloqueante** (si falla, el dato igual se guarda y se registra en logs). Solo enlace informativo a `/admin`. |
| **Anti-Bots** | **Cloudflare Turnstile** | **$0** | CAPTCHA invisible validado obligatoriamente en el backend de Next.js. |
| **Rate Limiting** | **Supabase (`rate_limits`)** o **Upstash Redis** | **$0** | Máx. 1 envío cada 20-30 s y tope diario de 15-20 envíos por hash de IP para usuarios anónimos (cuentas `shelter` exentas). |
| **Mapas (Respaldo GPS)** | **Leaflet + OpenStreetMap** | **$0** | Se muestra si falla o se rechaza el GPS, centrado dinámicamente en la localidad activa. |
| **Automatización / Cron** | **GitHub Actions** | **$0** | Evita pausa de Supabase (7 días), expira publicaciones a los 20 días y limpia imágenes obsoletas tras 3 días. |

---

## 3. Reglas de Negocio, Escalabilidad, Máquina de Estados y Seguridad

### A. Arquitectura Multi-Localidad y Escalabilidad Geográfica (Opción A)

- El esquema separa **`provinces`** (con `Catamarca` cargada y activa por defecto) y **`localities`** (vinculada por `province_id`, con unicidad compuesta `UNIQUE (province_id, slug)` y `UNIQUE (province_id, name)`), evitando colisiones futuras entre ciudades con el mismo nombre en distintas provincias de Argentina (ej. *Santa Rosa*, *San Martín*, *Concepción*).
- **Comportamiento adaptativo en el MVP:** El piloto inicia con **Catamarca** y **Santa María** activas por defecto. Mientras exista una sola provincia y una sola localidad activa, la UI muestra "Santa María" como etiqueta fija; al activar más localidades desde `/admin`, aparece automáticamente el selector de localidad (y en una fase nacional futura, el filtro en cascada Provincia -> Localidad).
- **Hoja de ruta de escalabilidad (sin sobre-ingeniería en MVP):**
  - **Fase 1 (Piloto Santa María) y Fase 2 (Toda Catamarca):** 100% cubiertas a `$0/mes` con la arquitectura actual.
  - **Fase 3 (Expansión nacional a Argentina — fuera de MVP):** Requerirá sumar un rol de moderador regional por provincia/localidad (para evitar cuello de botella humano en `/admin`), migrar imágenes a almacenamiento sin costo de salida (ej. Cloudflare R2) y evaluar financiamiento/sponsors revisando `W-03`.

### B. Máquina de Estados Formal (`pets.status`)

| Estado actual | Evento / Acción | Actor autorizado | Nuevo estado | Efectos obligatorios en BD / Storage / Email |
| :--- | :--- | :--- | :--- | :--- |
| *(nuevo)* | Enviar formulario público o de protectora | `anon` (vía API Next.js) o `shelter` | `pending` | Comprime foto WebP sin EXIF, guarda `magic_token_hash` (si es particular) y envía email no bloqueante a `admin`. |
| `pending` | Aprobar publicación en `/admin` | `admin` | `approved` | Registra `approved_at = now()`, `expires_at = now() + 20 days`. Visible en `public_pets`. |
| `pending` | Rechazar publicación en `/admin` | `admin` | `rejected` | **Elimina inmediatamente la imagen en Storage** (`image_path = null`, `image_cleaned_at = now()`). |
| `approved` | Marcar como adoptada | Autor (Magic Link), `shelter` dueña o `admin` | `adopted` | Registra `adopted_at = now()`. Desaparece de inmediato del catálogo; cron limpia foto a los +3 días. |
| `approved` | Editar datos o cambiar foto | Autor (Magic Link) o `shelter` dueña | `pending` | Aviso previo al usuario; vuelve a moderación; si cambió la foto, **elimina automáticamente la imagen anterior en Storage** una vez guardada la nueva. Email no bloqueante a `admin`. |
| `approved` | Acumular 2 reportes de IPs distintas | Sistema (vía API `/api/reports`) | `flagged` | Se oculta del catálogo (`public_pets`) y envía alerta no bloqueante por email a `admin`. |
| `approved` | Cumplir 20 días (`now() > expires_at`) | Cron diario (GitHub Actions) | `expired` | Sale del catálogo; habilita renovación en Magic Link / panel durante ventana de 3 días con consejos de foto. |
| `flagged` | Restaurar publicación tras revisión | `admin` | `approved` | Marca reportes asociados como resueltos (`resolved = true`) y vuelve a ser visible en el catálogo. |
| `flagged` | Confirmar rechazo tras revisión | `admin` | `rejected` | Marca reportes como resueltos y **elimina inmediatamente la imagen en Storage**. |
| `expired` | Renovar dentro de los 3 días **sin** cambiar texto/foto | Autor (Magic Link) o `shelter` dueña | `approved` | Extiende `approved_at = now()`, `expires_at = now() + 20 days` sin re-moderación. |
| `expired` | Renovar dentro de los 3 días **cambiando** texto/foto | Autor (Magic Link) o `shelter` dueña | `pending` | Si cambió foto, **elimina automáticamente la foto anterior** tras guardar la nueva; vuelve a `/admin`. |
| `expired` / `adopted` | Superar 3 días sin renovar o tras adopción | Cron diario (GitHub Actions) | *(mantiene estado)* | **Borra la imagen de Supabase Storage** (`image_path = null`, `image_cleaned_at = now()`). |

### C. Prioridad Equilibrada en Portada

- Cuando existan publicaciones `approved` de cuentas `shelter` en la localidad activa, la portada muestra arriba la franja **"Destacados de Protectoras"** (3 a 4 mascotas en rotación) y habilita el filtro rápido **"Solo protectoras"** más la insignia *"Protectora verificada"*.
- **Comportamiento en el MVP mientras `HU-13` esté en `Should have`:** Si no existen publicaciones de protectoras activas en la localidad, tanto la franja de destacados como el filtro "Solo protectoras" **se ocultan automáticamente** para evitar bloques vacíos o rotos.

### D. Funcionamiento del Magic Link (Solo particulares sin login)

- URL privada y única (`/gestionar/[token]`) generada en el backend; en Supabase se guarda únicamente su *hash* SHA-256 (`magic_token_hash`).
- En la confirmación (*"Tu publicación está en revisión"*), se ofrecen **"Copiar enlace"** y el botón principal **"Guardármelo en mi WhatsApp"** (`wa.me` con texto descriptivo explicando para qué sirve el enlace y por qué guardarlo).
- Al editar y subir una foto nueva, el backend sube la nueva imagen, actualiza el registro en `pets` y **elimina automáticamente la foto anterior de Storage** (si falla la actualización en BD, borra la foto nueva recién subida para no dejar huérfanos).

### E. Políticas RLS (*Row Level Security*) y Protección de Datos (Blindadas)

- **Rol `anon` (público — Cero acceso directo a tablas sensibles):**
  - `pets`: **Sin `SELECT`, `INSERT`, `UPDATE` ni `DELETE` directos.** La lectura pública se realiza exclusivamente mediante la vista segura **`public.public_pets`** (que solo expone filas `approved` y **omite** `whatsapp_number` y `magic_token_hash`). El contacto WhatsApp se obtiene on-demand desde `/api/pets/[id]/contact` y toda publicación pública (`INSERT`) ingresa obligatoriamente por `/api/pets` (Next.js con `service_role` tras validar Turnstile, Rate Limit por IP, Zod y WebP).
  - `provinces` / `localities`: Solo `SELECT` de registros con `active = true`.
  - `shelters` / `reports` / `rate_limits` / `profiles`: Sin acceso público directo para `anon` (urgencias de calle opera vía backend con `service_role` para Round-Robin atómico).
- **Rol `shelter` (protectoras verificadas):**
  - `pets`: Puede hacer `SELECT` e `INSERT` (forzado a `status = 'pending'`) únicamente sobre filas con su propio `shelter_id`. Las actualizaciones de estado (`adopted`, edición a `pending`) pasan por políticas RLS y endpoints validados que **impiden auto-aprobarse**.
- **Rol `admin` (administrador):**
  - Acceso total sobre `provinces`, `localities`, `profiles`, `shelters`, `pets` y `reports` validado por función `public.is_admin()`.

### F. Flujo de Urgencia: Mascota en Situación de Calle

- **Sin cola de aprobación:** No pasa por `/admin` ni entra al feed público.
- **Datos:** Especie (Perro/Gato), Tamaño obligatorio solo si es Perro (`Pequeño`, `Mediano`, `Grande`), Estado del animal, GPS automático (enlace Google Maps) con respaldo de mini-mapa Leaflet + OSM centrado en la localidad activa, y campo corto opcional de **"Referencia del lugar"**.
- **Reparto:** Rotación equilibrada (*Round-Robin*) entre protectoras activas de la localidad seleccionada, mostrando debajo las demás protectoras activas como respaldo inmediato.

---

## 4. Organización Profesional, Estándar de Calidad y Gobierno de Agentes IA

- **Fuente Única de Verdad (`docs/PRD.md`):** Centraliza visión, evidencia/suposiciones, arquitectura, escalabilidad, máquina de estados, RF/RNF y backlog.
- **Tablero Trello:** Tarjetas accionables (`[DISCOVERY]` y `HU-01` a `HU-18`), marcando `HU-01` y `HU-16` como *Tech Enablers* (Habilitadores Técnicos). Todas las HU de usuario se redactan en lenguaje natural (`Como... quiero... para...`) y todos los Criterios de Aceptación en **Gherkin**.
- **Marco de Calidad (`arquitecto-proyectos-calidad`):** 6 Pilares + 4 Compuertas con Criterios de Salida y semáforo rojo/amarillo.
- **Gobierno de Antigravity (`AGENTS.md`):** Ubicado en la raíz del repo; impone 1 HU por rama, lectura de `docs/PRD.md`, arquitectura modular y código limpio, prohibición de comandos destructivos, edición de `.env` o relajación de RLS sin confirmación humana explícita, y `npm run build` limpio antes de entregar.
- **Definición de Terminado (DoD) por HU (Escala MVP):**
  - [ ] Cumple todos los escenarios Gherkin de la tarjeta.
  - [ ] Verificación técnica acorde a escala: prueba automatizada o verificación reproducible en lógica crítica/seguridad (RLS, vistas seguras, Magic Link, validaciones) y prueba manual trazada a Gherkin en UI/setup.
  - [ ] Código limpio, tipado y modular (sin funciones monolíticas, lógica duplicada ni acoplamiento innecesario).
  - [ ] Probada en vista móvil (375px) y escritorio sin errores visuales ni en consola.
  - [ ] Validaciones en backend, permisos/RLS intactos y estados de carga/error presentes.
  - [ ] Compila limpio (`npm run build` y ESLint sin errores) e integrada vía commit/PR limpio verificado en Vercel.

---

## 5. Requisitos del Sistema (Actualizados)

### Requisitos Funcionales (RF)

- **RF-01 (Catálogo público paginado y destacados):** Tarjetas ampliables de mascotas `approved` filtradas por localidad con paginación (12 por página), franja superior rotativa **"Destacados de Protectoras"** (oculta automáticamente si no hay protectoras con publicaciones activas) y catálogo cronológico debajo.
- **RF-02 (Detalle y contacto seguro):** Vista ampliada con datos completos, insignia de *"Protectora verificada"* si corresponde, contacto WhatsApp vía endpoint seguro (número nunca en HTML ni en `public_pets`), botón "Compartir" y "Reportar publicación".
- **RF-03 (Publicación sin login y aviso de privacidad):** Formulario público con foto WebP sin EXIF, datos, localidad, WhatsApp, checkbox obligatorio de consentimiento y enlace directo a la página `/privacidad` (incluida en el MVP).
- **RF-04 (Gestión sin cuenta - Magic Link):** Enlace secreto único con botón **"Guardármelo en mi WhatsApp"** para consultar estado, marcar como "Adoptada", editar (borrando foto anterior de Storage si sube una nueva y volviendo a `pending`) o renovar tras vencimiento.
- **RF-05 (Moderación y panel `/admin`):** Aprobación exclusiva en `/admin`, resolución de publicaciones `flagged` (restaurar o rechazar), borrado inmediato de imagen al rechazar, emails informativos no bloqueantes vía Resend, y gestión de provincias/localidades y cuentas `shelter`.
- **RF-06 (Ciclo de vida 20 + 3 días):** Expiración a los 20 días desde `approved_at`, ventana de 3 días para renovar con consejos de foto y limpieza automática de imágenes en Storage.
- **RF-07 (Reportes comunitarios):** 2 reportes de IPs distintas pasan la publicación a `flagged` y notifican al admin (envío no bloqueante).
- **RF-08 (Flujo de urgencia en calle):** Formulario inmediato con especie, tamaño condicional (perros), estado, GPS/mapa Leaflet y referencia opcional del lugar.
- **RF-09 (Reparto entre protectoras):** Rotación equilibrada (*Round-Robin*) por localidad con respaldo visible.
- **RF-10 (Filtros inteligentes):** Filtrar por localidad (desplegable solo si hay >=2 activas), especie, tamaño, barrio y opción rápida **"Solo protectoras"** (visible solo cuando existan publicaciones de protectoras activas).
- **RF-11 (Panel de Protectoras — Rol `shelter`):** Panel autenticado exclusivo para protectoras invitadas (`Should have`).

### Requisitos No Funcionales (RNF)

- **RNF-01 (Seguridad anti-bots y anti-ráfagas):** Cloudflare Turnstile + Rate Limiting por hash de IP en backend + validación de formato/peso (máx. 5 MB).
- **RNF-02 (Privacidad de imágenes y datos):** WebP sin EXIF en cliente + validación backend + página `/privacidad` obligatoria desde el MVP.
- **RNF-03 (Costo, escalabilidad y disponibilidad):** Arquitectura $0/mes multi-provincia/multi-localidad con *cron* en GitHub Actions y borrado estricto de fotos huérfanas/obsoletas.
- **RNF-04 (Rendimiento, observabilidad y difusión):** *Mobile-First* paginado, accesible, logs de servidor + manejo global de errores + Open Graph dinámico.
- **RNF-05 (Seguridad RBAC, Vista Segura y RLS):** Auth cerrado (`Sign-ups disabled`), RLS estricta por rol (`admin`, `shelter`), cero acceso directo de `anon` a `pets` (lectura solo vía vista `public_pets` y escritura solo vía API backend).

---

## 6. Tarjetas Completas para Trello (MoSCoW + Gherkin)

### TARJETA DE DESCUBRIMIENTO (Ejecutar en paralelo antes de programar pantallas de protectoras)

#### `[DISCOVERY]` Relevamiento de problemas y flujo con protectoras locales
- **Etiquetas:** `Must have`, `UX`
- **Épica:** E-00 — Descubrimiento de Producto | **Trazabilidad:** RF-08, RF-09, RF-11
- **Descripción:** Contactar a las protectoras de Santa María (y luego Catamarca Capital) para escuchar sus problemas reales al difundir adopciones y recibir avisos de calle, validando qué datos necesitan antes de programar sus pantallas.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Entrevistas realizadas):** Dado que se cuenta con el contacto de las protectoras locales, cuando se realiza el relevamiento con las preguntas abiertas y operativas, entonces se documentan en comentarios sus dolores principales separando evidencia validada de suposiciones.
  - [ ] **Escenario 2 (Ajuste controlado al Backlog):** Dado que surgen hallazgos o pedidos nuevos, cuando se evalúan contra el PRD, entonces cada cambio se clasifica con MoSCoW sin romper la salida del MVP.

---

### MUST HAVE (Imprescindibles para el MVP)

#### HU-01 `[Tech Enabler]` — Setup inicial, base de datos multi-localidad, vista segura y políticas RLS
- **Etiquetas:** `Must have`, `Backend`, `DevOps`, `Tech Enabler`
- **Épica:** E-01 — Infraestructura, Seguridad y Calidad | **Trazabilidad:** RNF-03, RNF-05
- **Historia de Usuario:** Como desarrollador, quiero configurar el proyecto base, el archivo `AGENTS.md`, el esquema multi-provincia/multi-localidad con roles, la vista pública segura, las políticas RLS blindadas y el despliegue continuo, para tener una base segura y escalable a $0/mes desde el inicio.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Build limpio y reglas IA):** Dado que el repositorio está inicializado con Next.js (App Router), TypeScript estricto, Tailwind CSS, `docs/PRD.md` y `AGENTS.md`, cuando se ejecuta `npm run build`, entonces la compilación termina sin errores.
  - [ ] **Escenario 2 (Despliegue continuo):** Dado que GitHub está conectado a Vercel con variables de entorno separadas, cuando se sube un cambio a la rama principal, entonces la web se despliega automáticamente con HTTPS activo.
  - [ ] **Escenario 3 (Esquema escalable, índices y Storage):** Dado que se ejecutó el script SQL en Supabase, cuando se inspecciona el esquema, entonces existen `provinces` (Catamarca activa), `localities` (Santa María activa con unicidad por provincia), `profiles`, `shelters`, `pets`, `reports`, `rate_limits`, la vista `public_pets`, los índices clave y el bucket de imágenes `pet-images`.
  - [ ] **Escenario 4 (Auth cerrado con roles):** Dado que el registro público está deshabilitado (`Sign-ups disabled`) en Supabase Auth, cuando un tercero intenta registrarse, entonces el sistema lo rechaza y solo permite iniciar sesión a cuentas creadas por el administrador con rol `admin` o `shelter`.
  - [ ] **Escenario 5 (RLS blindada y vista segura):** Dado que se ejecutan consultas desde el navegador con `anon key`, cuando intenta leer o escribir en `pets`, entonces el acceso directo queda bloqueado (`SELECT`/`INSERT`/`UPDATE`/`DELETE` denegados), mientras que `public_pets` devuelve únicamente publicaciones `approved` sin `whatsapp_number` ni `magic_token_hash`; `shelter` solo ve/gestiona sus propias publicaciones sin poder auto-aprobarse y `admin` tiene control total.

#### HU-02 — Visualizar catálogo público paginado y Destacados de Protectoras
- **Etiquetas:** `Must have`, `Frontend`, `UX`
- **Épica:** E-02 — Catálogo Público y Difusión | **Trazabilidad:** RF-01, RNF-04
- **Historia de Usuario:** Como visitante que busca adoptar, quiero ver en la portada las mascotas destacadas de protectoras (cuando existan) y el listado paginado de animales disponibles en mi localidad sin necesidad de registrarme, para encontrar rápido una mascota incluso con datos móviles lentos.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Acceso público seguro):** Dado que un visitante ingresa a la portada sin iniciar sesión, cuando carga el catálogo de la localidad activa, entonces consulta `public_pets` mostrando únicamente publicaciones `approved` con fotos optimizadas en WebP y sin exponer teléfonos.
  - [ ] **Escenario 2 (Destacados condicionales e insignia):** Dado que existen publicaciones aprobadas de cuentas `shelter` en la localidad activa, cuando carga la portada, entonces muestra arriba una franja rotativa de 3 a 4 destacados y debajo el catálogo cronológico con insignia *"Protectora verificada"*; y cuando NO existen publicaciones de protectoras activas, entonces esa franja se oculta automáticamente sin dejar espacios vacíos.
  - [ ] **Escenario 3 (Diseño *mobile-first* y estados de carga/vacío):** Dado que el visitante navega en 375px o escritorio, cuando el catálogo carga o está vacío, entonces se muestran *skeletons* o un mensaje claro invitando a publicar sin desbordes horizontales.
  - [ ] **Escenario 4 (Paginación y manejo de error de red):** Dado que existen más de 12 mascotas aprobadas o ocurre un error de conexión al consultar Supabase, cuando el visitante navega el catálogo, entonces carga inicialmente 12 tarjetas con botón "Cargar más", y ante fallo de red muestra un mensaje claro con botón "Reintentar".

#### HU-03 — Ampliar tarjeta y contactar por WhatsApp
- **Etiquetas:** `Must have`, `Frontend`, `Backend`, `UX`
- **Épica:** E-02 — Catálogo Público y Difusión | **Trazabilidad:** RF-02
- **Historia de Usuario:** Como adoptante, quiero tocar una tarjeta para ver toda la información de la mascota y abrir WhatsApp con un mensaje ya preparado, para contactar rápido y de forma segura a quien la tiene en adopción.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Ampliar detalle):** Dado que el visitante está en el catálogo, cuando toca una tarjeta, entonces se abre la vista ampliada con foto grande, descripción completa, edad, tamaño, barrio, insignia (si es protectora), botón de WhatsApp, botón "Compartir" y botón "Reportar publicación".
  - [ ] **Escenario 2 (Contacto por WhatsApp vía endpoint seguro):** Dado que el visitante está en la vista ampliada, cuando presiona el botón de WhatsApp, entonces el cliente consulta el endpoint seguro (`/api/pets/[id]/contact`) y abre WhatsApp con el mensaje prellenado incluyendo el nombre de la mascota.
  - [ ] **Escenario 3 (Cero exposición del número):** Dado que un bot inspecciona el HTML inicial o la respuesta de `public_pets`, cuando busca números de teléfono, entonces el número de WhatsApp nunca aparece expuesto.

#### HU-04 — Filtrar mascotas en adopción
- **Etiquetas:** `Must have`, `Frontend`, `Backend`
- **Épica:** E-02 — Catálogo Público y Difusión | **Trazabilidad:** RF-10
- **Historia de Usuario:** Como adoptante, quiero filtrar el catálogo por localidad (cuando haya más de una disponible), especie, tamaño, barrio y la opción "Solo protectoras" (cuando haya protectoras publicando), para encontrar mascotas compatibles con mi hogar.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Aplicación de filtros):** Dado que existen mascotas aprobadas de distintas especies, tamaños y barrios, cuando el usuario selecciona uno o más filtros, entonces el catálogo muestra únicamente las coincidencias paginadas.
  - [ ] **Escenario 2 (Filtros adaptativos de localidad y protectoras):** Dado que solo Santa María está activa o aún no hay publicaciones de protectoras, cuando carga la barra de filtros, entonces muestra "Santa María" como etiqueta fija (sin desplegable innecesario) y oculta el filtro *"Solo protectoras"* hasta que existan datos correspondientes.
  - [ ] **Escenario 3 (Sin resultados y limpieza):** Dado que la combinación de filtros no devuelve coincidencias, cuando se aplica el filtro, entonces se muestra un mensaje claro con un botón "Limpiar filtros" que restaura el listado.

#### HU-05 — Publicar mascota sin login, guardar Magic Link en WhatsApp y aviso de privacidad
- **Etiquetas:** `Must have`, `Frontend`, `Backend`, `UX`
- **Épica:** E-03 — Publicación y Gestión Sin Login | **Trazabilidad:** RF-03, RF-04, RNF-01, RNF-02
- **Historia de Usuario:** Como persona particular que da en adopción, quiero publicar una mascota sin registrarme leyendo cómo se cuidan mis datos y recibir un botón para guardarme mi enlace privado de gestión en WhatsApp, para difundir de forma segura y mantener el control de mi publicación.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Publicación exitosa y guardado en WhatsApp):** Dado que un usuario completa los campos obligatorios, marca el consentimiento del WhatsApp y pasa Cloudflare Turnstile, cuando envía el formulario a `/api/pets`, entonces el backend valida Turnstile, Rate Limit y archivo, guarda la foto en WebP sin EXIF y el registro en estado `pending`, y muestra *"Tu publicación está en revisión"* con el *Magic Link*, botón "Copiar enlace" y botón principal **"Guardármelo en mi WhatsApp"** (`wa.me` con texto descriptivo).
  - [ ] **Escenario 2 (Validación estricta en cliente y backend):** Dado que se intenta subir un archivo no permitido o mayor a 5 MB, o falta el consentimiento de WhatsApp, cuando se envía el formulario, entonces el cliente y el backend rechazan la solicitud con un error claro.
  - [ ] **Escenario 3 (Anti-ráfagas / Rate Limiting):** Dado que un mismo hash de IP intenta enviar dos publicaciones en menos de 20-30 segundos o supera el tope diario (15-20 envíos), cuando envía el formulario, entonces el backend devuelve HTTP 429 informando el límite alcanzado.
  - [ ] **Escenario 4 (Página de Privacidad y Términos en el MVP):** Dado que un visitante hace clic en el enlace "Privacidad y términos" desde el checkbox del formulario o el pie de página, cuando navega a `/privacidad`, entonces accede a una página clara que explica el uso del WhatsApp, la eliminación de metadatos EXIF, la vigencia de 20 días y cómo reportar o dar de baja una publicación.

#### HU-06 — Gestionar publicación con Magic Link (con limpieza de foto al editar)
- **Etiquetas:** `Must have`, `Frontend`, `Backend`
- **Épica:** E-03 — Publicación y Gestión Sin Login | **Trazabilidad:** RF-04, RNF-03
- **Historia de Usuario:** Como publicador particular, quiero ingresar a mi enlace privado único para ver el estado actual de mi publicación, marcar la mascota como "Adoptada" al instante o editar sus datos y foto, para administrar mi publicación sin crear cuenta.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Consulta de estado):** Dado que el autor accede a `/gestionar/[token]` con un token válido, cuando el servidor verifica su hash SHA-256, entonces muestra el estado actual (`En revisión`, `Publicada`, `Rechazada`, `Expirada` o `Adoptada`).
  - [ ] **Escenario 2 (Marcar como adoptada):** Dado que la publicación está `approved`, cuando el autor presiona "Marcar como adoptada" y confirma, entonces cambia a `adopted` (`adopted_at = now()`) de inmediato y desaparece del catálogo.
  - [ ] **Escenario 3 (Edición segura y reemplazo limpio de foto):** Dado que el autor edita datos o sube una foto nueva desde su *Magic Link*, cuando confirma tras leer el aviso de re-revisión, entonces la publicación pasa a `pending`, se oculta del catálogo, se notifica por email no bloqueante al administrador y —si cambió la foto— el backend **elimina automáticamente la foto anterior de Storage** una vez persistida la nueva (si falla el guardado en BD, borra la foto nueva para no dejar huérfanos).
  - [ ] **Escenario 4 (Token inválido):** Dado que alguien ingresa una URL con token inexistente o alterado, cuando intenta acceder, entonces el sistema deniega el acceso y muestra un mensaje claro de enlace inválido.

#### HU-07 — Panel `/admin` exclusivo, moderación de reportes y notificaciones resilientes
- **Etiquetas:** `Must have`, `Frontend`, `Backend`
- **Épica:** E-04 — Moderación, Admin y Ciclo de Vida | **Trazabilidad:** RF-05, RNF-05
- **Historia de Usuario:** Como administrador, quiero recibir avisos por correo cuando ingresa una publicación nueva o un reporte e ingresar a mi panel privado para aprobar, rechazar o revisar publicaciones reportadas, para mantener el catálogo limpio y confiable.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Acceso protegido por rol):** Dado que un usuario no autenticado o con rol `shelter` intenta abrir `/admin`, cuando navega a esa ruta, entonces el servidor bloquea el acceso y redirige al login o inicio correspondiente.
  - [ ] **Escenario 2 (Notificación informativa no bloqueante):** Dado que ingresa una publicación `pending` o pasa a `flagged`, cuando se guarda en Supabase, entonces se dispara un correo vía Resend solo con resumen y enlace a `/admin`; y si Resend falla o excede cuota, entonces la publicación/reporte igual se guarda correctamente y el fallo queda registrado en logs de servidor.
  - [ ] **Escenario 3 (Aprobación):** Dado que el administrador revisa una publicación `pending`, cuando presiona "Aprobar", entonces cambia a `approved`, guarda `approved_at` y `expires_at` (+20 días) y aparece en el catálogo.
  - [ ] **Escenario 4 (Rechazo con limpieza inmediata):** Dado que el administrador revisa una publicación `pending` o `flagged`, cuando presiona "Rechazar", entonces cambia a `rejected`, marca reportes como resueltos y elimina inmediatamente su imagen de Supabase Storage.
  - [ ] **Escenario 5 (Restauración de `flagged`):** Dado que el administrador revisa una publicación `flagged` y comprueba que el reporte fue falso, cuando presiona "Restaurar publicación", entonces cambia nuevamente a `approved`, marca los reportes asociados como resueltos y vuelve al catálogo.

#### HU-08 — Reportar una publicación desde la tarjeta
- **Etiquetas:** `Must have`, `Frontend`, `Backend`
- **Épica:** E-04 — Moderación, Admin y Ciclo de Vida | **Trazabilidad:** RF-02, RF-07
- **Historia de Usuario:** Como visitante, quiero reportar una publicación que ya fue adoptada, tiene teléfono erróneo o contenido indebido, para ayudar a mantener el catálogo actualizado y confiable.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Primer reporte):** Dado que un visitante selecciona un motivo en "Reportar publicación", cuando lo envía a `/api/reports`, entonces se guarda junto con el hash de su IP y se muestra confirmación.
  - [ ] **Escenario 2 (Bloqueo de reporte duplicado por IP):** Dado que una misma IP ya reportó esa publicación (reporte no resuelto), cuando intenta reportarla de nuevo, entonces la restricción única impide contabilizar un segundo reporte.
  - [ ] **Escenario 3 (Ocultamiento automático al segundo reporte):** Dado que una publicación `approved` recibe un segundo reporte desde una IP distinta, cuando se guarda, entonces cambia automáticamente a `flagged`, sale de `public_pets` y dispara alerta no bloqueante al administrador.

#### HU-09 — Expiración a los 20 días, renovación en ventana de 3 días y limpieza
- **Etiquetas:** `Must have`, `Frontend`, `Backend`, `DevOps`
- **Épica:** E-04 — Moderación, Admin y Ciclo de Vida | **Trazabilidad:** RF-06, RNF-03
- **Historia de Usuario:** Como administrador y publicador, quiero que las publicaciones venzan automáticamente a los 20 días de aprobadas ofreciendo 3 días para renovarlas con consejos de fotografía antes de limpiar sus imágenes, para mantener el catálogo vigente y el almacenamiento dentro del plan gratuito.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Expiración a los 20 días):** Dado que pasaron 20 días desde `approved_at`, cuando corre el endpoint cron protegido por secreto desde GitHub Actions, entonces la publicación cambia a `expired` y deja de aparecer en `public_pets`.
  - [ ] **Escenario 2 (Renovación en ventana de 3 días):** Dado que una publicación está `expired` dentro de los 3 días posteriores a `expires_at`, cuando el autor abre su *Magic Link* (o la protectora su panel), entonces visualiza consejos de foto y el botón "Renovar publicación" (sin editar vuelve a `approved` +20 días; si edita foto/texto pasa a `pending` eliminando foto anterior si la reemplaza).
  - [ ] **Escenario 3 (Limpieza automática tras 3 días):** Dado que una publicación `expired` superó 3 días sin renovarse o lleva más de 3 días en `adopted`, cuando corre el cron, entonces su imagen se elimina de Storage y se registra `image_cleaned_at = now()`.
  - [ ] **Escenario 4 (Anti-pausa de Supabase):** Dado que Supabase pausa proyectos inactivos tras 7 días, cuando corre el cron de GitHub Actions, entonces ejecuta una consulta liviana que mantiene activa la base de datos.

#### HU-10 — Flujo de urgencia: mascota en situación de calle
- **Etiquetas:** `Must have`, `Frontend`, `Backend`, `UX`
- **Épica:** E-05 — Urgencias en Situación de Calle | **Trazabilidad:** RF-08, RNF-04
- **Historia de Usuario:** Como ciudadano que encuentra un animal en la calle, quiero indicar su especie, tamaño (si es perro), estado y ubicación exacta con una referencia opcional para contactar por WhatsApp a una protectora sin demoras, para pedir ayuda de rescate de inmediato.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Campo condicional de tamaño):** Dado que el usuario abre el formulario de urgencia en calle, cuando selecciona "Perro", entonces aparece el selector obligatorio de tamaño (`Pequeño`, `Mediano`, `Grande`); y cuando selecciona "Gato", entonces ese campo permanece oculto y no se incluye en el mensaje.
  - [ ] **Escenario 2 (Ubicación GPS automática + referencia opcional):** Dado que el usuario acepta el permiso de ubicación, cuando presiona "Detectar ubicación", entonces captura latitud/longitud armando enlace de Google Maps y permite sumar una referencia escrita opcional.
  - [ ] **Escenario 3 (Respaldo con mini-mapa multi-localidad):** Dado que el usuario rechaza el GPS o no hay señal, cuando ocurre el fallo, entonces despliega Leaflet + OSM centrado en las coordenadas de la localidad activa para tocar el punto exacto.
  - [ ] **Escenario 4 (Envío inmediato a WhatsApp):** Dado que el formulario está completo, cuando presiona "Contactar protectora", entonces abre WhatsApp al instante (sin moderación) con especie, tamaño (si es perro), estado, referencia (si completó) y enlace de Google Maps prellenados.

#### HU-11 — Rotación equilibrada de protectoras por localidad con respaldo visible
- **Etiquetas:** `Must have`, `Backend`, `Frontend`
- **Épica:** E-05 — Urgencias en Situación de Calle | **Trazabilidad:** RF-09
- **Historia de Usuario:** Como administrador, quiero que los pedidos de rescate en calle se repartan de manera equilibrada entre las protectoras activas de cada localidad mostrando a las demás como alternativa inmediata, para no saturar siempre a la misma organización.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Rotación equilibrada por localidad):** Dado que existen varias protectoras con `active = true` en la localidad seleccionada, cuando distintos usuarios solicitan contacto de urgencia consecutivamente, entonces el backend rota automáticamente (*Round-Robin* vía `last_assigned_at`) cuál aparece como opción principal.
  - [ ] **Escenario 2 (Respaldo visible):** Dado que se muestra la protectora principal recomendada, cuando el usuario mira la pantalla, entonces ve debajo el resto de protectoras activas de esa localidad con su botón de WhatsApp.
  - [ ] **Escenario 3 (Exclusión de protectoras pausadas):** Dado que una protectora tiene `active = false`, cuando se calcula la rotación, entonces no aparece como principal ni como respaldo.

#### HU-12 — Compartir publicación con previsualización rica (Open Graph)
- **Etiquetas:** `Must have`, `Frontend`, `UX`
- **Épica:** E-02 — Catálogo Público y Difusión | **Trazabilidad:** RF-02, RNF-04
- **Historia de Usuario:** Como visitante, quiero compartir fácilmente el enlace de una mascota para que al pegarlo en WhatsApp o redes sociales se vea su foto y datos principales, para ayudar a difundir su adopción.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Botón compartir):** Dado que el visitante está viendo el detalle de una mascota, cuando toca "Compartir", entonces abre el menú nativo del celular (Web Share API) o copia el enlace al portapapeles con confirmación visual.
  - [ ] **Escenario 2 (Metadatos dinámicos):** Dado que se genera la ruta pública de una mascota `approved`, cuando alguien pega ese enlace en WhatsApp o redes sociales, entonces las etiquetas Open Graph muestran su foto, nombre, especie y barrio.

---

### SHOULD HAVE (Post-MVP inmediato / antes de exhibir en LinkedIn)

#### HU-13 — Panel de Protectoras (Rol `shelter`)
- **Etiquetas:** `Should have`, `Backend`, `Frontend`, `UX`
- **Épica:** E-03 — Publicación y Gestión Sin Login / Roles | **Trazabilidad:** RF-05, RF-11, RNF-05
- **Historia de Usuario:** Como protectora verificada, quiero iniciar sesión en mi propio panel para cargar varias mascotas seguidas, consultar su estado, editarlas, renovarlas y marcarlas como adoptadas desde un solo lugar, para gestionar nuestros rescates cómodamente sin manejar enlaces sueltos.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Acceso exclusivo por rol):** Dado que una protectora cuenta con credenciales invitadas con rol `shelter`, cuando inicia sesión en `/protectora`, entonces accede únicamente al listado y gestión de sus propias publicaciones.
  - [ ] **Escenario 2 (Publicación múltiple sin Rate Limit):** Dado que la protectora carga varias mascotas seguidas desde `/protectora`, cuando envía los formularios, entonces no sufre límite por IP, las fotos se comprimen a WebP sin EXIF, nacen en `pending` y al aprobarse muestran la insignia *"Protectora verificada"* y activan la franja de destacados + filtro *"Solo protectoras"*.
  - [ ] **Escenario 3 (Aislamiento estricto y limpieza de foto):** Dado que una protectora intenta acceder/modificar publicaciones ajenas, entonces RLS lo bloquea; y cuando reemplaza la foto de una publicación propia, la anterior se elimina automáticamente de Storage tras guardar la nueva.

#### HU-14 — Gestión de protectoras y localidades desde `/admin`
- **Etiquetas:** `Should have`, `Frontend`, `Backend`
- **Épica:** E-04 — Moderación, Admin y Ciclo de Vida | **Trazabilidad:** RF-05, RF-09
- **Historia de Usuario:** Como administrador, quiero dar de alta cuentas de protectoras, editar sus datos de contacto, pausar su disponibilidad y habilitar nuevas localidades desde mi panel, para operar Santa María y escalar a Catamarca Capital y futuras ciudades sin tocar código.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Alta de cuentas `shelter`):** Dado que el administrador está en la pestaña "Protectoras" de `/admin`, cuando crea/invita una protectora (nombre, localidad, WhatsApp, email), entonces crea su cuenta `shelter` en Supabase Auth y su registro en `shelters` sin abrir registro público.
  - [ ] **Escenario 2 (Pausar protectora o activar localidad):** Dado que el administrador cambia el interruptor `active` de una protectora o localidad, entonces el cambio se refleja de inmediato en el catálogo, selector de localidad y flujo de urgencias.

#### HU-15 — Prevención de publicaciones duplicadas (48 horas)
- **Etiquetas:** `Should have`, `Backend`
- **Épica:** E-03 — Publicación y Gestión Sin Login | **Trazabilidad:** RF-03, RNF-01
- **Historia de Usuario:** Como administrador, quiero evitar que se publiquen avisos idénticos repetidos en un lapso corto de tiempo, para mantener el catálogo limpio y evitar moderaciones repetidas.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Bloqueo de duplicados en 48h):** Dado que ya existe una publicación `pending` o `approved` con el mismo WhatsApp normalizado, nombre y especie cargada en las últimas 48 horas, cuando alguien intenta enviarla nuevamente, entonces `/api/pets` rechaza el duplicado con un mensaje explicativo claro.

#### HU-16 `[Tech Enabler]` — Tests automatizados y pipeline CI/CD en GitHub Actions
- **Etiquetas:** `Should have`, `QA`, `DevOps`, `Tech Enabler`
- **Épica:** E-01 — Infraestructura, Seguridad y Calidad | **Trazabilidad:** RNF-03, RNF-04
- **Historia de Usuario:** Como desarrollador, quiero que cada Pull Request ejecute verificaciones de linting, tipado y pruebas automatizadas antes de integrarse, para prevenir regresiones y demostrar buenas prácticas profesionales.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Validación automática en PR):** Dado que se abre un Pull Request en GitHub, cuando se dispara CI, entonces se ejecutan ESLint, `npm run build` y los tests configurados (Vitest / Playwright).
  - [ ] **Escenario 2 (Protección ante fallos):** Dado que falla un test o TypeScript, cuando termina el pipeline, entonces el check queda en rojo bloqueando la integración.

---

### COULD HAVE (Extras para una versión 2)

#### HU-17 — Generador de placa descargable para Instagram Stories
- **Etiquetas:** `Could have`, `Frontend`, `UX`
- **Épica:** E-02 — Catálogo Público y Difusión | **Trazabilidad:** RNF-04
- **Historia de Usuario:** Como visitante o protectora, quiero descargar una imagen lista para historias de Instagram con la foto y datos de la mascota, para compartirla rápido en redes sociales.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Generación y descarga):** Dado que un usuario está en la vista ampliada de una mascota, cuando presiona "Descargar placa para historias", entonces el navegador genera y descarga una imagen 9:16 con foto, nombre, barrio y referencia de la web.

#### HU-18 — Estadísticas públicas de impacto
- **Etiquetas:** `Could have`, `Frontend`, `Backend`
- **Épica:** E-02 — Catálogo Público y Difusión | **Trazabilidad:** RF-01
- **Historia de Usuario:** Como visitante, quiero ver cuántas mascotas ya encontraron hogar a través de la plataforma, para generar confianza y motivar nuevas adopciones en la provincia.
- **Criterios de Aceptación:**
  - [ ] **Escenario 1 (Contador actualizado):** Dado que existen registros en estado `adopted`, cuando un visitante ingresa a la portada, entonces visualiza el total actualizado de adopciones sin exponer datos privados.

---

### WON'T HAVE (Fuera de alcance en esta versión)

- **W-01:** Registro público o inicio de sesión para usuarios comunes (adoptantes o vecinos que publican). El login existe únicamente para `admin` y protectoras invitadas (`shelter`).
- **W-02:** Chat interno dentro de la web (todo contacto se deriva a WhatsApp).
- **W-03:** Sistema de donaciones, pagos o pasarelas bancarias *(sujeto a revisión solo en una futura Fase 3 nacional)*.
- **W-04:** Moderación automática con APIs de IA pagas.
- **W-05:** Aplicación móvil nativa (iOS/Android); el alcance es web *Mobile-First*.
