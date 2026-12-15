export function describeFile(path: string): { file: string; sha256: string; size: number };
export function buildManifest(input: { build: number; name: string; tag: string; publishedAt?: string; android?: Record<string, string>; windows?: string }): {
  schema: number;
  build: number;
  name: string;
  tag: string;
  publishedAt: string;
  android: Record<string, { file: string; sha256: string; size: number }>;
  windows?: { file: string; sha256: string; size: number };
};
