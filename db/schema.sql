-- Médicos del consultorio
CREATE TABLE doctors (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name          varchar NOT NULL,
  phone_notify  varchar,      -- WhatsApp para alertas al médico
  email_notify  varchar,
  timezone      varchar DEFAULT 'America/Argentina/Buenos_Aires'
);

-- Turnos
CREATE TABLE appointments (
  id                  uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  patient_name        varchar NOT NULL,
  patient_phone       varchar NOT NULL,
  patient_email       varchar,
  appointment_time    timestamptz NOT NULL,
  doctor_id           uuid REFERENCES doctors(id),
  status              varchar DEFAULT 'scheduled',
  -- scheduled | reminded | confirmed | cancelled | no_show_risk
  reminder_24h_sent   boolean DEFAULT false,
  reminder_2h_sent    boolean DEFAULT false,
  last_reminder_type  varchar(5),   -- 24h | 5h | 2h | agnd
  patient_response    varchar,      -- SI | NO | null
  created_at          timestamptz DEFAULT now(),
  updated_at          timestamptz DEFAULT now()
);

-- Log de todos los mensajes enviados
CREATE TABLE reminder_logs (
  id                   uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  appointment_id       uuid REFERENCES appointments(id),
  reminder_type        varchar(5),   -- 24h | 5h | 2h | agnd
  status               varchar(20),  -- sent | confirmed | cancelled | alerted
  message_text         text,
  sent_at              timestamptz DEFAULT now(),
  whatsapp_message_id  varchar(100),
  error_detail         text
);
