import { defineConfig } from 'vitest/config';

// E2E mutates users and catalog data. Require an explicit disposable database.
const database = process.env.DATABASE_URL;
let safe = false;
if (database) {
  const uri = new URL(database);
  safe = ['postgres:', 'postgresql:'].includes(uri.protocol) &&
    ['localhost', '127.0.0.1', '[::1]'].includes(uri.hostname) &&
    ['/engibridge_ci_test', '/engibridge_test_db'].includes(uri.pathname) &&
    !uri.searchParams.has('schema');
}
if (!safe) throw new Error('Set DATABASE_URL explicitly to a disposable local EngiBridge test database');

export default defineConfig({
  resolve: { tsconfigPaths: true },
  test: {
    globals: true,
    // PostgreSQL, Argon2 and image-processing suites are resource intensive.
    fileParallelism: false,
    root: './',
    include: ['**/*.e2e-spec.ts'],
  },
});
