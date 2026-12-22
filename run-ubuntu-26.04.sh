#!/bin/bash
export PATH=$PATH:/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin
TZ='UTC'; export TZ
umask 022
set -e
systemctl start docker
sleep 5
echo
cat /proc/cpuinfo
echo
docker pull ubuntu:26.04
if [ "$(cat /proc/cpuinfo | grep -i '^processor' | wc -l)" -gt 1 ]; then
    docker run --cpus="$(cat /proc/cpuinfo | grep -i '^processor' | wc -l).0" --rm --name ub2604 -itd ubuntu:26.04 bash
else
    docker run --rm --name ub2604 -itd ubuntu:26.04 bash
fi
sleep 2
docker exec ub2604 apt update -y
docker exec ub2604 apt upgrade -fy
docker exec ub2604 apt install -y bash coreutils
docker exec ub2604 /bin/bash -c 'ln -svf bash /bin/sh'
docker exec ub2604 /bin/bash -c 'ln -svf ../usr/share/zoneinfo/UTC /etc/localtime'
docker exec ub2604 /bin/bash -c 'DEBIAN_FRONTEND=noninteractive apt install -y tzdata'
docker exec ub2604 /bin/bash -c 'dpkg-reconfigure --frontend noninteractive tzdata'

docker exec ub2604 /bin/bash -c 'apt install -y binutils util-linux findutils diffutils patch patchelf sed gawk grep file tar gzip bzip2 xz-utils libc-bin passwd pkg-config groff-base wget ca-certificates curl'
docker exec ub2604 /bin/bash -c 'apt install -y zlib1g-dev libzstd-dev liblzma-dev libbz2-dev libssl-dev openssl libxml2-utils libsctp-dev libcrypt-dev'
docker exec ub2604 /bin/bash -c 'apt install -y make gcc g++ perl libperl-dev dpkg-dev cmake ninja-build m4 gperf autoconf autoconf-archive autogen automake autopoint autotools-dev libtool bison flex python3 python3-dev'
docker exec ub2604 /bin/bash -c 'apt install -y linux-libc-dev libc6-dev libncurses-dev libreadline-dev libldap2-dev libsqlite3-dev libusb-1.0-0-dev libsecret-1-dev libglib2.0-dev'
docker exec ub2604 /bin/bash -c 'apt install -y libc6 libbz2-1.0 libglib2.0-0t64 libldap2 libncurses6 libncursesw6 libreadline8t64 libsecret-1-0 libusb-1.0-0 libtinfo6'

docker exec ub2604 /bin/bash -c '/bin/rm -fr /tmp/*'
docker cp build-on-ubuntu.sh ub2604:/home/

docker exec ub2604 /bin/bash /home/build-on-ubuntu.sh
docker cp ub2604:/tmp/_out /tmp/

exit
