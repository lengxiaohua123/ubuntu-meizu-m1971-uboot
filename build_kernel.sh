#!/bin/bash

set -x
path="/root/meizu16s/code/"
linux_path=$path/linux
deb_path=$path/ubuntu-meizu-m1971-uboot
uboot_path=$path/u-boot

if [[ -d $deb_path/linux-meizu-m1971/boot ]]; then
    rm $deb_path/linux-meizu-m1971/boot
fi

if [[ -d $deb_path/linux-meizu-m1971/lib ]]; then
    rm $deb_path/linux-meizu-m1971/lib
fi

if [[ -f $deb_path/linux-meizu-m1971/DEBIAN/control ]]; then
    cd $deb_path
    git checkout -- linux-meizu-m1971/DEBIAN/control
fi

if [[ -f $deb_path/firmware-meizu-m1971.deb ]]; then
    rm $deb_path/firmware-meizu-m1971.deb
fi

if [[ -f $deb_path/linux-meizu-m1971.deb ]]; then
    rm $deb_path/linux-meizu-m1971.deb
fi

#git clone https://gh-proxy.com/github.com/GengWei1997/linux.git --branch raphael-$1 --depth 1 $linux_path
cd $linux_path

make mrproper
make clean

# 2. 内核编译配置与编译
# 生成配置文件
#make -j$(nproc) O=.out ARCH=arm64 LLVM=1 defconfig raphael.config CC="ccache clang" CXX="ccache clang"
make -j$(nproc) O=.out ARCH=arm64 LLVM=1 defconfig m1971.config CC="ccache clang" CXX="ccache clang"
# 编译内核
make -j6 O=.out ARCH=arm64 LLVM=1 CC="ccache clang" CXX="ccache clang"

# 3. 获取内核版本号（静默模式）
_kernel_version="$(make kernelrelease -s O=.out ARCH=arm64)"
deb_path="~/meizu16s/code/ubuntu-meizu-m1971-uboot"
linux_deb="linux-xiaomi-raphael"
# 4. 准备boot目录并拷贝内核产物
# 先创建目录（避免目录不存在报错）
mkdir -p $deb_path/$linux_deb/boot
mkdir -p $deb_path/$linux_deb/boot/dtb-$_kernel_version
# 拷贝内核镜像
cp -f .out/arch/arm64/boot/vmlinuz.efi $deb_path/$linux_deb/boot/vmlinuz-$_kernel_version
# 拷贝设备树文件（通配符匹配sm8150开头的dtb）
cp -f .out/arch/arm64/boot/dts/qcom/sm8150*.dtb $deb_path/$linux_deb/boot/dtb-$_kernel_version
# 拷贝配置文件
cp -f .out/.config $deb_path/$linux_deb/boot/config-$_kernel_version

# 5. 更新deb包control文件的版本号
sed -i "s/Version:.*/Version: ${_kernel_version}/" $deb_path/$linux_deb/DEBIAN/control

# 6. 编译并安装内核模块
# 先清理旧的lib目录
rm -rf $deb_path/$linux_deb/lib
# 安装模块到指定目录
make -j$(nproc) O=.out ARCH=arm64 LLVM=1 INSTALL_MOD_PATH=$deb_path/$linux_deb modules_install CC="ccache clang"

# 7. 清理模块目录中多余的build链接（修复通配符写法）
rm -rf $deb_path/$linux_deb/lib/modules/**/build

cd $deb_path
#rm -rf linux

dpkg-deb --build --root-owner-group $linux_deb
dpkg-deb --build --root-owner-group firmware-meizu-m1971

rm -rf $linux_deb/boot
rm -rf $linux_deb/lib
set +x
