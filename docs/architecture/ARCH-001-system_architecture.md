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

Hosts select major profiles and configure hardware. Shared schemas and
deliberate, required module imports are allowed. Importing an interface must
not silently enable an unrelated profile. In particular, importing
`core-identity` exposes typed data without loading privacy credentials or
creating the operator. `core-privacy` and `core-operator` supply that data and
account separately. `core-unfree` is the shared package allowlist interface,
each provider contributes its own required entries.

## Component dependencies and integrations

Use three distinct contracts:

| Kind     | Contract                                                                                                                                                        | Example                                                                                        |
| -------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------- |
| Required | Explicit import, concrete package reference, or assertion against the effective NixOS configuration. Fail with a remedy, not a fallback that breaks the policy. | Hyprland's configured lock and idle services, operator user, VPN's NetworkManager and resolved |
| Optional | The selected provider contributes the package, launch command, integration or native option. Omit it when absent.                                               | Brave policies, Ghostty shortcuts, Git/editor abbreviations, media keys                        |
| Runtime  | Check availability or state where it cannot be known declaratively.                                                                                             | Terminal session capabilities, fzf Git commands, notification daemon, connected displays       |

A package in nixpkgs is not evidence of an enabled service. Use native module
options when available. Only introduce a custom option when the configuration
really needs a separate interface. Avoid a universal application registry,
parallel enable flags, and abstractions that are only useful for hypothetical
alternatives.

### Desktop composition

`packages/hyprland/desktop.nix` is the shared selection point for both the
installed desktop and nested preview. Its terminal is required; browser,
terminal-based file manager, calculator and emoji picker are optional
(`null` removes that role). Each selected provider supplies only the
information needed by the composition. For example, to change terminal, edit
the default selection in that file:

```nix
terminal ? {
  id = "foot";
  package = pkgs.foot;
  desktopId = "foot.desktop";
},
browser ? null,
```

The terminal record supplies a real XDG terminal desktop ID and a short ID
for the generated file manager desktop entry. The browser record supplies
its package and desktop ID; optional `unfree` entries contribute to the
allowlist. A browser provider with a `braveConfig` contribution owns its
native installation (Brave uses `programs.brave` for the configured
package, extensions and policies). Hyprland merges that contribution only
when enabled and excludes that browser from its own installed package list.
The preview still includes the selected browser package and writes its own
XDG MIME defaults but uses the host's system-wide managed browser policies.

### Hardware

Hardware profiles contribute their own drivers, permissions and service
settings. Missing monitor/battery/GPU/hibernation information means the
normal/default non-specialized behavior. Keep the explicit boot security
and hibernation assertions; do not infer actual guarantees from a package.

# 5. Related Documentation

- [DEC-002](DEC-002-external_privacy_repo.md)
- [DEC-004](DEC-004-dendritic_pattern.md)
