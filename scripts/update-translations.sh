#!/bin/sh
# Run from any directory; requires gettext.
set -eu
cd "$(dirname "$0")/.."
version="$(sh packaging/version.sh)"
find app/qml app/src \( -name '*.qml' -o -name '*.cpp' -o -name '*.h' \) -print | LC_ALL=C sort > app/po/POTFILES.in
extract() {
    xgettext --from-code=UTF-8 --kde -ci18n -ki18n:1 -ki18nc:1c,2 -ki18np:1,2 -ki18ncp:1c,2,3 -kki18n:1 -kki18nc:1c,2 \
        --package-name=Athena --package-version="$version" --msgid-bugs-address=https://github.com/niruxx/Athena/issues \
        --copyright-holder='Athena contributors' "$@"
}
grep '\.qml$' app/po/POTFILES.in | extract --language=JavaScript --files-from=- --output=app/po/athena.pot
grep -v '\.qml$' app/po/POTFILES.in | extract --language=C++ --files-from=- --join-existing --output=app/po/athena.pot
for language in $(cat app/po/LINGUAS); do
    if test -f "app/po/$language.po"; then msgmerge --update --backup=none "app/po/$language.po" app/po/athena.pot; fi
done
