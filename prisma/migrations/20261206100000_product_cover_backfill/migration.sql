-- Q1.4 backfill: a PRODUCT sheet that has photos but no cover gets its first GALLERY photo as the cover (the way a sheet gets one now when its first photo is
-- uploaded). Data only, no structure change. Safe to repeat: it touches only sheets whose cover is still empty, and it never changes a cover that is set.
UPDATE "Card" AS c
SET "coverFileId" = (
  SELECT a."fileId"
  FROM "CardAttachment" AS a
  JOIN "StoredFile" AS f ON f."id" = a."fileId"
  WHERE a."cardId" = c."id" AND a."role" <> 'FEEDBACK' AND f."purpose" = 'KNOWLEDGE' AND f."deletedAt" IS NULL
  ORDER BY a."position" ASC, a."createdAt" ASC, a."id" ASC
  LIMIT 1
)
WHERE c."kind" = 'PRODUCT'
  AND c."coverFileId" IS NULL
  AND EXISTS (
    SELECT 1
    FROM "CardAttachment" AS a
    JOIN "StoredFile" AS f ON f."id" = a."fileId"
    WHERE a."cardId" = c."id" AND a."role" <> 'FEEDBACK' AND f."purpose" = 'KNOWLEDGE' AND f."deletedAt" IS NULL
  );
