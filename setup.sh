#!/bin/bash
# ONE-TIME server setup (idempotent): everything every project needs, so a box is installed once and then runs many jobs in order.
# Blender 5.2.4 + mesa vulkan (3D jobs), Node 22 + Remotion renderer 4.0.543 + Chrome headless shell (motion-graphics jobs), ffmpeg, fonts.
set -e; W=/workspace; mkdir -p $W; cd $W
[ -f $W/.setup_ok ] && { echo "SETUP already done"; exit 0; }
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq curl xz-utils ffmpeg fontconfig fonts-liberation fonts-dejavu-core rsync bc \
  libnss3 libdbus-1-3 libatk1.0-0 libgbm1 libxrandr2 libxkbcommon0 libxfixes3 libxcomposite1 libxdamage1 libatk-bridge2.0-0 \
  libpango-1.0-0 libcairo2 libcups2 libxi6 libxrender1 libsm6 libgl1 libegl1 mesa-vulkan-drivers >/dev/null
apt-get install -y -qq libasound2t64 >/dev/null 2>&1 || apt-get install -y -qq libasound2 >/dev/null
# Blender (3D jobs)
if [ ! -x $W/blender/blender ]; then curl -fsSL --retry 5 -o bl.tar.xz https://download.blender.org/release/Blender5.2/blender-5.2.4-linux-x64.tar.xz
  mkdir -p blender && tar -xf bl.tar.xz -C blender --strip-components=1 && rm -f bl.tar.xz; fi
$W/blender/blender -b --version | head -1
# Node + Remotion renderer (pinned to the version the bundles were made with)
if [ ! -x $W/node/bin/node ]; then curl -fsSL --retry 5 -o node.tar.xz https://nodejs.org/dist/v22.12.0/node-v22.12.0-linux-x64.tar.xz
  mkdir -p node && tar -xf node.tar.xz -C node --strip-components=1 && rm -f node.tar.xz; fi
export PATH=$W/node/bin:$PATH; mkdir -p $W/rq; cd $W/rq; [ -f package.json ] || echo '{"name":"rq","private":true,"type":"module"}' > package.json
npm i --silent --no-audit --no-fund remotion@4.0.543 @remotion/renderer@4.0.543 react@18.3.1 react-dom@18.3.1
node -e "require('@remotion/renderer').ensureBrowser().then(()=>console.log('BROWSER OK'))"
# fonts: Mac-only families map to metric-compatible free ones (Courier New -> Liberation Mono, Menlo -> DejaVu Sans Mono, Helvetica/Arial -> Liberation Sans)
mkdir -p /etc/fonts/conf.d; cat > /etc/fonts/conf.d/99-vastq.conf <<'X'
<?xml version="1.0"?><!DOCTYPE fontconfig SYSTEM "fonts.dtd"><fontconfig>
<alias><family>Courier New</family><prefer><family>Liberation Mono</family></prefer></alias>
<alias><family>Menlo</family><prefer><family>DejaVu Sans Mono</family></prefer></alias>
<alias><family>Arial</family><prefer><family>Liberation Sans</family></prefer></alias>
<alias><family>Helvetica</family><prefer><family>Liberation Sans</family></prefer></alias>
<alias><family>sans-serif</family><prefer><family>Liberation Sans</family></prefer></alias>
</fontconfig>
X
fc-cache -f >/dev/null; nproc; free -g | head -2; nvidia-smi -L 2>/dev/null || true
touch $W/.setup_ok; echo SETUP_OK
