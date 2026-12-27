#!/bin/bash
# In a container: runs tst_system's steps as an ordinary user, with the real
# polkit deciding about pkexec.
set -uo pipefail
export LANG=C.UTF-8 QT_QPA_PLATFORM=offscreen ATHENA_SYSTEM_TEST=disposable
RULES=/etc/polkit-1/rules.d/00-athena-test.rules
failed=()

if command -v pacman > /dev/null; then
    DISTRO=arch
    # Everything current, so that a step's own older package is the only update.
    pacman -Syu --noconfirm --needed polkit dbus expect reflector flatpak ostree \
        qt6-base qt6-declarative qt6-svg kirigami qqc2-desktop-style breeze-icons kcolorscheme kconfig kcoreaddons \
        kdbusaddons ki18n kiconthemes kio knotifications kservice kstatusnotifieritem kwindowsystem &> /tmp/setup.log || { tail -n 40 /tmp/setup.log; exit 1; }
else
    DISTRO=fedora
    dnf install -y -q polkit dbus-daemon expect procps-ng util-linux flatpak ostree which 'dnf5-command(copr)' 'dnf5-command(config-manager)' \
        qt6-qtbase-gui qt6-qtdeclarative qt6-qtsvg kf6-kirigami kf6-qqc2-desktop-style breeze-icon-theme \
        kf6-kcolorscheme kf6-kconfig kf6-kcoreaddons kf6-kdbusaddons kf6-ki18n kf6-kiconthemes \
        kf6-kio-widgets kf6-knotifications kf6-kservice kf6-kstatusnotifieritem kf6-kwindowsystem &> /tmp/setup.log || { tail -n 40 /tmp/setup.log; exit 1; }
fi

# As a new Arch installation has it; the container image leaves it out.
if [ $DISTRO = arch ] && ! grep -q multilib /etc/pacman.conf; then
    printf '\n#[multilib]\n#Include = /etc/pacman.d/mirrorlist\n' >> /etc/pacman.conf
fi

useradd -m tester
echo 'tester:correct horse battery' | chpasswd
mkdir -p /run/dbus
# Flatpak asks it about parental controls. It can't start here, which is an
# error; not being installed isn't.
rm -f /usr/share/dbus-1/system-services/org.freedesktop.Accounts.service
dbus-daemon --system --fork
for polkitd in /usr/lib/polkit-1/polkitd /usr/libexec/polkit-1/polkitd; do
    [ -x "$polkitd" ] && { "$polkitd" --no-debug & }
done
# A session bus that starts nothing by itself: there's no desktop here.
cat > /tmp/session.conf <<'BUS'
<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
<busconfig><type>session</type><listen>unix:tmpdir=/tmp</listen><auth>EXTERNAL</auth>
<policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>
BUS
SESSION=(dbus-run-session --config-file=/tmp/session.conf --)
rules() { # allow | password
    if [ "$1" = allow ]; then
        echo 'polkit.addRule(function(action, subject) { if (subject.user == "tester") return polkit.Result.YES; });' > "$RULES"
    else
        echo 'polkit.addAdminRule(function() { return ["unix-user:tester"]; });' > "$RULES"
    fi
    chmod 644 "$RULES"
    sleep 2
}
as_tester() { runuser -u tester -- env HOME=/home/tester USER=tester LOGNAME=tester "$@"; }
wanted() { [ -z "${ATHENA_TEST_ONLY:-}" ] || [[ " $ATHENA_TEST_ONLY " == *" $1 "* ]]; }
step() { # name, steps...
    wanted "$1" || return 0
    echo "=== $*"
    if ! (cd /home/tester && as_tester "${SESSION[@]}" /output/tst_system -maxwarnings 0 "${@}"); then
        failed+=("$*")
    fi
}

