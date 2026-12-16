-- The phones' push service as an integration type (additive: one new enum value, nothing existing is touched; its own migration because a new value cannot be used in the transaction that adds it).
ALTER TYPE "IntegrationType" ADD VALUE IF NOT EXISTS 'MOBILE_PUSH';
