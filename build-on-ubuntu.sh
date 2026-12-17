#!/bin/bash
export PATH=$PATH:/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin
TZ='UTC'; export TZ
umask 022
LDFLAGS='-Wl,-z,relro -Wl,--as-needed -Wl,-z,now'
export LDFLAGS
###############################################################################
_strip_files() {
    if ! CURRENT_DIR=$(pwd -P) || [[ $CURRENT_DIR == / ]]; then
        printf '\n\e[01;31m%s\n%s\e[m\n\n' "Invalid or root directory" "quit"
        exit 1
    fi
    rm -fr lib64 lib
    chown -R root:root ./
    find usr/ -type f -iname '*.la' -delete
    if [[ -d usr/share/man ]]; then
        find -L usr/share/man/ -type l -exec rm -f '{}' \;
        find usr/share/man/ -type f -iname '*.[1-9]' -exec gzip -f -9 '{}' \;
        find -L usr/share/man/ -type l | while read file; do ln -sf "$(readlink -s "${file}").gz" "${file}.gz" ; done
        find -L usr/share/man/ -type l -exec rm -f '{}' \;
    fi
    for libroot in usr/lib/x86_64-linux-gnu/ usr/lib64/; do
        [[ -d "$libroot" ]] || continue
        find "$libroot" -type f \( -iname '*.so' -or -iname '*.so.*' \) | xargs --no-run-if-empty -I '{}' chmod 0755 '{}'
        find "$libroot" -type f -iname 'lib*.so*' -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, not stripped.*/\1/p' | xargs --no-run-if-empty -I '{}' strip '{}'
        find "$libroot" -type f -iname '*.so' -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, not stripped.*/\1/p' | xargs --no-run-if-empty -I '{}' strip '{}'
    done
    for binroot in usr/sbin/ usr/bin/; do
        [[ -d "$binroot" ]] || continue
        find "$binroot" -type f -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, not stripped.*/\1/p' | xargs --no-run-if-empty -I '{}' strip '{}'
    done
    libroot=''
    binroot=''
}
###############################################################################
install_zlib() {
    /sbin/ldconfig
	local CC=gcc; export CC
    local CXX=g++; export CXX
    set -euo pipefail
    local _tmp_dir="$(mktemp -d)"
    cd "${_tmp_dir}"
    _zlib_ver="$(wget -qO- 'https://github.com/madler/zlib/releases' | grep -i 'zlib/releases/tag/v' | sed 's|"|\n|g' | grep -i 'zlib/releases/tag/v' | sed 's|.*[Vv]||g' | sort -V | tail -n 1)"
    wget -c -t 9 -T 9 "https://github.com/madler/zlib/releases/download/v${_zlib_ver}/zlib-${_zlib_ver}.tar.gz"
    tar -xof zlib*.tar*
    sleep 1
    rm -f zlib*.tar*
    cd zlib*
    ./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu --includedir=/usr/include --64
    make -j$(nproc --all) all
    rm -fr /tmp/zlib
    make DESTDIR=/tmp/zlib install
    cd /tmp/zlib
    _strip_files
    install -m 0755 -d "${_private_dir}"
    cp -af usr/lib/x86_64-linux-gnu/*.so* "${_private_dir}"/
    /bin/rm -f /usr/lib/x86_64-linux-gnu/libz.so*
    /bin/rm -f /usr/lib/x86_64-linux-gnu/libz.a
    sleep 1
    /bin/cp -afr * /
    sleep 1
    cd /tmp
    rm -fr "${_tmp_dir}"
    rm -fr /tmp/zlib
    /sbin/ldconfig
	export _zlib_ver
}
###############################################################################
install_sqlite() {
    /sbin/ldconfig
	local CC=gcc; export CC
    local CXX=g++; export CXX
    set -euo pipefail
    local _tmp_dir="$(mktemp -d)"
    cd "${_tmp_dir}"
    _sqlite_path="$(wget -qO- 'https://www.sqlite.org/download.html' | grep -i '20[2-9][4-9]/sqlite-autoconf-[1-9]' | sed 's|,|\n|g' | grep -i '^20[2-9][4-9]/sqlite-autoconf-[1-9]')"
    wget -c -t 9 -T 9 "https://www.sqlite.org/${_sqlite_path}"
    tar -xof sqlite*.tar*
    sleep 1
    rm -f sqlite*.tar*
    cd sqlite*
    sed 's|http://|https://|g' -i configure shell.c sqlite3.1 sqlite3.c sqlite3.h sqlite3.rc
    sed 's|^LDFLAGS.rpath = .*|LDFLAGS.rpath =|g' -i Makefile.in
    ./configure \
    --enable-shared --enable-static \
    --all --enable-math --enable-json --enable-load-extension \
    --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu --includedir=/usr/include --sysconfdir=/etc
    make -j$(nproc --all) all
    rm -fr /tmp/sqlite
    make install DESTDIR=/tmp/sqlite
    cd /tmp/sqlite
    _strip_files
    install -m 0755 -d "${_private_dir}"
    cp -af usr/lib/x86_64-linux-gnu/*.so* "${_private_dir}"/
    /bin/rm -f /usr/lib/x86_64-linux-gnu/libsqlite3.*
    sleep 1
    /bin/cp -afr * /
    sleep 1
    cd /tmp
    rm -fr "${_tmp_dir}"
    rm -fr /tmp/sqlite
    /sbin/ldconfig
	_sqlite_ver="$(echo ${_sqlite_path} | sed -E 's|.*sqlite-autoconf-([0-9])([0-9]{2})([0-9]{2})00.*|\1.\2.\3|' | sed -E 's/\.0*([0-9]+)$/.\1/')"
	export _sqlite_ver
}
###############################################################################
install_libgpg_error() {
    /sbin/ldconfig
	local CC=gcc; export CC
    local CXX=g++; export CXX
    set -euo pipefail
    local _tmp_dir="$(mktemp -d)"
    cd "${_tmp_dir}"
    _libgpg_error_ver=$(wget -qO- "https://gnupg.org/ftp/gcrypt/libgpg-error/" | grep -i libgpg-error | sed -n 's/.*href="\([^"]*\.tar\.bz2\)".*/\1/p' | grep -v -- '-qt' | sort -V | tail -1 | sed -e 's|.*libgpg-error-||g' -e 's|\.tar.*||g')
    wget -c -t 9 -T 9 "https://gnupg.org/ftp/gcrypt/libgpg-error/libgpg-error-${_libgpg_error_ver}.tar.bz2"
    sleep 1
    tar -xof libgpg-error*.tar*
    sleep 1
    rm -f libgpg-error*.tar*
    cd libgpg-error*
    ./configure --build=x86_64-linux-gnu --host=x86_64-linux-gnu \
    --enable-shared --enable-static \
    --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu --includedir=/usr/include --sysconfdir=/etc
    make -j$(nproc --all) all
    rm -fr /tmp/libgpg-error
    make install DESTDIR=/tmp/libgpg-error
    cd /tmp/libgpg-error
    install -m 0755 -d usr/include/x86_64-linux-gnu
    mv -v -f usr/include/gpg-error.h usr/include/x86_64-linux-gnu/
    mv -v -f usr/include/gpgrt.h usr/include/x86_64-linux-gnu/
    ln -svf x86_64-linux-gnu/gpg-error.h usr/include/gpg-error.h
    ln -svf x86_64-linux-gnu/gpgrt.h usr/include/gpgrt.h
    _strip_files
    install -m 0755 -d "${_private_dir}"
    cp -af usr/lib/x86_64-linux-gnu/*.so* "${_private_dir}"/
	/bin/rm -f /usr/include/x86_64-linux-gnu/gpg-error.h /usr/include/gpg-error.h /usr/include/x86_64-linux-gnu/gpgrt.h /usr/include/gpgrt.h
    sleep 1
    /bin/cp -afr * /
    sleep 1
    rm -fr usr/lib/x86_64-linux-gnu/gnupg
    sleep 1
    tar -Jcvf /tmp/"libgpg-error_${_libgpg_error_ver}-${_dist_tag}.x86_64.tar.xz" *
    sleep 1
    cd /tmp
    rm -fr "${_tmp_dir}"
    rm -fr /tmp/libgpg-error
    /sbin/ldconfig
    export _libgpg_error_ver
}
###############################################################################
install_libassuan() {
    /sbin/ldconfig
	local CC=gcc; export CC
    local CXX=g++; export CXX
    set -euo pipefail
    local _tmp_dir="$(mktemp -d)"
    cd "${_tmp_dir}"
    _libassuan_ver=$(wget -qO- "https://gnupg.org/ftp/gcrypt/libassuan/" | grep -i libassuan | sed -n 's/.*href="\([^"]*\.tar\.bz2\)".*/\1/p' | grep -v -- '-qt' | sort -V | tail -1 | sed -e 's|.*libassuan-||g' -e 's|\.tar.*||g')
    wget -c -t 9 -T 9 "https://gnupg.org/ftp/gcrypt/libassuan/libassuan-${_libassuan_ver}.tar.bz2"
    sleep 1
    tar -xof libassuan*.tar*
    sleep 1
    rm -f libassuan*.tar*
    cd libassuan-*
    ./configure --build=x86_64-linux-gnu --host=x86_64-linux-gnu \
    --enable-shared --enable-static \
    --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu --includedir=/usr/include --sysconfdir=/etc
    make -j$(nproc --all) all
    rm -fr /tmp/libassuan
    make install DESTDIR=/tmp/libassuan
    cd /tmp/libassuan
    _strip_files
    install -m 0755 -d "${_private_dir}"
    cp -af usr/lib/x86_64-linux-gnu/*.so* "${_private_dir}"/
    sleep 1
    /bin/cp -afr * /
    sleep 1
    rm -fr usr/lib/x86_64-linux-gnu/gnupg
    sleep 1
    tar -Jcvf /tmp/"libassuan-${_libassuan_ver}-${_dist_tag}.x86_64.tar.xz" *
    sleep 1
    cd /tmp
    rm -fr "${_tmp_dir}"
    rm -fr /tmp/libassuan
    /sbin/ldconfig
    export _libassuan_ver
}
###############################################################################
install_libksba() {
    /sbin/ldconfig
	local CC=gcc; export CC
    local CXX=g++; export CXX
    set -euo pipefail
    local _tmp_dir="$(mktemp -d)"
    cd "${_tmp_dir}"
    _libksba_ver=$(wget -qO- "https://gnupg.org/ftp/gcrypt/libksba/" | grep -i libksba | sed -n 's/.*href="\([^"]*\.tar\.bz2\)".*/\1/p' | grep -v -- '-qt' | sort -V | tail -1 | sed -e 's|.*libksba-||g' -e 's|\.tar.*||g')
    wget -c -t 9 -T 9 "https://gnupg.org/ftp/gcrypt/libksba/libksba-${_libksba_ver}.tar.bz2"
    sleep 1
    tar -xof libksba*.tar*
    sleep 1
    rm -f libksba*.tar*
    cd libksba*
    ./configure --build=x86_64-linux-gnu --host=x86_64-linux-gnu \
    --enable-shared --enable-static \
    --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu --includedir=/usr/include --sysconfdir=/etc
    make -j$(nproc --all) all
    rm -fr /tmp/libksba
    make install DESTDIR=/tmp/libksba
    cd /tmp/libksba
    _strip_files
    install -m 0755 -d "${_private_dir}"
    cp -af usr/lib/x86_64-linux-gnu/*.so* "${_private_dir}"/
    sleep 1
    /bin/cp -afr * /
    sleep 1
    rm -fr usr/lib/x86_64-linux-gnu/gnupg
    sleep 1
    tar -Jcvf /tmp/"libksba-${_libksba_ver}-${_dist_tag}.x86_64.tar.xz" *
    sleep 1
    cd /tmp
    rm -fr "${_tmp_dir}"
    rm -fr /tmp/libksba
    /sbin/ldconfig
    export _libksba_ver
}
###############################################################################
install_npth() {
    /sbin/ldconfig
	local CC=gcc; export CC
    local CXX=g++; export CXX
    set -euo pipefail
    local _tmp_dir="$(mktemp -d)"
    cd "${_tmp_dir}"
    _npth_ver=$(wget -qO- "https://gnupg.org/ftp/gcrypt/npth/" | grep -i npth | sed -n 's/.*href="\([^"]*\.tar\.bz2\)".*/\1/p' | grep -v -- '-qt' | sort -V | tail -1 | sed -e 's|.*npth-||g' -e 's|\.tar.*||g')
    wget -c -t 9 -T 9 "https://gnupg.org/ftp/gcrypt/npth/npth-${_npth_ver}.tar.bz2"
    sleep 1
    tar -xof npth*.tar*
    sleep 1
    rm -f npth*.tar*
    cd npth-*
    ./configure --build=x86_64-linux-gnu --host=x86_64-linux-gnu \
    --enable-shared --enable-static \
    --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu --includedir=/usr/include --sysconfdir=/etc \
    --enable-install-npth-config
    make -j$(nproc --all) all
    rm -fr /tmp/npth
    make install DESTDIR=/tmp/npth
    cd /tmp/npth
    _strip_files
    install -m 0755 -d "${_private_dir}"
    cp -af usr/lib/x86_64-linux-gnu/*.so* "${_private_dir}"/
    sleep 1
    /bin/cp -afr * /
    sleep 1
    rm -fr usr/lib/x86_64-linux-gnu/gnupg
    sleep 1
    tar -Jcvf /tmp/"npth-${_npth_ver}-${_dist_tag}.x86_64.tar.xz" *
    sleep 1
    cd /tmp
    rm -fr "${_tmp_dir}"
    rm -fr /tmp/npth
    /sbin/ldconfig
    export _npth_ver
}
###############################################################################
install_libgcrypt() {
    /sbin/ldconfig
	local CC=gcc; export CC
    local CXX=g++; export CXX
    set -euo pipefail
    local _tmp_dir="$(mktemp -d)"
    cd "${_tmp_dir}"
    _libgcrypt_ver=$(wget -qO- "https://gnupg.org/ftp/gcrypt/libgcrypt/" | grep -i libgcrypt | sed -n 's/.*href="\([^"]*\.tar\.bz2\)".*/\1/p' | grep -v -- '-qt' | sort -V | tail -1 | sed -e 's|.*libgcrypt-||g' -e 's|\.tar.*||g')
    wget -c -t 9 -T 9 "https://gnupg.org/ftp/gcrypt/libgcrypt/libgcrypt-${_libgcrypt_ver}.tar.bz2"
    sleep 1
    tar -xof libgcrypt*.tar*
    sleep 1
    rm -f libgcrypt*.tar*
    cd libgcrypt*
    ./configure --build=x86_64-linux-gnu --host=x86_64-linux-gnu \
    --enable-shared --enable-static \
    --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu --includedir=/usr/include --sysconfdir=/etc
    make -j$(nproc --all) all
    rm -fr /tmp/libgcrypt
    make install DESTDIR=/tmp/libgcrypt
    cd /tmp/libgcrypt
    _strip_files
    install -m 0755 -d "${_private_dir}"
    cp -af usr/lib/x86_64-linux-gnu/*.so* "${_private_dir}"/
    sleep 1
    /bin/cp -afr * /
    sleep 1
    rm -fr usr/lib/x86_64-linux-gnu/gnupg
    sleep 1
    tar -Jcvf /tmp/"libgcrypt-${_libgcrypt_ver}-${_dist_tag}.x86_64.tar.xz" *
    sleep 1
    cd /tmp
    rm -fr "${_tmp_dir}"
    rm -fr /tmp/libgcrypt
    /sbin/ldconfig
    export _libgcrypt_ver
}
###############################################################################
install_ntbtls() {
    /sbin/ldconfig
	local CC=gcc; export CC
    local CXX=g++; export CXX
    set -euo pipefail
    local _tmp_dir="$(mktemp -d)"
    cd "${_tmp_dir}"
    _ntbtls_ver=$(wget -qO- "https://gnupg.org/ftp/gcrypt/ntbtls/" | grep -i ntbtls | sed -n 's/.*href="\([^"]*\.tar\.bz2\)".*/\1/p' | grep -v -- '-qt' | sort -V | tail -1 | sed -e 's|.*ntbtls-||g' -e 's|\.tar.*||g')
    wget -c -t 9 -T 9 "https://gnupg.org/ftp/gcrypt/ntbtls/ntbtls-${_ntbtls_ver}.tar.bz2"
    sleep 1
    tar -xof ntbtls*.tar*
    sleep 1
    rm -f ntbtls*.tar*
    cd ntbtls*
    ./configure --build=x86_64-linux-gnu --host=x86_64-linux-gnu \
    --enable-shared --enable-static \
    --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu --includedir=/usr/include --sysconfdir=/etc
    make -j$(nproc --all) all
    rm -fr /tmp/ntbtls
    make install DESTDIR=/tmp/ntbtls
    cd /tmp/ntbtls
    _strip_files
    install -m 0755 -d "${_private_dir}"
    cp -af usr/lib/x86_64-linux-gnu/*.so* "${_private_dir}"/
    sleep 1
    /bin/cp -afr * /
    sleep 1
    rm -fr usr/lib/x86_64-linux-gnu/gnupg
    sleep 1
    tar -Jcvf /tmp/"ntbtls-${_ntbtls_ver}-${_dist_tag}.x86_64.tar.xz" *
    sleep 1
    cd /tmp
    rm -fr "${_tmp_dir}"
    rm -fr /tmp/ntbtls
    /sbin/ldconfig
    export _ntbtls_ver
}
###############################################################################
install_pinentry() {
    /sbin/ldconfig
	local CC=gcc; export CC
    local CXX=g++; export CXX
    set -euo pipefail
    local _tmp_dir="$(mktemp -d)"
    cd "${_tmp_dir}"
    _pinentry_ver=$(wget -qO- "https://gnupg.org/ftp/gcrypt/pinentry/" | grep -i pinentry | sed -n 's/.*href="\([^"]*\.tar\.bz2\)".*/\1/p' | grep -v -- '-qt' | sort -V | tail -1 | sed -e 's|.*pinentry-||g' -e 's|\.tar.*||g')
    wget -c -t 9 -T 9 "https://gnupg.org/ftp/gcrypt/pinentry/pinentry-${_pinentry_ver}.tar.bz2"
    sleep 1
    tar -xof pinentry*.tar*
    sleep 1
    rm -f pinentry*.tar*
    cd pinentry-*
    ./configure --build=x86_64-linux-gnu --host=x86_64-linux-gnu \
    --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu --includedir=/usr/include --sysconfdir=/etc
    make -j$(nproc --all) all
    rm -fr /tmp/pinentry
    make install DESTDIR=/tmp/pinentry
    cd /tmp/pinentry
    _strip_files
    sleep 1
    /bin/cp -afr * /
    sleep 1
    if [[ -d usr/sbin ]]; then
        find usr/sbin/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, .*stripped.*/\1/p' | xargs --no-run-if-empty -I '{}' patchelf --force-rpath --add-rpath '$ORIGIN/../lib/x86_64-linux-gnu/gnupg/private' '{}'
    fi
    if [[ -d usr/bin ]]; then
        find usr/bin/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, .*stripped.*/\1/p' | xargs --no-run-if-empty -I '{}' patchelf --force-rpath --add-rpath '$ORIGIN/../lib/x86_64-linux-gnu/gnupg/private' '{}'
    fi
    sleep 1
    tar -Jcvf /tmp/"pinentry-${_pinentry_ver}-${_dist_tag}.x86_64.tar.xz" *
    sleep 1
    cd /tmp
    rm -fr "${_tmp_dir}"
    rm -fr /tmp/pinentry
    /sbin/ldconfig
    export _pinentry_ver
}
###############################################################################

