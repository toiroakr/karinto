---
"karinto": minor
---

Match zizmor 1.33.1 audit behavior.

- Add `unsafe-checkout` findings for checkout steps in workflows and composite actions that might bypass checkout protection.
- Treat explicit `none` permissions as self-explanatory for `undocumented-permissions`.
- Report expression-based `with:` values at the field so inline obfuscation ignores apply to the correct line.
- Check semver-specific Dependabot cooldowns and use the default only when it applies.
