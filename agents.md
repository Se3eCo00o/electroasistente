# ElectroAsistente IA — Contexto del Proyecto

## Identidad
Agente de IA para electricistas profesionales en España.
Normativa principal: REBT (RD 842/2002) con sus 44 ITC-BT.
Tipo de obra: industrial y comercial.
Presupuesto operativo: 20–50 USD/mes.

## Stack Tecnológico
- Backend: Node.js 20+ con Express y TypeScript estricto
- Frontend: React 18+ con Vite, Tailwind CSS (PWA)
- Base de datos: Supabase (PostgreSQL + pgvector + Auth + Storage)
- Bot: Telegram Bot API con grammy.js
- IA: Claude API (Sonnet) para razonamiento y cálculos
- Testing: Vitest (unit) + Playwright (E2E)

## Arquitectura
Monorepo con carpetas: /server, /webapp, /telegram-bot, /shared
Los tipos TypeScript compartidos viven en /shared/types/
La API REST está en /server/src/routes/ con validación Zod
El frontend consume la API via hooks en /webapp/src/hooks/
El bot de Telegram está en /telegram-bot/src/

## Reglas Críticas (NO ROMPER)
1. NUNCA modificar /server/src/services/calculations/ sin tests
2. NUNCA generar certificados sin requiresHumanValidation: true
3. Todos los cálculos eléctricos DEBEN incluir referencia ITC-BT exacta
4. /shared/types/ es el contrato entre backend y frontend: no romper interfaces existentes
5. Sistema métrico obligatorio: secciones en mm², tensión en V, longitud en m, potencia en W/kW
6. Idioma del código: inglés (variables, funciones, comentarios técnicos)
7. Idioma de la UI: español de España
8. Factores de seguridad siempre según REBT — nunca inventados

## Convenciones de Código
- Commits: conventional commits (feat:, fix:, docs:, test:, refactor:)
- Nombres de archivos: kebab-case (cable-calculator.ts)
- Componentes React: PascalCase (CableCalculator.tsx)
- Variables y funciones: camelCase
- Constantes: UPPER_SNAKE_CASE
- ESLint + Prettier obligatorios antes de cada commit

## Estructura de Base de Datos (Supabase)
Tablas principales: projects, calculations, materials, daily_logs, documents, users
Vectores REBT en tabla: rebt_embeddings (usando extensión pgvector)
Autenticación: Supabase Auth (email + magic link)

## Normativa de Referencia
- REBT (RD 842/2002) — Reglamento Electrotécnico de Baja Tensión
- ITC-BT-19: Instalaciones interiores — secciones de cable
- ITC-BT-22: Protección contra sobreintensidades
- ITC-BT-25: Instalaciones interiores en viviendas
- ITC-BT-18: Instalaciones de puesta a tierra
- Caída de tensión máxima: 3% iluminación, 5% otros usos (ITC-BT-19)

## Niveles de Autonomía del Agente
- AUTÓNOMO: consultas normativas, registro bitácora, cálculos informativos, alertas stock
- SEMI-AUTÓNOMO (requiere confirmación): generar reportes, crear pedidos, enviar documentación
- SOLO HUMANO (el agente NUNCA ejecuta): firmar certificados, maniobras eléctricas, pagos
