-- «ادخل من المتصفح»: the one-time codes the site hands to the desktop program (additive: one new table, nothing existing is touched).
-- CreateTable
CREATE TABLE "AppSignInCode" (
    "id" TEXT NOT NULL,
    "codeHash" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "challenge" TEXT NOT NULL,
    "redirectUri" TEXT NOT NULL,
    "client" TEXT NOT NULL,
    "tokenVersion" INTEGER NOT NULL,
    "expiresAt" TIMESTAMP(3) NOT NULL,
    "usedAt" TIMESTAMP(3),
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "AppSignInCode_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "AppSignInCode_codeHash_key" ON "AppSignInCode"("codeHash");

-- CreateIndex
CREATE INDEX "AppSignInCode_userId_idx" ON "AppSignInCode"("userId");

-- CreateIndex
CREATE INDEX "AppSignInCode_expiresAt_idx" ON "AppSignInCode"("expiresAt");

-- AddForeignKey
ALTER TABLE "AppSignInCode" ADD CONSTRAINT "AppSignInCode_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