set -euo pipefail

case "$(sed -n 's/^VERSION_ID="\([^"]*\)"/\1/p' /etc/os-release)" in
    22.04) _dist_tag=ub2204 ;;
    24.04) _dist_tag=ub2404 ;;
	26.04) _dist_tag=ub2604 ;;
    *) echo "Unsupported Ubuntu version"; exit 1 ;;
esac
export _dist_tag

rm -fr /usr/lib/x86_64-linux-gnu/gnupg/private
_private_dir='usr/lib/x86_64-linux-gnu/gnupg/private'

install_zlib
install_sqlite
install_libgpg_error
install_libassuan
install_libksba
install_npth
install_libgcrypt
install_ntbtls
install_pinentry

/sbin/ldconfig
CC=gcc; export CC
CXX=g++; export CXX
_tmp_dir="$(mktemp -d)"
cd "${_tmp_dir}"
_gnupg_ver=$(wget -qO- "https://gnupg.org/ftp/gcrypt/gnupg/" | grep -i gnupg | sed -n 's/.*href="\([^"]*\.tar\.bz2\)".*/\1/p' | grep -v -- '-qt' | sort -V | tail -1 | sed -e 's|.*gnupg-||g' -e 's|\.tar.*||g')
wget -c -t 9 -T 9 "https://gnupg.org/ftp/gcrypt/gnupg/gnupg-${_gnupg_ver}.tar.bz2"
sleep 1
tar -xof gnupg*.tar*
sleep 1
rm -f gnupg*.tar*
cd gnupg*
./configure \
--build=x86_64-linux-gnu \
--host=x86_64-linux-gnu \
--enable-wks-tools \
--enable-g13 \
--enable-build-timestamp \
--enable-key-cache=51200 \
--enable-large-secmem \
--prefix=/usr \
--libexecdir=/usr/lib/gnupg \
--libdir=/usr/lib/x86_64-linux-gnu \
--includedir=/usr/include \
--sysconfdir=/etc \
--localstatedir=/var \
--docdir=/usr/share/doc/gnupg2
make -j$(nproc --all) all
rm -fr /tmp/gnupg
make install DESTDIR=/tmp/gnupg
cd /tmp/gnupg
install -m 0755 -d etc/gnupg
###############################################################################
cat > etc/gnupg/load_gpg-agent.sh <<'EOF'
[[ -d ~/.gnupg ]] || ( gpg --list-secret-keys >/dev/null 2>&1 || : )
gpgconf --launch gpg-agent >/dev/null 2>&1
# gpg ssh authenticate
export SSH_AUTH_SOCK="$(gpgconf --list-dirs agent-ssh-socket)"
# fix "gpg: problem with the agent: Inappropriate ioctl for device"
export GPG_TTY="$(tty)"
echo UPDATESTARTUPTTY | gpg-connect-agent >/dev/null 2>&1
# required for gpgv1
export GPG_AGENT_INFO="$(gpgconf --list-dirs agent-socket):0:1"
# create sshcontrol file in ~/.gnupg/
[[ -f ~/.gnupg/sshcontrol ]] || ( ssh-add -L >/dev/null 2>&1 || : )
# "gpg: agent_genkey failed: Permission denied"
# "Key generation failed: Permission denied"
# fix Permission denied issues in root user
chown root:tty "$(tty)" >/dev/null 2>&1 || : 
EOF
###############################################################################
cat > etc/gnupg/gpg.conf <<'EOF'
keyserver hkps://keyserver.ubuntu.com
display-charset utf-8
utf8-strings
expert
no-comments
no-emit-version
no-greeting
no-symkey-cache
keyid-format 0xlong
with-subkey-fingerprint
personal-digest-preferences SHA512 SHA384 SHA256 SHA224
personal-cipher-preferences AES256 AES192 AES
personal-compress-preferences ZLIB BZIP2 ZIP Uncompressed
default-preference-list SHA512 SHA384 SHA256 SHA224 AES256 AES192 AES ZLIB BZIP2 ZIP Uncompressed
cipher-algo AES256
digest-algo SHA512
cert-digest-algo SHA512
disable-cipher-algo IDEA
disable-cipher-algo 3DES
disable-cipher-algo CAST5
disable-cipher-algo BLOWFISH
disable-cipher-algo TWOFISH
disable-pubkey-algo ELG
disable-pubkey-algo DSA
weak-digest SHA1
s2k-cipher-algo AES256
s2k-digest-algo SHA512
require-cross-certification
require-secmem
list-options show-uid-validity
verify-options show-uid-validity
force-ocb
no-auto-key-upload
trust-model tofu+pgp
EOF
###############################################################################
cat > etc/gnupg/gpg-agent.conf <<'EOF'
#pinentry-program /usr/bin/pinentry-curses
pinentry-timeout 300
default-cache-ttl 0
max-cache-ttl 0
enable-ssh-support
EOF
###############################################################################
cat > etc/gnupg/dirmngr.conf <<'EOF'
#keyserver hkps://pgp.mit.edu
keyserver hkps://keyserver.ubuntu.com
EOF
###############################################################################
#cat > etc/gnupg/common.conf <<'EOF'
#use-keyboxd
#EOF
###############################################################################
cat > etc/gnupg/.install.txt <<'EOF'
cd "$(dirname "$0")"
rm -f /etc/profile.d/load_gpg-agent.sh
sed -e '/\/etc\/gnupg\/load_gpg-agent.sh/d' -i ~/.bashrc
install -c -m 0644 load_gpg-agent.sh /etc/profile.d/
echo '[[ -f /etc/gnupg/load_gpg-agent.sh ]] && source /etc/gnupg/load_gpg-agent.sh' >> ~/.bashrc
EOF
###############################################################################
chmod 0644 etc/gnupg/load_gpg-agent.sh
chmod 0644 etc/gnupg/gpg.conf
chmod 0644 etc/gnupg/gpg-agent.conf
#chmod 0644 etc/gnupg/common.conf
chmod 0644 etc/gnupg/dirmngr.conf
chmod 0644 etc/gnupg/.install.txt
###############################################################################
_strip_files
install -m 0755 -d usr/lib/x86_64-linux-gnu/gnupg
cp -afr /"${_private_dir}" usr/lib/x86_64-linux-gnu/gnupg/
if [[ -d usr/sbin ]]; then
    find usr/sbin/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, .*stripped.*/\1/p' | xargs --no-run-if-empty -I '{}' patchelf --force-rpath --add-rpath '$ORIGIN/../lib/x86_64-linux-gnu/gnupg/private' '{}'
