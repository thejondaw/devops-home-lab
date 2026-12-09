# Security Policy

## Supported versions

Only the latest [release](../../../releases/latest) receives security fixes.

## Reporting a vulnerability

**Do not open a public issue.** Report privately via [GitHub Security Advisories](../../../security/advisories/new).

You will get an answer within 7 days. Fixes are released as a hotfix (`hotfix/x.y.z`) - see [CONTRIBUTING.md](CONTRIBUTING.md#hotfix).

## Known & accepted

Applications in `apps/` intentionally contain outdated & vulnerable dependencies (see [ADR-0002](../docs/adr/0002-applications-kept-as-delivered.md)). CI reports them on every build - they are not a subject for reports.
