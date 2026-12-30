#!/usr/bin/env bash
set -euo pipefail

output_dir=${1:?需要指定产物目录}
: "${RELEASE_VERSION:?缺少发布版本号}"
: "${RELEASE_BUILD_NUMBER:?缺少构建编号}"
export JAVA_HOME=${JAVA_HOME_21_X64:?需要 JDK 21}
export PATH="$JAVA_HOME/bin:$PATH"

sdk_dir=${ANDROID_HOME:?需要 Android SDK}
tools_dir="$sdk_dir/build-tools/36.1.0"
"$sdk_dir/cmdline-tools/latest/bin/sdkmanager" --install 'platforms;android-36' 'build-tools;36.1.0' \
    'ndk;28.2.13676358' 'ndk;29.0.14206865'

for patch in "$PWD"/../vaos/patch/*.patch; do
    git -C ../vaos/third/NewBlackbox apply --check "$patch"
    git -C ../vaos/third/NewBlackbox apply "$patch"
done

export GRADLE_USER_HOME="$RUNNER_TEMP/godothub-gradle"
mkdir -p "$GRADLE_USER_HOME/init.d"
cp "$(dirname -- "${BASH_SOURCE[0]}")/android-repositories.gradle" "$GRADLE_USER_HOME/init.d/"

symbols_dir="$RUNNER_TEMP/android-symbols"
flutter --no-version-check clean
flutter --no-version-check pub get --enforce-lockfile
flutter --no-version-check build apk --flavor direct --release --no-pub \
    --target-platform android-arm64 --obfuscate --split-debug-info="$symbols_dir"

apk=build/app/outputs/flutter-apk/app-direct-release.apk
"$tools_dir/apksigner" verify "$apk"

badging=$("$tools_dir/aapt" dump badging "$apk")
if [[ $badging != *"package: name='com.godothub.app'"* ||
      $badging != *"uses-permission: name='android.permission.REQUEST_INSTALL_PACKAGES'"* ]]; then
    echo '::error::请检查 Android 渠道。官网 APK 必须使用 GodotHub 包名并支持安装更新。'
    exit 1
fi
if [[ $badging != *"versionCode='$RELEASE_BUILD_NUMBER' versionName='$RELEASE_VERSION'"* ]]; then
    echo '::error::APK 版本与输入版本不一致。'
    exit 1
fi
if ! grep -Fxq "native-code: 'arm64-v8a'" <<< "$badging"; then
    echo '::error::APK 应当只包含 arm64-v8a 原生库。'
    exit 1
fi

mkdir -p "$output_dir"
cp "$apk" "$output_dir/godothub-$RELEASE_VERSION-android-arm64.apk"