fi
if [[ -d usr/bin ]]; then
    find usr/bin/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, .*stripped.*/\1/p' | xargs --no-run-if-empty -I '{}' patchelf --force-rpath --add-rpath '$ORIGIN/../lib/x86_64-linux-gnu/gnupg/private' '{}'
fi
if [[ -d usr/lib/gnupg ]]; then
    find usr/lib/gnupg/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\):[  ]*ELF.*, not stripped.*/\1/p' | xargs --no-run-if-empty -I '{}' strip '{}'
    find usr/lib/gnupg/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\): .*ELF.*, .*stripped.*/\1/p' | xargs --no-run-if-empty -I '{}' patchelf --force-rpath --add-rpath '$ORIGIN/../../lib/x86_64-linux-gnu/gnupg/private' '{}'
fi
if [[ -d usr/lib/x86_64-linux-gnu/gnupg/private ]]; then
    find usr/lib/x86_64-linux-gnu/gnupg/private/ -type f -exec file '{}' \; | sed -n -e 's/^\(.*\): .*ELF.*, .*stripped.*/\1/p' | \
      grep -vE 'libz\.so|libsqlite' | \
      xargs --no-run-if-empty -I '{}' patchelf --force-rpath --add-rpath '$ORIGIN' '{}'
fi
ln -svf gpg.1.gz usr/share/man/man1/gpg2.1.gz
ln -svf gpgv.1.gz usr/share/man/man1/gpgv2.1.gz
ln -svf gpg usr/bin/gpg2
ln -svf gpgv usr/bin/gpgv2
[ -f usr/sbin/gpg-zip ] && mv -f usr/sbin/gpg-zip usr/bin/
_gpg_ver="$(./usr/bin/gpg --version 2>&1 | grep -i '^gpg (GnuPG)' | awk '{print $3}')"
echo
sleep 1
/bin/cp -afr * /
sleep 1
tar -Jcvf /tmp/"gnupg-${_gpg_ver}-${_dist_tag}.x86_64.tar.xz" *
sleep 1
cd /tmp
rm -fr "${_tmp_dir}"
rm -fr /tmp/gnupg
/sbin/ldconfig

