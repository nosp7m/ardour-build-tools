# Build on Ubuntu 26

## Prepare and Clone
sudo -s
whoami
cd ~/
mkdir src
cd src
git clone git://git.ardour.org/ardour/ardour.git
git clone git://git.ardour.org/ardour/ardour-build-tools.git

## Build Dependencies
cd ~/src/ardour-build-tools
apt install -y ccache
sed -i 's/ ocaml-nox/ ocaml/' x-mingw.sh
sed -i 's#https://downloads.sourceforge.net/project/expat/expat/2.8.4/expat-2.8.4.tar.xz#https://github.com/libexpat/libexpat/releases/download/R_2_8_4/expat-2.8.4.tar.xz#'   x-mingw.sh
sed -i '2i export CMAKE_POLICY_VERSION_MINIMUM=3.5' x-mingw.sh
sed -i 's#git://github.com/aardvarkk/soundfind.git#https://github.com/danieldram/soundfind.git#g' x-mingw.sh
env ROOT=/home/ubuntu MAKEFLAGS=-j$(nproc) ./x-mingw.sh

## Backup Dependencies
cd ~/src
tar -czvf ~/win-stack-w64-complete.tar.gz -C ~/ win-stack-w64

## Build
apt install -y gettext rsync zip unzip wget
cd ~/src/ardour
export XARCH=x86_64
export ROOT=~/
export ARDOURCFG="--with-backends=jack,dummy,portaudio --optimize"
./tools/x-win/compile.sh

# Installer
./tools/x-win/package.sh
