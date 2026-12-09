# libpearl-i18n

Dependency-free internationalization primitives — **pure Zig std, no GTK**:

- `catalog` — validated GNU MO catalog parser.
- `format` — bounded named-placeholder message formatting.
- `locale` — locale policy (canonicalization, preference resolution).
- `plural` — gettext plural-expression interpreter.

Both the GTK presentation library (libpearl / Pearl) and the **GTK-free
translations build** depend on this package, which is why it carries no GTK
dependency. It is the Zig-native analogue of gettext's libintl primitives; the
runtime orchestration (domain registry, init, lookup) lives in Pearl.

## Build

```sh
zig build test
```

Requires Zig 0.17.1 only.