rm -fr /tmp/_out && mkdir -p /tmp/_out/gnupg-bundle && mv -v /tmp/*.tar* /tmp/_out/gnupg-bundle/
cd /tmp/_out/gnupg-bundle

###############################################################################
cat > .install-gnupg-bundle.txt <<'EOF'
gpgconf --kill all >/dev/null 2>&1 || true
pkill dirmngr >/dev/null 2>&1 || true
pkill gpg-agent >/dev/null 2>&1 || true
/bin/rm -fr /etc/gnupg /usr/lib/x86_64-linux-gnu/gnupg/private
sleep 1
/bin/ls -1 *.tar.xz | xargs -I '{}' tar -xof '{}' -C /
sleep 1
/sbin/ldconfig
bash /etc/gnupg/.install.txt
bash /etc/gnupg/load_gpg-agent.sh
EOF

cat > .delete-gpg-agent-user-socket.txt <<'EOF'
systemctl --user stop gpg-agent-browser.socket >/dev/null 2>&1
systemctl --user stop gpg-agent-extra.socket >/dev/null 2>&1
systemctl --user stop gpg-agent-ssh.socket >/dev/null 2>&1
systemctl --user stop gpg-agent.service >/dev/null 2>&1
systemctl --user stop gpg-agent.socket >/dev/null 2>&1
systemctl --user stop dirmngr.service >/dev/null 2>&1
systemctl --user stop dirmngr.socket >/dev/null 2>&1
systemctl --user disable gpg-agent-browser.socket >/dev/null 2>&1
systemctl --user disable gpg-agent-extra.socket >/dev/null 2>&1
systemctl --user disable gpg-agent-ssh.socket >/dev/null 2>&1
systemctl --user disable gpg-agent.service >/dev/null 2>&1
systemctl --user disable gpg-agent.socket >/dev/null 2>&1
systemctl --user disable dirmngr.service >/dev/null 2>&1
systemctl --user disable dirmngr.socket >/dev/null 2>&1
gpgconf --kill all >/dev/null 2>&1 || true
pkill dirmngr >/dev/null 2>&1 || true
pkill gpg-agent >/dev/null 2>&1 || true
/bin/rm -f /usr/lib/systemd/user/gpg-agent-browser.socket
/bin/rm -f /usr/lib/systemd/user/gpg-agent-extra.socket
/bin/rm -f /usr/lib/systemd/user/gpg-agent-ssh.socket
/bin/rm -f /usr/lib/systemd/user/gpg-agent.service
/bin/rm -f /usr/lib/systemd/user/gpg-agent.socket
/bin/rm -f /usr/lib/systemd/user/dirmngr.service
/bin/rm -f /usr/lib/systemd/user/dirmngr.socket
systemctl --user daemon-reload >/dev/null 2>&1
EOF

cat > .dependencies.txt <<'EOF'
case "$(grep '^VERSION_ID=' /etc/os-release | cut -d '"' -f 2)" in
    26.04)
        apt install -y libc6 libbz2-1.0 libglib2.0-0t64 libldap2 libreadline8t64 libncursesw6 libtinfo6 libusb-1.0-0 libsecret-1-0 tar xz-utils
        ;;
    24.04)
        apt install -y libc6 libbz2-1.0 libglib2.0-0t64 libldap2 libreadline8t64 libncursesw6 libtinfo6 libusb-1.0-0 libsecret-1-0 tar xz-utils
        ;;
    22.04)
        apt install -y libc6 libbz2-1.0 libglib2.0-0 libldap-2.5-0 libreadline8 libncursesw6 libtinfo6 libusb-1.0-0 libsecret-1-0 tar xz-utils
        ;;
esac
EOF
###############################################################################

sha256sum -b *.tar* > sha256sums.txt
cd ../
sleep 1
tar -zcvf gnupg-bundle-${_gpg_ver}-${_dist_tag}-x86_64.tar.gz gnupg-bundle
echo ${_gpg_ver} > version.txt
cat > Changelog.md <<EOF
## GnuPG ${_gpg_ver}

- Linked against zlib v${_zlib_ver}
- Linked against SQLite v${_sqlite_ver}
- Linked against Libgpg-error v${_libgpg_error_ver}
- Linked against Libassuan v${_libassuan_ver}
- Linked against Libksba v${_libksba_ver}
- Linked against nPth v${_npth_ver}
- Linked against Libgcrypt v${_libgcrypt_ver}
- Linked against ntbTLS v${_ntbtls_ver}
- Linked against Pinentry v${_pinentry_ver}
EOF
sleep 1
sha256sum -b gnupg-bundle-${_gpg_ver}-${_dist_tag}-x86_64.tar.gz > gnupg-bundle-${_gpg_ver}-${_dist_tag}-x86_64.tar.gz.sha256
rm -fr gnupg-bundle
cat Changelog.md
echo
echo ' build gnupg bundle done'
echo
exit
