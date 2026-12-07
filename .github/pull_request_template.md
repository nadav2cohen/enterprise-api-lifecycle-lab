## Summary
<!-- What changes and why. Link the issue/request. -->

## Change type
- [ ] Application code (`src/`, `tests/`)
- [ ] API contract (`openapi/`) — breaking? [ ] yes [ ] no
- [ ] APIM configuration (`apim-artifacts/`, `apiops/`) — policies / products / named values / backends
- [ ] Infrastructure (`infrastructure/terraform/`)
- [ ] Governance rules (`governance/`)
- [ ] Documentation only

## Validation
- [ ] CI checks are green (build, tests, OpenAPI lint, breaking-change check, APIOps dry run where applicable)
- [ ] DEV deployment validated (link to workflow run)
- [ ] Documentation and `docs/Implementation-Journal.md` updated

## Security checklist
- [ ] No secrets, keys, tokens, tenant/subscription IDs or personal data in the diff
- [ ] Policy changes keep `<base />` and the mandatory security fragments
- [ ] Least-privilege preserved (no new broad role assignments)

## Rollback plan
<!-- How to revert: git revert <sha> + re-publish, previous release tag, etc. -->
