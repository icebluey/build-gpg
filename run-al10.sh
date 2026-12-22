#!/bin/bash
export PATH=$PATH:/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin
TZ='UTC'; export TZ
umask 022
set -euo pipefail
systemctl start docker
echo
cat /proc/cpuinfo
echo
docker pull almalinux:10
_container_name='al10'
if [ "$(cat /proc/cpuinfo | grep -i '^processor' | wc -l)" -gt 1 ]; then
    docker run --cpus="$(cat /proc/cpuinfo | grep -i '^processor' | wc -l).0" --rm --name ${_container_name} -itd almalinux:10 bash
else
    docker run --rm --name ${_container_name} -itd almalinux:10 bash
fi
sleep 5
docker exec ${_container_name} dnf clean all
docker exec ${_container_name} dnf makecache
docker exec ${_container_name} dnf install -y bash
docker exec ${_container_name} dnf upgrade -y
docker exec ${_container_name} /bin/bash -c 'dnf makecache; dnf install -y dnf-plugins-core epel-release; dnf config-manager --set-enabled plus; dnf config-manager --set-enabled powertools; dnf config-manager --set-enabled crb; /usr/bin/crb enable'
docker exec ${_container_name} /bin/bash -c 'dnf makecache; dnf upgrade -y dnf-plugins-core epel-release; dnf install -y almalinux-release-devel; dnf makecache; dnf upgrade -y; dnf repolist --all'
docker exec ${_container_name} /bin/bash -c 'dnf install -y wget ca-certificates bash'
docker exec ${_container_name} /bin/bash -c 'dnf install -y --allowerasing curl coreutils'
docker exec ${_container_name} /bin/bash -c 'dnf install -y binutils findutils util-linux diffutils sed gawk grep patch patchelf file which less tar gzip bzip2 xz bash-completion'
docker exec ${_container_name} /bin/bash -c 'dnf install -y glibc glibc-common glibc-devel glibc-headers glibc-static gcc cpp gcc-c++ libstdc++ libstdc++-devel libstdc++-static make m4 libtool pkgconf groff-base cmake ninja-build python3 python3-devel perl perl-devel git'
docker exec ${_container_name} /bin/bash -c 'dnf install -y bzip2-libs bzip2-devel bzip2-static xz-libs xz-devel xz-static lksctp-tools lksctp-tools-devel sqlite sqlite-devel sqlite-libs capnproto capnproto-devel capnproto-libs openssl openssl-libs openssl-devel'
docker exec ${_container_name} /bin/bash -c 'dnf install -y glib2 glib2-devel openldap openldap-devel readline readline-devel ncurses-libs ncurses ncurses-devel ncurses-base libusb1 libusb1-devel libsecret libsecret-devel'
#docker exec ${_container_name} /bin/bash -c 'dnf install -y llvm llvm-devel llvm-libs llvm-static clang clang-devel clang-libs gcc-toolset-15-gcc gcc-toolset-15-gcc-c++ gcc-toolset-15-libstdc++-devel gcc-toolset-15-binutils gcc-toolset-15-runtime'

docker exec ${_container_name} /bin/bash -c 'ln -svf bash /bin/sh'
docker exec ${_container_name} /bin/bash -c 'rm -fr /tmp/*'

docker cp build-on-el.sh ${_container_name}:/home/
docker exec ${_container_name} /bin/bash /home/build-on-el.sh

docker cp ${_container_name}:/tmp/_out /tmp/
exit
