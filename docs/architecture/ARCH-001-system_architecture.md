---
id: ARCH-001
kind: architecture
topic: system_architecture
status: active
applies_to:
  - /modules/**
last_updated: 2026-12-29
related:
  - DEC-002
---

> [!summary]
> Explains NixOS configuration organization, module boundaries, and configuration flow.

# 1. Responsibilities

- `core`: Baseline system life cycle, networking, security, operator identity. MUST be host agnostic. All hosts SHOULD enable.
- `hardware`: Hardware abstraction layer (GPU, power, boot).
- `desktop`: Display manager and GUI environments.
- `programs`: User-space applications and shell configurations.
- `hosts`: Machine-specific hardware configs and module selection.

# 2. Structure

```text
modules/
├── core/       # Global invariants
├── hardware/   # Hardware abstractions
├── desktop/    # GUI environments
├── programs/   # App configurations
└── hosts/      # Machine definitions
```

Follows Dendritic Pattern

# 3. Data and Dependency Flow

Privacy data injects from external repository (`inputs.privacy`). Data routes into typed `config.my.operator` and `config.my.host` APIs. Downstream modules consume `config.my.*` options.

# 4. Boundaries

Hosts assemble modules. Modules expose `my.*` options. Modules do not import other modules directly.

## TODO: Make cross-component dependencies and integrations explicit

Audit incrementally. The objective is that changing or removing a component
also removes its integrations and that missing required functionality fails
clearly at evaluation time. Do not introduce a general plugin framework.

- Distinguish required dependencies, optional integrations and runtime
  conditions. Use concrete package references (`lib.getExe`, wrapper
  dependencies, `runtimeInputs`) for executable dependencies. These do not
  imply that a corresponding service or NixOS module is enabled.
- Assert actual required roles/services and their configuration where they
  cannot already be guaranteed through explicit composition. Include the
  consumer, missing provider and remedy in the message. Do not assert that a
  package merely exists in nixpkgs, or assert every dependency redundantly.
- Optional integrations should be contributed by the provider or a small
  composition/integration module, enabled only when the relevant components
  are selected. Consumers should receive only their required data or
  fragments, not know the implementation of every optional application.
  Omit unused integration data; do not silently emit broken commands.
- Prefer normal Nix functions, existing typed `my.*` options and native
  module facilities. Introduce an option only if it solves a real ownership,
  composition or override need. Avoid generic registries, one enable
  switch per package, and abstract provider types merely to support
  hypothetical alternatives. Review the boundary rule above: shared
  interfaces and deliberate required imports differ from leaf modules
  implicitly enabling unrelated features.
- **Ghostty / Fish:** move `gssh` and `gkeys` ownership out of the base Fish
  abbreviations and into the selected Ghostty integration. Let Fish consume
  an optional fragment or typed contribution; reuse its existing wrapper
  and initialization machinery. The fragment should not be present on a
  Fish-only/headless host or after selecting a different terminal. Retain
  the interactive/Ghostty runtime guard and the explicit SSH setup; do not
  wrap ordinary SSH or introduce a Ghostty closure dependency for headless
  Fish. Audit other Fish aliases against their actual installed tools.
- **Hyprland / applications:** extend the existing composition in
  `packages/hyprland/desktop.nix`, not a parallel application registry.
  Derive launch commands, desktop IDs, package installation, default
  application selection (where configured) and integrations from the same
  selected provider. Audit terminal/file-manager, browser (including Brave
  policies and extensions), calculator, emoji picker and other literal
  commands in bindings, autostart and scripts. Omit optional bindings
  from both the compositor and shortcut search when the action is absent.
  If a role is required by the chosen desktop profile, select its provider
  explicitly or assert an actionable configuration error. Reuse the
  existing AGS integration and extraBindings/extraLayerRules pattern.
- **Hyprland / session locking:** keep the installed session's lock path,
  service, keybindings, idle policy and lock-before-suspend guarantees
  consistent. Treat the lock provider as required for this desktop's
  security policy; never silently disable locking or use an insecure
  fallback. Keep nested preview behavior isolated from host locking.
- **Acceptance:** evaluate both existing hosts and a minimal non-graphical
  Fish configuration (for a future VPS). Test removing an optional
  provider and replacing a chosen application without stale generated
  bindings, shell fragments, launch paths, desktop associations or
  provider-specific policy. Test a missing required provider and verify a
  helpful evaluation error. Check both installed Hyprland and nested
  preview, including shortcut discovery and SSH/non-TTY behavior. Add
  focused evaluation/rendering tests to the existing flake checks; run
  the checks and smoke-test real locking separately.

# 5. Related Documentation

- [DEC-002](DEC-002-external_privacy_repo.md)
- [DEC-004](DEC-004-dendritic_pattern.md)
