# Translating Athena

The catalogs are gettext files for the `athena` domain. English is the fallback, so a
partial translation works. Package descriptions and package manager output keep their
own language.

To update the catalogs after changing text in the application:

```
sh scripts/update-translations.sh
```

To add a language, for example French:

1. `msginit --input=app/po/athena.pot --locale=fr --output-file=app/po/fr.po`
2. Add `fr` to `app/po/LINGUAS`.
3. Translate, then check: `msgfmt --check --check-format app/po/fr.po -o /dev/null`

Keep `%1`, `%2` and so on; their order can change. Don't translate package names.
The build compiles and installs every language in `LINGUAS`.
