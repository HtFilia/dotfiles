---
paths:
  - "**/*.ts"
  - "**/*.tsx"
  - "**/package.json"
  - "**/tsconfig*.json"
---

# TypeScript

- `strict: true` in `tsconfig.json`. `any` only with a comment saying why.
- Use the package manager whose lockfile the project has (`package-lock.json`
  means npm). Node 24.
- Type-check with the project's script (`npm run typecheck` or `tsc --noEmit`)
  before calling a change done.
- Tests, once the POC is validated: the project's runner (Vitest where
  present); end-to-end checks in a real browser for UI flows.
