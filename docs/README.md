---
id: IDX-001
kind: index
topic: repository_index
status: active
applies_to:
  - /**
last_updated: 2026-10-22
---

<!-- TODO: Clean up documentation to render better and be more readable -->

> [!summary]
> Entrypoint for NixOS configuration repository. Defines map and retrieval routes.

# 1. Purpose

Governs global NixOS configuration. Applies to entire repository.

# 2. Routes

- Architecture: [Overview](architecture/ARCH-001-system_architecture.md)
- Rules: `docs/rules/`
- Decisions: `docs/decisions/`
- Guides:
  - [Identity data and public evaluation](guides/privacy.md)
  - [Secure Boot and encrypted hibernation](guides/secure-boot-hibernation.md)
  - [Host monitor configuration](guides/monitors.md)
  - [OpenConnect VPN](guides/vpn.md)
  - [AGS desktop shell development](guides/ags-development.md)

# 3. Reading Order

Read architecture overview first. Search rules before adding new modules. Reference decisions for historical context.
