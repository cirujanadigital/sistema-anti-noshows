# Sistema Anti-NoShows

Bot de WhatsApp para reducción de inasistencias en consultorios médicos.
Construido para [Cirujana Digital](https://cirujanadigital.com) como servicio vendible a médicos y clínicas en LATAM y España.

**[Demo en vivo](https://cirujanadigital.com/servicios/sistema-anti-no-shows-clinicas/)** — ingresá tu número y recibís el sistema funcionando en tu WhatsApp en segundos.

---

## Qué hace

Un médico con 20 turnos semanales pierde entre 4 y 6 citas por semana por olvido del paciente. Eso es entre $200 y $400 USD mensuales en ingresos que no recupera.

Este sistema automatiza los recordatorios, captura la confirmación del paciente y alerta al médico cuando hay riesgo de ausencia — sin que el médico ni la secretaria intervengan.

**Flujo completo:**

1. Paciente agenda turno → llega WhatsApp de confirmación inmediata
2. 24h antes del turno → recordatorio automático pidiendo S o N
3. 5h antes → segundo recordatorio si no respondió (con lógica horaria inteligente)
4. Si responde S → confirmación automática al paciente
5. Si responde N → cancelación + alerta inmediata al médico
6. Si no responde en 2h → alerta al médico marcando riesgo de no-show

---

## Stack

| Componente | Tecnología |
|---|---|
| Orquestador | n8n self-hosted (Docker) |
| Canal WhatsApp | Evolution API v1.8.6 / Meta Cloud API (producción) |
| Base de datos | Supabase (API REST — PostgreSQL) |
| Clasificación IA | Gemini 2.0 Flash |
| Servidor | VPS Contabo — Ubuntu |
| Proxy inverso | Nginx + SSL (Let's Encrypt) |

---

## Arquitectura

```
Formulario web
      │
      ▼
Webhook n8n (/webhook/new-appointment)
      │
      ├── Supabase: INSERT appointment
      ├── WhatsApp: confirmación inmediata al paciente
      │
Schedule n8n (cada 15min)
      │
      ├── Flujo A: recordatorio 24h
      ├── Flujo E: recordatorio 5h (con lógica horaria)
      │
Schedule n8n (cada 1h)
      │
      └── Flujo C: alerta médico por no-respuesta

Respuesta del paciente (WhatsApp)
      │
      ▼
Webhook n8n (/webhook/whatsapp-reply)
      │
      ├── Clasificación directa: S / N / SI / NO
      ├── Clasificación Gemini: texto libre ("si voy", "no puedo ir")
      │
      ├── S → confirmar en Supabase + mensaje al paciente
      └── N → cancelar en Supabase + mensaje al paciente + alerta al médico
```

---

## Workflows

Los 6 flujos exportados de n8n están en [`/workflows`](./workflows), sanitizados (sin credenciales reales — ver `.env.example`).

| Archivo | Trigger | Función |
|---|---|---|
| [`flujo-a-recordatorios-24h.json`](./workflows/flujo-a-recordatorios-24h.json) | Schedule 15min | Busca turnos en ventana ±15min de las 24h y envía recordatorio |
| [`flujo-b-respuestas.json`](./workflows/flujo-b-respuestas.json) | Webhook tiempo real | Procesa respuesta del paciente (S/N directo + clasificación IA para texto libre), actualiza estado, responde y alerta |
| [`flujo-c-no-respuestas-2h.json`](./workflows/flujo-c-no-respuestas-2h.json) | Schedule 1h | Alerta al médico si el turno es en menos de 2h y el paciente no respondió |
| [`flujo-d-confirmacion-agendar.json`](./workflows/flujo-d-confirmacion-agendar.json) | Webhook | Envía confirmación inmediata al insertar turno nuevo |
| [`flujo-e-recordatorio-5h.json`](./workflows/flujo-e-recordatorio-5h.json) | Schedule 15min | Recordatorio inteligente: envía en horario razonable (08:00–21:00) |
| [`flujo-f-limpieza-demos.json`](./workflows/flujo-f-limpieza-demos.json) | Schedule 1h | Elimina turnos de demo con más de 25h para mantener la BD limpia |

---

## Mensajes verificados en producción

```
Al agendar:
"Hola [nombre], su turno con [médico] quedó registrado para el [día] a las [hora].
Le enviaremos un recordatorio el día anterior."

Recordatorio 24h:
"Hola [nombre], le recordamos su turno con [médico] el [día] a las [hora].
Para confirmar responda S. Para cancelar responda N."

Confirmación S:
"Gracias [nombre]. Turno confirmado. Lo esperamos a las [hora] con [médico]."

Cancelación N:
"Entendemos. Su turno ha sido cancelado. Para reagendar comuníquese con el consultorio."

Alerta al médico (cancelación):
"CANCELACIÓN: [nombre] canceló su turno. Horario disponible. Sistema Anti-NoShows — Cirujana Digital."

Alerta al médico (no respuesta):
"AVISO: [nombre] no confirmó su turno de hoy a las [hora]. Sistema Anti-NoShows — Cirujana Digital."
```

---

## Base de datos

Schema completo en [`/db/schema.sql`](./db/schema.sql): 3 tablas (`doctors`, `appointments`, `reminder_logs`) con Supabase/PostgreSQL.

---

## Lecciones técnicas críticas

| Problema encontrado | Solución |
|---|---|
| Supabase usa IPv6, Contabo solo IPv4 | Usar API REST HTTPS — nunca conexión directa a PostgreSQL |
| Expresiones `{{ }}` en n8n no resuelven en HTTP Request v4.2 | Todos los nodos usan `Code` con `this.helpers.httpRequest` |
| `+` en número de teléfono en GET de Supabase | Usar `%2B` en la URL |
| n8n traduce keys del JSON al español en algunas versiones | El código maneja ambos formatos: `body`/`cuerpo`, `data`/`datos` |
| Números con privacidad @lid en WhatsApp | Requiere Meta API oficial — Evolution API no lo resuelve |
| Número argentino con y sin 9 de móvil | Buscar con ambas variantes: `patient_phone=in.(%2B549...,%2B54...)` |
| `reminder_type` supera el límite de varchar(5) | Valores exactos: `24h`, `5h`, `2h`, `agnd` |

---

## Configuración

Todos los valores sensibles van en `.env`. Este repo incluye [`.env.example`](./.env.example) con las variables necesarias — nunca subir credenciales reales al repositorio.

```env
VPS_IP=
EVOLUTION_URL=
EVOLUTION_APIKEY_GLOBAL=
EVOLUTION_APIKEY_INSTANCE=
EVOLUTION_INSTANCE_NAME=
SUPABASE_URL=
SUPABASE_ANON_KEY=
SUPABASE_SERVICE_ROLE_KEY=
GEMINI_API_KEY=
WHATSAPP_NUMBER=
```

> Para producción con clientes reales: migrar a Meta API oficial con templates pre-aprobados.

---

## Precio del servicio

| Plan | Precio |
|---|---|
| Agenda Confirmada (recordatorio 24h) | $180 USD setup + $65/mes |
| Menos Ausencias (24h + 5h + alertas) | $250 USD setup + $85/mes |
| Clínica Personalizada (múltiples médicos) | Desde $350 USD |

---

## Tests

Sistema entregado con todos los tests aprobados (metodología SDD):

- ✅ Recordatorio 24h llega al número correcto
- ✅ No se duplica si se ejecuta dos veces
- ✅ Respuesta S confirma el turno en Supabase
- ✅ Respuesta N cancela + alerta al médico
- ✅ Texto libre clasificado correctamente por Gemini
- ✅ Log registrado con timestamp correcto
- ✅ Alerta por no-respuesta a las 2h del turno
- ✅ Recordatorio 5h respeta horario razonable (08:00–21:00)

---

**Cirujana Digital · [cirujanadigital.com](https://cirujanadigital.com) · Yulia Monti**
