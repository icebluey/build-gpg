#!/bin/bash
export PATH=$PATH:/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/local/sbin
TZ='UTC'; export TZ
umask 022
set -euo pipefail
systemctl start docker
echo
cat /proc/cpuinfo
echo
docker pull icebluey/kylin:v10-sp3
_container_name='ky10'
if [ "$(cat /proc/cpuinfo | grep -i '^processor' | wc -l)" -gt 1 ]; then
    docker run --cpus="$(cat /proc/cpuinfo | grep -i '^processor' | wc -l).0" --rm --name ${_container_name} -itd icebluey/kylin:v10-sp3 bash
else
    docker run --rm --name ${_container_name} -itd icebluey/kylin:v10-sp3 bash
fi
sleep 5

docker exec ${_container_name} /bin/bash -c 'dnf makecache || true'
docker exec ${_container_name} /bin/bash -c 'dnf upgrade -y || true'
docker exec ${_container_name} /bin/bash -c 'rm -fr /tmp/*'

docker cp build-on-el.sh ${_container_name}:/home/
docker exec ${_container_name} /bin/bash /home/build-on-el.sh

docker cp ${_container_name}:/tmp/_out /tmp/
exit
