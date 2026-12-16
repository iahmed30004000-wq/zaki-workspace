-- The moment a person's device said it is ringing for a call (additive: one nullable column, nothing existing is touched).
-- AlterTable
ALTER TABLE "CallPerson" ADD COLUMN "ringingAt" TIMESTAMP(3);
