#!/usr/bin/env bash
set -euo pipefail

architecture=${1:?Expected Linux architecture}
output_dir=${2:?Expected output directory}
: "${RELEASE_VERSION:?Missing release version}"
: "${RELEASE_BUILD_NUMBER:?Missing build number}"

case "$architecture" in
    x64)
        native_arch=x86_64
        deb_arch=amd64
        fastforge_sha256=c58ce6a076cf9ad9ba122576430720ef31e513e59cb9d52795d9448efc7fec1e
        ;;
    arm64)
        native_arch=aarch64
        deb_arch=arm64
        fastforge_sha256=632c5eed5d2df6a621285149e11688252a8644316664cf0dbd8ec134b2039088
        ;;
    *)
        echo "::error::Unsupported Linux architecture: $architecture."
        exit 1
        ;;
esac
if [[ $(uname -m) != "$native_arch" ]]; then
    echo "::error::The Linux $architecture build requires a $native_arch runner."
    exit 1
fi

sudo apt-get update
sudo apt-get install -y --no-install-recommends clang cmake ninja-build pkg-config \
    libgtk-3-dev libstdc++-12-dev libwebkit2gtk-4.1-dev dpkg-dev patchelf rpm xauth xvfb

fastforge_version=0.7.2
fastforge_archive_name="fastforge-$fastforge_version-$native_arch-unknown-linux-gnu"
fastforge_dir="$RUNNER_TEMP/fastforge"
archive="$fastforge_dir/$fastforge_archive_name.tar.gz"
mkdir -p "$fastforge_dir"
curl --fail --silent --show-error --location --retry 3 \
    --output "$archive" \
    "https://github.com/fastforgedev/fastforge/releases/download/v$fastforge_version/$fastforge_archive_name.tar.gz"
printf '%s  %s\n' "$fastforge_sha256" "$archive" | sha256sum --check
tar -xzf "$archive" -C "$fastforge_dir" --strip-components=1 "$fastforge_archive_name/fastforge"

flutter --no-version-check clean
flutter --no-version-check pub get --enforce-lockfile
flutter --no-version-check build linux --release --no-pub \
    --target-platform "linux-$architecture" --obfuscate \
    --split-debug-info="$RUNNER_TEMP/linux-symbols"

package_dir="$RUNNER_TEMP/linux-packages"
"$fastforge_dir/fastforge" package --platform linux --targets deb,rpm --skip-build \
    --output "$package_dir"

shopt -s nullglob
deb_packages=("$package_dir"/*/*.deb)
rpm_packages=("$package_dir"/*/*.rpm)
if (( ${#deb_packages[@]} != 1 || ${#rpm_packages[@]} != 1 )); then
    echo '::error::Fastforge must produce one DEB and one RPM.'
    exit 1
fi
deb_package=${deb_packages[0]}
rpm_package=${rpm_packages[0]}

if [[ $(dpkg-deb -f "$deb_package" Package) != godothub ||
      $(dpkg-deb -f "$deb_package" Architecture) != "$deb_arch" ||
      $(dpkg-deb -f "$deb_package" Version) != "$RELEASE_VERSION+$RELEASE_BUILD_NUMBER" ||
      $(rpm -qp --qf '%{NAME} %{VERSION} %{ARCH}' "$rpm_package") != "godothub $RELEASE_VERSION $native_arch" ]]; then
    echo '::error::The package name, architecture or version does not match the release.'
    exit 1
fi

sudo apt-get install -y --no-install-recommends "$deb_package"
grep -Fx 'Name=GodotHub' /usr/share/applications/com.godothub.app.desktop
command_path=$(command -v godothub)
test "$command_path" -ef /usr/bin/godothub
xvfb-run -a -e /dev/stderr timeout 30s godothub --version | grep -Fx "GodotHub $RELEASE_VERSION"

docker run --rm --env "RELEASE_VERSION=$RELEASE_VERSION" \
    --mount "type=bind,src=$rpm_package,dst=/tmp/godothub.rpm,readonly" \
    registry.fedoraproject.org/fedora:44 bash -euo pipefail -c '
        dnf -y --setopt=install_weak_deps=False install /tmp/godothub.rpm xorg-x11-server-Xvfb mesa-dri-drivers
        grep -Fx "Name=GodotHub" /usr/share/applications/com.godothub.app.desktop
        command_path=$(command -v godothub)
        echo "Installed godothub command: $command_path"
        test "$command_path" -ef /usr/bin/godothub
        xvfb-run -a -e /dev/stderr timeout 30s godothub --version | grep -Fx "GodotHub $RELEASE_VERSION"
    '

mkdir -p "$output_dir"
cp "$deb_package" "$output_dir/godothub-$RELEASE_VERSION-linux-$architecture.deb"
cp "$rpm_package" "$output_dir/godothub-$RELEASE_VERSION-linux-$architecture.rpm"
