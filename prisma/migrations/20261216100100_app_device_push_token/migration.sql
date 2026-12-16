-- The address of a paired phone at the push service (additive: two nullable columns, nothing existing is touched).
-- AlterTable
ALTER TABLE "AppDevice" ADD COLUMN "pushToken" TEXT,
ADD COLUMN "pushTokenAt" TIMESTAMP(3);