# The password prompt. pkttyagent stands in for the desktop's agent, which is
# what draws the window; the check itself is polkit's own.
with_password() { # password, step
    wanted "$2" || return 0
    echo "=== $2, answering the prompt"
    cat > /tmp/agent.exp <<'EXPECT'
set timeout 300
set password [lindex $argv 0]
spawn -noecho pkttyagent --process [lindex $argv 1]
expect {
    "Password: " { sleep 0.3; send "$password\r"; exp_continue }
    eof {}
    timeout {}
}
EXPECT
    rm -f /tmp/athena.pid
    (cd /home/tester && as_tester "${SESSION[@]}" sh -c 'echo $$ > /tmp/athena.pid; exec /output/tst_system -maxwarnings 0 "$0"' "$2") &
    local test=$!
    until [ -s /tmp/athena.pid ]; do sleep 0.1; done
    as_tester expect /tmp/agent.exp "$1" "$(cat /tmp/athena.pid)" &
    wait "$test" || failed+=("$2")
}
# systemd starts this helper otherwise.
chmod u+s /usr/lib/polkit-1/polkit-agent-helper-1
rules password
step noAgent
with_password 'wrong' passwordRefused
with_password 'correct horse battery' passwordAccepted
rules allow

step installReinstallRemove
step unknownPackageFails
step downloads
step capabilities
step refreshesPackageLists
if [ $DISTRO = arch ]; then
    export ATHENA_TEST_GROUP=fprint
    step groups
    ATHENA_TEST_REPOSITORY=multilib step switchesRepositories
    step otherVersionThenFullUpdate
    pacman -S --noconfirm --asdeps sl &> /dev/null
    ATHENA_TEST_ORPHAN=sl step unusedDependencies
    step ranksMirrors
    step catalogSupport
    step buildTools
    ATHENA_TEST_AUR=yay step aurHelper
    ATHENA_TEST_AUR=paru-bin step aurHelper
else
    export ATHENA_TEST_GROUP="${ATHENA_TEST_GROUP:-editors}"
    step groups
    ATHENA_TEST_REPOSITORY=updates-testing step switchesRepositories
    step updatesOneThenAll
    dnf install -y -q sl &> /dev/null && dnf mark dependency -y sl &> /dev/null
    ATHENA_TEST_ORPHAN=sl step unusedDependencies
    step fastestMirror
    step catalogSupport
    ATHENA_TEST_SUPPORT='snap install' step support
    wanted support && { [ -L /snap ] || failed+=("snap link"); }
    ATHENA_TEST_SUPPORT='snap remove' step support
fi
step packageCache

# An application and its runtime, exported by hand: nothing to download.
F=/srv/flatpak
mkdir -p $F/app/files/bin $F/runtime/usr
printf '[Application]\nname=org.example.Athena\nruntime=org.example.Runtime/%s/1\n' "$(uname -m)" > $F/app/metadata
printf '[Runtime]\nname=org.example.Runtime\nruntime=org.example.Runtime/%s/1\n' "$(uname -m)" > $F/runtime/metadata
mkdir -p $F/app/export $F/runtime/files
flatpak build-export --runtime $F/repo $F/runtime 1 &> /dev/null
mkdir -p $F/app/files/share/app-info/xmls
gzip > $F/app/files/share/app-info/xmls/org.example.Athena.xml.gz <<'XML'
<components version="0.8" origin="flatpak"><component type="desktop"><id>org.example.Athena</id><name>Athena Example</name><summary>Made for a test</summary><bundle type="flatpak">app/org.example.Athena/x86_64/stable</bundle></component></components>
XML
for branch in stable beta; do flatpak build-export $F/repo $F/app $branch &> /dev/null; done
flatpak build-update-repo $F/repo &> /dev/null
if [ -e $F/repo/config ]; then
    as_tester flatpak remote-add --user --no-gpg-verify athenatest file://$F/repo
    step flatpaks
else
    failed+=("creating the Flatpak repository")
fi
ATHENA_TEST_SUPPORT='flatpak remove' step support
ATHENA_TEST_SUPPORT='flatpak install' step support

# An empty repository of each kind.
mkdir -p /srv/athenatest
if [ $DISTRO = arch ]; then
    # Unsigned databases are only read where the user allows them.
    (cd /srv/athenatest && repo-add -q athenatest.db.tar.gz &> /dev/null)
else
    dnf install -y -q createrepo_c &> /dev/null && createrepo_c -q /srv/athenatest &> /dev/null
    ATHENA_TEST_COPR=atim/starship step addsCopr
fi
step addsRepository

echo
if [ ${#failed[@]} -gt 0 ]; then
    printf 'FAILED: %s\n' "${failed[@]}"
    exit 1
fi
echo "Every step passed on $DISTRO."
