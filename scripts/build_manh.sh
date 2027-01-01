#!/bin/bash
set -eo pipefail
step(){ echo; echo "===== BUOC $* ====="; }
SRC=/workspaces/manh-v2ray
ZIP=$SRC/MANH_source_ui.zip
WORK=/workspaces/manh-moi
[ -f "$ZIP" ] || { echo "Chua thay $ZIP - hay Upload file zip vao truoc"; exit 1; }

step 1 "Giai nen"
mkdir -p $WORK && unzip -qo "$ZIP" -d $WORK
ROOT=$WORK/MANH_source

step 2 "Cai Java va Android SDK"
sudo apt-get update -qq && sudo apt-get install -y -qq openjdk-21-jdk unzip wget
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64
export ANDROID_HOME=$HOME/android-sdk
SDK=$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager
if [ ! -x $SDK ]; then
  mkdir -p $ANDROID_HOME/cmdline-tools && cd $ANDROID_HOME/cmdline-tools
  wget -q https://dl.google.com/android/repository/commandlinetools-linux-14742923_latest.zip -O t.zip
  unzip -qo t.zip && rm -rf latest && mv cmdline-tools latest
fi
(yes || true) | $SDK --licenses >/dev/null
$SDK "platforms;android-37.0" "build-tools;37.0.0" "platform-tools" "ndk;30.0.16248370"
export NDK_HOME=$ANDROID_HOME/ndk/30.0.16248370

step 3 "Tai loi Xray"
mkdir -p $ROOT/project/app/libs
wget -q -O $ROOT/project/app/libs/libv2ray.aar https://github.com/2dust/AndroidLibXrayLite/releases/download/v26.11.9/libv2ray.aar

step 4 "Build hev-socks5-tunnel"
cd $ROOT && rm -rf hev-socks5-tunnel
git clone -q https://github.com/heiher/hev-socks5-tunnel
git -C hev-socks5-tunnel checkout -q c5584feca8f6df70ee53eb2879e034b849a3d15a
git -C hev-socks5-tunnel submodule update --init --recursive
bash compile-hevtun.sh
cp -r libs/* project/app/libs/

step 5 "Build APK"
cd $ROOT/project
echo "sdk.dir=$ANDROID_HOME" > local.properties
chmod +x gradlew
./gradlew assembleFdroidDebug

step 6 "Chep APK ra ngoai"
cp app/build/outputs/apk/fdroid/debug/*armeabi-v7a*.apk $SRC/MANH_moi.apk
echo "XONG: $SRC/MANH_moi.apk"
