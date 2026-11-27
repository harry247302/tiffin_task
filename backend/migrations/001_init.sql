-- Tiffin Service module: initial schema (PostgreSQL 12+)
BEGIN;

CREATE TABLE IF NOT EXISTS schema_migrations (
    version     VARCHAR(100) PRIMARY KEY,
    applied_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Auth users (needed for JWT Bearer authentication)
CREATE TABLE IF NOT EXISTS users (
    id             BIGSERIAL PRIMARY KEY,
    name           VARCHAR(120) NOT NULL,
    email          VARCHAR(255) NOT NULL UNIQUE,
    password_hash  VARCHAR(255) NOT NULL,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS tiffin_plans (
    id             BIGSERIAL PRIMARY KEY,
    provider_id    BIGINT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    name           VARCHAR(150) NOT NULL,
    description    TEXT,
    plan_type      VARCHAR(20) NOT NULL DEFAULT 'veg'
                   CHECK (plan_type IN ('veg','non_veg','jain','mixed')),
    meals_per_day  SMALLINT NOT NULL DEFAULT 1 CHECK (meals_per_day BETWEEN 1 AND 3),
    duration_days  INTEGER NOT NULL CHECK (duration_days > 0),
    price          NUMERIC(10,2) NOT NULL CHECK (price >= 0),
    is_active      BOOLEAN NOT NULL DEFAULT TRUE,
    created_at     TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_tiffin_plans_provider ON tiffin_plans(provider_id);
CREATE INDEX IF NOT EXISTS ix_tiffin_plans_active   ON tiffin_plans(is_active);
CREATE INDEX IF NOT EXISTS ix_tiffin_plans_type     ON tiffin_plans(plan_type);

CREATE TABLE IF NOT EXISTS tiffin_menu_items (
    id            BIGSERIAL PRIMARY KEY,
    plan_id       BIGINT NOT NULL REFERENCES tiffin_plans(id) ON DELETE CASCADE,
    day_of_week   SMALLINT NOT NULL CHECK (day_of_week BETWEEN 0 AND 6), -- 0=Monday
    meal_type     VARCHAR(20) NOT NULL CHECK (meal_type IN ('breakfast','lunch','dinner')),
    item_name     VARCHAR(200) NOT NULL,
    description   TEXT,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS ix_menu_plan     ON tiffin_menu_items(plan_id);
CREATE INDEX IF NOT EXISTS ix_menu_plan_day ON tiffin_menu_items(plan_id, day_of_week, meal_type);

CREATE TABLE IF NOT EXISTS tiffin_subscriptions (
    id                  BIGSERIAL PRIMARY KEY,
    plan_id             BIGINT NOT NULL REFERENCES tiffin_plans(id) ON DELETE RESTRICT,
    user_id             BIGINT NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    status              VARCHAR(20) NOT NULL DEFAULT 'pending'
                        CHECK (status IN ('pending','active','paused','cancelled','expired')),
    start_date          DATE NOT NULL,
    end_date            DATE NOT NULL,
    delivery_address    TEXT NOT NULL,
    total_amount        NUMERIC(10,2) NOT NULL CHECK (total_amount >= 0),
    paused_at           TIMESTAMPTZ,
    cancelled_at        TIMESTAMPTZ,
    cancel_reason       TEXT,
    renewed_from_id     BIGINT REFERENCES tiffin_subscriptions(id) ON DELETE SET NULL,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (end_date >= start_date)
);
CREATE INDEX IF NOT EXISTS ix_subs_user   ON tiffin_subscriptions(user_id);
CREATE INDEX IF NOT EXISTS ix_subs_plan   ON tiffin_subscriptions(plan_id);
CREATE INDEX IF NOT EXISTS ix_subs_status ON tiffin_subscriptions(status);

CREATE TABLE IF NOT EXISTS subscription_deliveries (
    id               BIGSERIAL PRIMARY KEY,
    subscription_id  BIGINT NOT NULL REFERENCES tiffin_subscriptions(id) ON DELETE CASCADE,
    delivery_date    DATE NOT NULL,
    meal_type        VARCHAR(20) NOT NULL CHECK (meal_type IN ('breakfast','lunch','dinner')),
    status           VARCHAR(20) NOT NULL DEFAULT 'scheduled'
                     CHECK (status IN ('scheduled','out_for_delivery','delivered','missed','cancelled')),
    delivered_at     TIMESTAMPTZ,
    notes            TEXT,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uq_delivery_slot UNIQUE (subscription_id, delivery_date, meal_type)
);
CREATE INDEX IF NOT EXISTS ix_deliv_sub  ON subscription_deliveries(subscription_id);
CREATE INDEX IF NOT EXISTS ix_deliv_date ON subscription_deliveries(delivery_date);

INSERT INTO schema_migrations(version) VALUES ('001_init') ON CONFLICT DO NOTHING;
COMMIT;
