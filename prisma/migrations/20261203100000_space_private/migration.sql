-- A private space (the owner's order of 2026-12-03): seen and entered only by its members and the primary owner.
-- Structure only; additive. Every existing space stays as it is (false).
ALTER TABLE "Workspace" ADD COLUMN "isPrivate" BOOLEAN NOT NULL DEFAULT false;
